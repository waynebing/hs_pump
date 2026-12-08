import 'dart:convert';

import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

import '../model/pump_absolute_temp_basal_status.dart';
import '../model/pump_basal_indexed_history_record.dart';
import '../model/pump_basal_interval.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_profile.dart';
import '../model/pump_basal_profile_modification_history_record.dart';
import '../model/pump_basic_status.dart';
import '../model/pump_delivery_status.dart';
import '../model/pump_percent_temp_basal_status.dart';
import '../model/pump_settings_modification_history_record.dart';
import '../model/pump_wall_time.dart';
import '../protocol/pump_protocol_util.dart';
import 'package:ecare_health_flutter/pump/common/storage/pump_bind_time_helper.dart';
import '../storage/pump_history_index_store.dart';
import '../storage/pump_runtime_pause_store.dart';
import '../execution/pump_execution_record_builder.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';

/// 合成后的基础率落库行。
class PumpStoredBasalRecord {
  const PumpStoredBasalRecord({
    required this.pumpSN,
    required this.startTime,
    required this.endTime,
    required this.baseRate,
    required this.recordType,
    this.recordIndex = '',
  });

  final String pumpSN;
  final String startTime;
  final String endTime;
  final double baseRate;
  final String recordType;
  final String recordIndex;

  Map<String, dynamic> toSaveMap() {
    return {
      'startTime': startTime,
      'endTime': endTime,
      'baseRate': InsulinDosageFormat.toStorageDouble(baseRate),
      'recordType': recordType,
      'recordIndex': recordIndex,
      'basalType': PumpExecutionRecordBuilder.mapBasalType(recordType),
    };
  }
}

class PumpComposePersistResult {
  const PumpComposePersistResult({
    required this.saved,
    required this.composeFromMs,
    required this.records,
  });

  final int saved;
  final int composeFromMs;
  final List<PumpStoredBasalRecord> records;
}

/// 基础率时间轴合成：标准基础率补齐 + 临时基础率叠加 + 暂停区间剔除。
abstract final class PumpBasalTimelineComposer {
  static const String _tag = 'PumpBasalComposer';
  static const int chartHours = 24;
  static const int segmentMs = 30 * 60000;
  static const int chartWindowMs = chartHours * 3600000;
  static const int basalCoalesceGapMs = 5 * 60000;
  static const String _tempBasalKeyPrefix = 'utouch_pump_temp_basal_v1_';

  /// 相邻同速率基础率区间合并（与 cgm_dev coalesceBasalIntervals 对齐）。
  static List<PumpBasalInterval> coalesceBasalIntervals(
    List<PumpBasalInterval> list,
  ) =>
      _coalesceBasalIntervals(list);

  static Future<PumpComposePersistResult> compose({
    required String pumpSn,
    required String pumpMac,
    PumpBasicStatus? basicStatus,
    PumpBasalProfile? currentProfile,
    List<PumpBasalProfileModificationHistoryRecord>? profileMods,
    List<PumpBasalIndexedHistoryRecord>? tempBasalHistory,
    PumpPercentTempBasalStatus? percentTempBasal,
    PumpAbsoluteTempBasalStatus? absoluteTempBasal,
    List<PumpSettingsModificationHistoryRecord>? settingsMods,
    PumpDeliveryStatus? deliveryStatus,
  }) async {
    if (pumpSn.isEmpty) {
      return const PumpComposePersistResult(
        saved: 0,
        composeFromMs: 0,
        records: [],
      );
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final chartFromMs = await PumpBindTimeHelper.chartWindowStartMs(
      pumpSn,
      nowMs,
      chartWindowMs,
    );
    final bindMs = await PumpBindTimeHelper.resolveBindTimeMs(pumpSn);
    final fillEndMs = await _resolveEffectiveComposeEndMs(
      pumpSn,
      nowMs,
      bindMs,
      settingsMods,
      deliveryStatus,
    );

    final latestEndMs = await DBUtil().findLatestBasalEndMs(
      pumpSn,
      chartFromMs,
      nowMs,
    );
    var fillStartMs = latestEndMs > 0 ? latestEndMs : chartFromMs;
    fillStartMs = fillStartMs > chartFromMs ? fillStartMs : chartFromMs;
    if (bindMs > 0) {
      fillStartMs = fillStartMs > bindMs ? fillStartMs : bindMs;
    }
    fillStartMs = fillStartMs < fillEndMs ? fillStartMs : fillEndMs;

    LogUtil().logI(
      tag: _tag,
      msg: 'compose fill range '
          '${PumpDateUtils.convertDate(fillStartMs, PumpDateUtils.yMdHms)} -> '
          '${PumpDateUtils.convertDate(fillEndMs, PumpDateUtils.yMdHms)}',
    );

    var intervals = <PumpBasalInterval>[];
    if (fillEndMs > fillStartMs) {
      intervals.addAll(
        _buildStandardBasalForRange(
          currentProfile,
          profileMods,
          fillStartMs,
          fillEndMs,
        ),
      );
      intervals = _mergeAdjacent(intervals);
    }

    _applyTempBasalHistory(
      intervals,
      tempBasalHistory,
      basicStatus,
      bindMs,
      fillStartMs,
    );
    final persistedTemp = await _loadTempBasalIntervalsFromCache(
      pumpSn,
      fillStartMs,
      nowMs,
    );
    _applyPersistedTempBasalIntervals(intervals, persistedTemp);

    final infusionPaused = deliveryStatus?.paused ?? false;
    if (!infusionPaused &&
        absoluteTempBasal != null &&
        absoluteTempBasal.running) {
      _applyTempBasalOverStandard(
        intervals,
        _resolveRunningTempWindow(
          absoluteTempBasal.durationHalfHours,
          absoluteTempBasal.elapsedSeconds,
          nowMs,
        ),
        absoluteTempBasal.rateUnitsPerHour,
      );
    }
    if (!infusionPaused &&
        percentTempBasal != null &&
        percentTempBasal.running) {
      final baseRate = basicStatus?.currentBasalUnitsPerHour ?? 0;
      final rate = baseRate * percentTempBasal.percent / 100;
      _applyTempBasalOverStandard(
        intervals,
        _resolveRunningTempWindow(
          percentTempBasal.durationHalfHours,
          percentTempBasal.elapsedSeconds,
          nowMs,
        ),
        rate,
      );
    }

    await _stripInfusionPauseGaps(
      pumpSn,
      intervals,
      settingsMods,
      deliveryStatus,
      fillStartMs,
      fillEndMs,
    );

    intervals = _coalesceBasalIntervals(intervals);
    // 与 cgm_dev composeAndPersist 一致：合成基础率无泵 history index。
    final result = _buildPersistResult(
      pumpSn: pumpSn,
      composeFromMs: fillStartMs,
      intervals: intervals,
      standardRecordIndex: PumpHistoryIndexStore.recordIndexUnset,
    );
    await _saveTempBasalCache(pumpSn, intervals, fillStartMs, nowMs);

    LogUtil().logI(
      tag: _tag,
      msg: 'composed basal intervals=${intervals.length} saved=${result.saved}',
    );
    return result;
  }

  static PumpComposePersistResult _buildPersistResult({
    required String pumpSn,
    required int composeFromMs,
    required List<PumpBasalInterval> intervals,
    int standardRecordIndex = PumpHistoryIndexStore.recordIndexUnset,
  }) {
    final coalesced = _coalesceBasalIntervals(intervals);
    final recordIndexText =
        PumpExecutionRecordBuilder.formatRecordIndex(standardRecordIndex);
    final inserted = <PumpStoredBasalRecord>[];
    for (final iv in coalesced) {
      if (iv.endMs <= iv.startMs) {
        continue;
      }
      final type = iv.isTemp
          ? PumpBasalInterval.typeTemp
          : PumpBasalInterval.typeStandard;
      inserted.add(
        PumpStoredBasalRecord(
          pumpSN: pumpSn,
          startTime: PumpDateUtils.formatEpochToStorage(iv.startMs),
          endTime: PumpDateUtils.formatEpochToStorage(iv.endMs),
          baseRate: iv.rateUnitsPerHour,
          recordType: type,
          recordIndex: recordIndexText,
        ),
      );
    }
    return PumpComposePersistResult(
      saved: inserted.length,
      composeFromMs: composeFromMs,
      records: inserted,
    );
  }

  static Future<int> _resolveEffectiveComposeEndMs(
    String pumpSn,
    int nowMs,
    int bindMs,
    List<PumpSettingsModificationHistoryRecord>? settingsMods,
    PumpDeliveryStatus? deliveryStatus,
  ) async {
    if (deliveryStatus == null || !deliveryStatus.paused) {
      return nowMs;
    }
    final last = _findLastInfusionControlMod(settingsMods);
    if (last != null &&
        PumpProtocolUtil.isInfusionPauseSettingsMod(
          last.flag,
          last.controlAction,
        )) {
      final pauseMs = last.time.epochMillis;
      if (pauseMs > 0) {
        return PumpDateUtils.truncateEpochToMinute(
          pauseMs < nowMs ? pauseMs : nowMs,
        );
      }
    }
    if (await PumpRuntimePauseStore.isPaused(pumpSn)) {
      final pauseMs = await PumpRuntimePauseStore.getPauseStartMs(pumpSn);
      if (pauseMs > 0) {
        return PumpDateUtils.truncateEpochToMinute(
          pauseMs < nowMs ? pauseMs : nowMs,
        );
      }
    }
    final fallbackMs = bindMs > 0 ? bindMs : nowMs;
    return PumpDateUtils.truncateEpochToMinute(fallbackMs);
  }

  static Future<void> _stripInfusionPauseGaps(
    String pumpSn,
    List<PumpBasalInterval> intervals,
    List<PumpSettingsModificationHistoryRecord>? settingsMods,
    PumpDeliveryStatus? deliveryStatus,
    int rangeStartMs,
    int rangeEndMs,
  ) async {
    if (rangeEndMs <= rangeStartMs) {
      return;
    }
    _applySettingsModPauseResumeGaps(
      intervals,
      settingsMods,
      deliveryStatus,
      rangeStartMs,
      rangeEndMs,
    );
    final gaps = await PumpRuntimePauseStore.loadCompletedPauseGaps(
      pumpSn,
      rangeStartMs,
      rangeEndMs,
    );
    for (final gap in gaps) {
      final gapStart = gap.$1 > rangeStartMs ? gap.$1 : rangeStartMs;
      final gapEnd = gap.$2 < rangeEndMs ? gap.$2 : rangeEndMs;
      if (gapEnd > gapStart) {
        _removeIntervalsInRange(intervals, gapStart, gapEnd);
      }
    }
    if (await PumpRuntimePauseStore.isPaused(pumpSn) &&
        (deliveryStatus == null || deliveryStatus.paused)) {
      final pauseMs = await PumpRuntimePauseStore.getPauseStartMs(pumpSn);
      final gapStart = pauseMs > 0
          ? (pauseMs > rangeStartMs ? pauseMs : rangeStartMs)
          : rangeStartMs;
      if (gapStart < rangeEndMs) {
        _removeIntervalsInRange(intervals, gapStart, rangeEndMs);
      }
    }
  }

  static void _applySettingsModPauseResumeGaps(
    List<PumpBasalInterval> intervals,
    List<PumpSettingsModificationHistoryRecord>? settingsMods,
    PumpDeliveryStatus? deliveryStatus,
    int rangeStartMs,
    int rangeEndMs,
  ) {
    if (settingsMods == null || settingsMods.isEmpty) {
      return;
    }
    final infusionMods = settingsMods
        .where(
          (r) => PumpProtocolUtil.isInfusionControlSettingsMod(
            r.flag,
            r.controlAction,
          ),
        )
        .toList()
      ..sort((a, b) => a.time.epochMillis.compareTo(b.time.epochMillis));
    if (infusionMods.isEmpty) {
      return;
    }

    var openPauseMs = 0;
    for (final mod in infusionMods) {
      if (mod.time.epochMillis <= 0) {
        continue;
      }
      final eventMs = PumpDateUtils.truncateEpochToMinute(mod.time.epochMillis);
      if (eventMs < rangeStartMs) {
        if (PumpProtocolUtil.isInfusionPauseSettingsMod(
          mod.flag,
          mod.controlAction,
        )) {
          openPauseMs = eventMs;
        } else if (PumpProtocolUtil.isInfusionResumeSettingsMod(
          mod.flag,
          mod.controlAction,
        )) {
          openPauseMs = 0;
        }
        continue;
      }
      if (eventMs >= rangeEndMs) {
        break;
      }
      if (PumpProtocolUtil.isInfusionPauseSettingsMod(
        mod.flag,
        mod.controlAction,
      )) {
        openPauseMs = eventMs;
      } else if (PumpProtocolUtil.isInfusionResumeSettingsMod(
            mod.flag,
            mod.controlAction,
          ) &&
          openPauseMs > 0) {
        _removeIntervalsInRange(intervals, openPauseMs, eventMs);
        openPauseMs = 0;
      }
    }
    final last = infusionMods.last;
    if (openPauseMs > 0) {
      _removeIntervalsInRange(
        intervals,
        openPauseMs > rangeStartMs ? openPauseMs : rangeStartMs,
        rangeEndMs,
      );
    } else if (PumpProtocolUtil.isInfusionPauseSettingsMod(
          last.flag,
          last.controlAction,
        ) &&
        deliveryStatus != null &&
        deliveryStatus.paused) {
      final pauseMs = PumpDateUtils.truncateEpochToMinute(
        last.time.epochMillis,
      );
      if (pauseMs > 0) {
        _removeIntervalsInRange(
          intervals,
          pauseMs > rangeStartMs ? pauseMs : rangeStartMs,
          rangeEndMs,
        );
      }
    }
  }

  static void _removeIntervalsInRange(
    List<PumpBasalInterval> intervals,
    int gapStart,
    int gapEnd,
  ) {
    if (gapEnd <= gapStart) {
      return;
    }
    gapStart = PumpDateUtils.truncateEpochToMinute(gapStart);
    gapEnd = PumpDateUtils.truncateEpochToMinute(gapEnd);
    final next = <PumpBasalInterval>[];
    for (final iv in intervals) {
      if (iv.endMs <= gapStart || iv.startMs >= gapEnd) {
        next.add(iv);
        continue;
      }
      if (iv.startMs < gapStart) {
        next.add(
          PumpBasalInterval(
            startMs: iv.startMs,
            endMs: gapStart,
            rateUnitsPerHour: iv.rateUnitsPerHour,
            type: iv.type,
          ),
        );
      }
      if (iv.endMs > gapEnd) {
        next.add(
          PumpBasalInterval(
            startMs: gapEnd,
            endMs: iv.endMs,
            rateUnitsPerHour: iv.rateUnitsPerHour,
            type: iv.type,
          ),
        );
      }
    }
    intervals
      ..clear()
      ..addAll(next);
  }

  static List<PumpBasalInterval> _buildStandardBasalForRange(
    PumpBasalProfile? currentProfile,
    List<PumpBasalProfileModificationHistoryRecord>? profileMods,
    int rangeStartMs,
    int rangeEndMs,
  ) {
    if (rangeEndMs <= rangeStartMs) {
      return [];
    }
    if (currentProfile != null && currentProfile.segmentsUnitsPerHour.isNotEmpty) {
      var intervals = _buildStandardFromSegmentRates(
        currentProfile.segmentsUnitsPerHour,
        rangeStartMs,
        rangeEndMs,
      );
      final applicable = _collectApplicableMods(
        profileMods,
        rangeStartMs,
        rangeEndMs,
      );
      _applyProfileModHistory(intervals, applicable, rangeStartMs, rangeEndMs);
      return _mergeAdjacent(intervals);
    }
    final applicable = _collectApplicableMods(
      profileMods,
      rangeStartMs,
      rangeEndMs,
    );
    return _mergeAdjacent(
      _buildStandardFromProfileMods(applicable, rangeStartMs, rangeEndMs),
    );
  }

  static List<PumpBasalProfileModificationHistoryRecord> _collectApplicableMods(
    List<PumpBasalProfileModificationHistoryRecord>? allMods,
    int rangeStartMs,
    int rangeEndMs,
  ) {
    final sorted = <PumpBasalProfileModificationHistoryRecord>[];
    if (allMods != null) {
      for (final mod in allMods) {
        if (mod.time.epochMillis > 0 && mod.time.epochMillis < rangeEndMs) {
          sorted.add(mod);
        }
      }
    }
    sorted.sort((a, b) => a.time.epochMillis.compareTo(b.time.epochMillis));
    final out = <PumpBasalProfileModificationHistoryRecord>[];
    PumpBasalProfileModificationHistoryRecord? lastBefore;
    for (final mod in sorted) {
      if (mod.time.epochMillis <= rangeStartMs) {
        lastBefore = mod;
      } else {
        out.add(mod);
      }
    }
    if (lastBefore != null) {
      out.insert(0, lastBefore);
    }
    return out;
  }

  static void _applyProfileModHistory(
    List<PumpBasalInterval> intervals,
    List<PumpBasalProfileModificationHistoryRecord> mods,
    int rangeStartMs,
    int rangeEndMs,
  ) {
    for (var i = 0; i < mods.length; i++) {
      final mod = mods[i];
      if (mod.time.epochMillis <= 0) {
        continue;
      }
      final modStart = mod.time.epochMillis > rangeStartMs
          ? mod.time.epochMillis
          : rangeStartMs;
      var modEnd = i + 1 < mods.length
          ? mods[i + 1].time.epochMillis
          : rangeEndMs;
      modEnd = modEnd < rangeEndMs ? modEnd : rangeEndMs;
      if (modEnd <= modStart) {
        continue;
      }
      final replacement = _expandProfileMod(mod, modStart, modEnd);
      _replaceStandardBasalInRange(intervals, modStart, modEnd, replacement);
    }
  }

  static void _replaceStandardBasalInRange(
    List<PumpBasalInterval> intervals,
    int overlayStart,
    int overlayEnd,
    List<PumpBasalInterval> replacement,
  ) {
    if (overlayEnd <= overlayStart) {
      return;
    }
    final next = <PumpBasalInterval>[];
    for (final iv in intervals) {
      if (iv.type != PumpBasalInterval.typeStandard) {
        next.add(iv);
        continue;
      }
      if (iv.endMs <= overlayStart || iv.startMs >= overlayEnd) {
        next.add(iv);
        continue;
      }
      if (iv.startMs < overlayStart) {
        next.add(
          PumpBasalInterval(
            startMs: iv.startMs,
            endMs: overlayStart,
            rateUnitsPerHour: iv.rateUnitsPerHour,
            type: iv.type,
          ),
        );
      }
      if (iv.endMs > overlayEnd) {
        next.add(
          PumpBasalInterval(
            startMs: overlayEnd,
            endMs: iv.endMs,
            rateUnitsPerHour: iv.rateUnitsPerHour,
            type: iv.type,
          ),
        );
      }
    }
    for (final iv in replacement) {
      if (iv.endMs > overlayStart && iv.startMs < overlayEnd) {
        next.add(iv);
      }
    }
    intervals
      ..clear()
      ..addAll(_mergeAdjacent(next));
  }

  static List<PumpBasalInterval> _buildStandardFromSegmentRates(
    List<double> segmentRates,
    int rangeStartMs,
    int rangeEndMs,
  ) {
    final pseudo = PumpBasalProfileModificationHistoryRecord(
      time: _wallTimeFromEpoch(rangeStartMs),
      basalModeIndex: 0,
      segmentRatesUnitsPerHour: segmentRates,
      historyIndex: 0,
    );
    return _expandProfileMod(pseudo, rangeStartMs, rangeEndMs);
  }

  static List<PumpBasalInterval> _buildStandardFromProfileMods(
    List<PumpBasalProfileModificationHistoryRecord> mods,
    int rangeStartMs,
    int rangeEndMs,
  ) {
    if (mods.isEmpty || rangeEndMs <= rangeStartMs) {
      return [];
    }
    final out = <PumpBasalInterval>[];
    for (var i = 0; i < mods.length; i++) {
      final mod = mods[i];
      final modStart = mod.time.epochMillis;
      var modEnd = i + 1 < mods.length
          ? mods[i + 1].time.epochMillis
          : rangeEndMs;
      modEnd = modEnd < rangeEndMs ? modEnd : rangeEndMs;
      final effectiveStart = modStart > rangeStartMs ? modStart : rangeStartMs;
      if (modEnd <= effectiveStart) {
        continue;
      }
      out.addAll(_expandProfileMod(mod, effectiveStart, modEnd));
    }
    return _mergeAdjacent(out);
  }

  static List<PumpBasalInterval> _expandProfileMod(
    PumpBasalProfileModificationHistoryRecord mod,
    int rangeStartMs,
    int rangeEndMs,
  ) {
    if (mod.segmentRatesUnitsPerHour.isEmpty) {
      return [];
    }
    final out = <PumpBasalInterval>[];
    PumpBasalInterval? pending;
    final dayStartMs = _startOfLocalDay(rangeStartMs);
    final dayEndMs = _startOfLocalDay(rangeEndMs) + 24 * 3600000;
    for (var day = dayStartMs; day < dayEndMs && day < rangeEndMs; day += 86400000) {
      for (var seg = 0; seg < PumpProtocolUtil.basalProfileSegments; seg++) {
        final segStart = day + seg * segmentMs;
        final segEnd = segStart + segmentMs;
        if (segEnd <= rangeStartMs || segStart >= rangeEndMs) {
          continue;
        }
        final ivStart = segStart > rangeStartMs ? segStart : rangeStartMs;
        final ivEnd = segEnd < rangeEndMs ? segEnd : rangeEndMs;
        if (ivEnd <= ivStart) {
          continue;
        }
        final rate = seg < mod.segmentRatesUnitsPerHour.length
            ? mod.segmentRatesUnitsPerHour[seg]
            : 0.0;
        pending = _appendMergedInterval(
          out,
          pending,
          PumpBasalInterval(
            startMs: ivStart,
            endMs: ivEnd,
            rateUnitsPerHour: rate,
            type: PumpBasalInterval.typeStandard,
          ),
        );
      }
    }
    if (pending != null) {
      out.add(pending);
    }
    return out;
  }

  static void _applyTempBasalHistory(
    List<PumpBasalInterval> intervals,
    List<PumpBasalIndexedHistoryRecord>? tempHistory,
    PumpBasicStatus? basicStatus,
    int bindMs,
    int fillStartMs,
  ) {
    if (tempHistory == null || tempHistory.isEmpty) {
      return;
    }
    final sorted = List<PumpBasalIndexedHistoryRecord>.from(tempHistory)
      ..sort((a, b) => _tempRecordStartMs(a).compareTo(_tempRecordStartMs(b)));
    for (final rec in sorted) {
      if (rec.recordType != PumpBasalIndexedHistoryRecord.recordTypeTempBasal) {
        continue;
      }
      var startMs = _tempRecordStartMs(rec);
      var endMs = _tempRecordEndMs(rec);
      if (endMs <= startMs) {
        continue;
      }
      if (bindMs > 0) {
        if (endMs <= bindMs) {
          continue;
        }
        if (startMs < bindMs) {
          startMs = bindMs;
        }
      }
      if (fillStartMs > 0) {
        if (endMs <= fillStartMs) {
          continue;
        }
        if (startMs < fillStartMs) {
          startMs = fillStartMs;
        }
      }
      final rate = _resolveTempHistoryRate(rec, basicStatus);
      if (rate < 0) {
        continue;
      }
      _applyTempBasalOverStandard(intervals, (startMs, endMs), rate);
    }
  }

  static double _resolveTempHistoryRate(
    PumpBasalIndexedHistoryRecord rec,
    PumpBasicStatus? basicStatus,
  ) {
    if (rec.tempBasalMethod == PumpBasalIndexedHistoryRecord.tempMethodRate) {
      return rec.rateUnitsPerHour;
    }
    if (rec.tempBasalMethod ==
            PumpBasalIndexedHistoryRecord.tempMethodPercent &&
        basicStatus != null) {
      return basicStatus.currentBasalUnitsPerHour *
          rec.rateUnitsPerHour /
          100;
    }
    return rec.rateUnitsPerHour;
  }

  static int _tempRecordStartMs(PumpBasalIndexedHistoryRecord rec) {
    if (rec.startTime.epochMillis > 0) {
      return PumpDateUtils.truncateEpochToMinute(rec.startTime.epochMillis);
    }
    return PumpDateUtils.truncateEpochToMinute(rec.endTime.epochMillis);
  }

  static int _tempRecordEndMs(PumpBasalIndexedHistoryRecord rec) {
    final start = _tempRecordStartMs(rec);
    if (rec.endTime.epochMillis > start) {
      return PumpDateUtils.truncateEpochToMinute(rec.endTime.epochMillis);
    }
    if (start <= 0 || rec.durationMinutes <= 0) {
      return start;
    }
    return start + rec.durationMinutes * 60000;
  }

  static (int, int) _resolveRunningTempWindow(
    int durationHalfHours,
    int elapsedSeconds,
    int nowMs,
  ) {
    final durationMs = durationHalfHours * segmentMs;
    final elapsedMs = elapsedSeconds > 0 ? elapsedSeconds * 1000 : 0;
    final startMs = PumpDateUtils.truncateEpochToMinute(nowMs - elapsedMs);
    final endMs = startMs + durationMs;
    return (startMs, endMs);
  }

  static void _applyPersistedTempBasalIntervals(
    List<PumpBasalInterval> intervals,
    List<PumpBasalInterval> persistedTemp,
  ) {
    for (final temp in persistedTemp) {
      if (temp.rateUnitsPerHour < 0) {
        continue;
      }
      _applyTempBasalOverStandard(
        intervals,
        (temp.startMs, temp.endMs),
        temp.rateUnitsPerHour,
      );
    }
  }

  static void _applyTempBasalOverStandard(
    List<PumpBasalInterval> intervals,
    (int, int) window,
    double tempRateUph,
  ) {
    if (tempRateUph < 0) {
      return;
    }
    final overlayStart = PumpDateUtils.truncateEpochToMinute(window.$1);
    final overlayEnd = PumpDateUtils.truncateEpochToMinute(window.$2);
    if (overlayEnd <= overlayStart) {
      return;
    }
    final next = <PumpBasalInterval>[];
    for (final iv in intervals) {
      if (iv.type != PumpBasalInterval.typeStandard) {
        next.add(iv);
        continue;
      }
      if (iv.endMs <= overlayStart || iv.startMs >= overlayEnd) {
        next.add(iv);
        continue;
      }
      if (iv.startMs < overlayStart) {
        next.add(
          PumpBasalInterval(
            startMs: iv.startMs,
            endMs: overlayStart,
            rateUnitsPerHour: iv.rateUnitsPerHour,
            type: PumpBasalInterval.typeStandard,
          ),
        );
      }
      final overlapStart = iv.startMs > overlayStart ? iv.startMs : overlayStart;
      final overlapEnd = iv.endMs < overlayEnd ? iv.endMs : overlayEnd;
      if (overlapEnd > overlapStart) {
        next.add(
          PumpBasalInterval(
            startMs: overlapStart,
            endMs: overlapEnd,
            rateUnitsPerHour: tempRateUph,
            type: PumpBasalInterval.typeTemp,
          ),
        );
      }
      if (iv.endMs > overlayEnd) {
        next.add(
          PumpBasalInterval(
            startMs: overlayEnd,
            endMs: iv.endMs,
            rateUnitsPerHour: iv.rateUnitsPerHour,
            type: PumpBasalInterval.typeStandard,
          ),
        );
      }
    }
    intervals
      ..clear()
      ..addAll(_coalesceBasalIntervals(next));
  }

  static List<PumpBasalInterval> _coalesceBasalIntervals(
    List<PumpBasalInterval> list,
  ) {
    if (list.isEmpty) {
      return [];
    }
    final sorted = List<PumpBasalInterval>.from(list)
      ..sort((a, b) {
        final cmp = a.startMs.compareTo(b.startMs);
        if (cmp != 0) {
          return cmp;
        }
        return b.endMs.compareTo(a.endMs);
      });
    final merged = <PumpBasalInterval>[];
    for (final iv in sorted) {
      if (iv.endMs <= iv.startMs) {
        continue;
      }
      var absorbed = false;
      for (var i = 0; i < merged.length; i++) {
        if (_canCoalesceBasal(merged[i], iv)) {
          merged[i] = _unionBasal(merged[i], iv);
          absorbed = true;
          break;
        }
      }
      if (!absorbed) {
        merged.add(iv);
      }
    }
    return _collapseSameEndSameRate(_mergeAdjacent(merged));
  }

  static List<PumpBasalInterval> _collapseSameEndSameRate(
    List<PumpBasalInterval> list,
  ) {
    final map = <String, PumpBasalInterval>{};
    for (final iv in list) {
      if (iv.endMs <= iv.startMs) {
        continue;
      }
      final end = PumpDateUtils.truncateEpochToMinute(iv.endMs);
      final start = PumpDateUtils.truncateEpochToMinute(iv.startMs);
      final key =
          '${iv.type}|${InsulinDosageFormat.forStorage(iv.rateUnitsPerHour)}|$end';
      final existing = map[key];
      if (existing == null) {
        map[key] = PumpBasalInterval(
          startMs: start,
          endMs: end,
          rateUnitsPerHour: iv.rateUnitsPerHour,
          type: iv.type,
        );
      } else {
        map[key] = PumpBasalInterval(
          startMs: existing.startMs < start ? existing.startMs : start,
          endMs: end,
          rateUnitsPerHour: iv.rateUnitsPerHour,
          type: iv.type,
        );
      }
    }
    return map.values.toList();
  }

  static PumpBasalInterval _unionBasal(PumpBasalInterval a, PumpBasalInterval b) {
    return PumpBasalInterval(
      startMs: a.startMs < b.startMs ? a.startMs : b.startMs,
      endMs: a.endMs > b.endMs ? a.endMs : b.endMs,
      rateUnitsPerHour: a.rateUnitsPerHour,
      type: a.type,
    );
  }

  static bool _canCoalesceBasal(PumpBasalInterval left, PumpBasalInterval right) {
    if (left.type != right.type) {
      return false;
    }
    if (!_ratesMatch(left.rateUnitsPerHour, right.rateUnitsPerHour)) {
      return false;
    }
    final leftEnd = PumpDateUtils.truncateEpochToMinute(left.endMs);
    final rightEnd = PumpDateUtils.truncateEpochToMinute(right.endMs);
    if (leftEnd == rightEnd) {
      return true;
    }
    return right.startMs <= left.endMs + basalCoalesceGapMs &&
        right.endMs >= left.startMs - basalCoalesceGapMs;
  }

  static List<PumpBasalInterval> _mergeAdjacent(List<PumpBasalInterval> list) {
    if (list.isEmpty) {
      return [];
    }
    final sorted = List<PumpBasalInterval>.from(list)
      ..sort((a, b) => a.startMs.compareTo(b.startMs));
    final out = <PumpBasalInterval>[sorted.first];
    for (var i = 1; i < sorted.length; i++) {
      final n = sorted[i];
      final cur = out.last;
      if (_canCoalesceBasal(cur, n)) {
        out[out.length - 1] = PumpBasalInterval(
          startMs: cur.startMs,
          endMs: cur.endMs > n.endMs ? cur.endMs : n.endMs,
          rateUnitsPerHour: cur.rateUnitsPerHour,
          type: cur.type,
        );
      } else {
        out.add(n);
      }
    }
    return out;
  }

  static PumpBasalInterval? _appendMergedInterval(
    List<PumpBasalInterval> out,
    PumpBasalInterval? pending,
    PumpBasalInterval piece,
  ) {
    if (piece.endMs <= piece.startMs) {
      return pending;
    }
    if (pending == null) {
      return piece;
    }
    if (_canCoalesceBasal(pending, piece)) {
      return PumpBasalInterval(
        startMs: pending.startMs,
        endMs: pending.endMs > piece.endMs ? pending.endMs : piece.endMs,
        rateUnitsPerHour: pending.rateUnitsPerHour,
        type: pending.type,
      );
    }
    out.add(pending);
    return piece;
  }

  static bool _ratesMatch(double a, double b) {
    return InsulinDosageFormat.forStorage(a) ==
        InsulinDosageFormat.forStorage(b);
  }

  static int _startOfLocalDay(int epochMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    return DateTime(dt.year, dt.month, dt.day).millisecondsSinceEpoch;
  }

  static PumpSettingsModificationHistoryRecord? _findLastInfusionControlMod(
    List<PumpSettingsModificationHistoryRecord>? records,
  ) {
    if (records == null || records.isEmpty) {
      return null;
    }
    PumpSettingsModificationHistoryRecord? last;
    var lastMs = 0;
    for (final record in records) {
      if (!PumpProtocolUtil.isInfusionControlSettingsMod(
        record.flag,
        record.controlAction,
      )) {
        continue;
      }
      final ms = record.time.epochMillis;
      if (ms >= lastMs) {
        lastMs = ms;
        last = record;
      }
    }
    return last;
  }

  static Future<List<PumpBasalInterval>> _loadTempBasalIntervalsFromCache(
    String pumpSn,
    int fillStartMs,
    int nowMs,
  ) async {
    final raw = await LocalStorage.get('$_tempBasalKeyPrefix$pumpSn');
    if (raw == null || raw.isEmpty) {
      return [];
    }
    try {
      final arr = jsonDecode(raw) as List<dynamic>;
      final out = <PumpBasalInterval>[];
      for (final item in arr) {
        if (item is! Map) {
          continue;
        }
        final start = PumpDateUtils.parseRecordEpochMs('${item['startTime']}');
        final end = PumpDateUtils.parseRecordEpochMs('${item['endTime']}');
        if (end <= fillStartMs || start >= nowMs) {
          continue;
        }
        out.add(
          PumpBasalInterval(
            startMs: start > fillStartMs ? start : fillStartMs,
            endMs: end < nowMs ? end : nowMs,
            rateUnitsPerHour: (item['baseRate'] as num?)?.toDouble() ?? 0,
            type: PumpBasalInterval.typeTemp,
          ),
        );
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  static Future<void> _saveTempBasalCache(
    String pumpSn,
    List<PumpBasalInterval> intervals,
    int fillStartMs,
    int nowMs,
  ) async {
    final temps = intervals
        .where((iv) => iv.isTemp && iv.endMs > fillStartMs && iv.startMs < nowMs)
        .map(
          (iv) => {
            'startTime': PumpDateUtils.formatEpochToStorage(iv.startMs),
            'endTime': PumpDateUtils.formatEpochToStorage(iv.endMs),
            'baseRate': iv.rateUnitsPerHour,
          },
        )
        .toList();
    await LocalStorage.save(
      '$_tempBasalKeyPrefix$pumpSn',
      jsonEncode(temps),
    );
  }
  static PumpWallTime _wallTimeFromEpoch(int epochMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    return PumpWallTime(
      dt.year - PumpProtocolUtil.yearOffset,
      dt.month,
      dt.day,
      dt.hour,
      dt.minute,
      dt.second,
    );
  }
}
