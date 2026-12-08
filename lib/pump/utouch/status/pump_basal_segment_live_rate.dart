import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';

import '../compose/pump_basal_segment_record_persist.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_profile.dart';
import '../model/pump_basal_segment_history_record.dart';
import '../model/pump_basal_segment_status.dart';
import '../storage/pump_live_status_store.dart';
import '../storage/pump_runtime_pause_store.dart';
import '../storage/pump_runtime_temp_basal_store.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';

/// §5.10 `0x02B3` 实时基础率分段：解析当前正在运行的基础率（U/h）。
///
/// 须同时判断 [PumpBasalSegmentStatus.recordType] 与字段 rate / percent：
/// - 类型 0：暂停注射 → 不展示速率
/// - 类型 1/3：按分段 rate / percent / profile 解析
/// - 类型 2（速率临时）：§0x02B3 的 rate 槽在自百分比临时切换后可能仍残留旧整数（20→0.02），
///   不可靠；展示速率优先 §0x0D02 运行态、§0x0293 已落库分段，最后才用 live rate 字段
abstract final class PumpBasalSegmentLiveRate {
  static Future<PumpBasalSegmentLiveSnapshot> resolveForPump({
    required String pumpSn,
    required PumpBasalSegmentStatus status,
    int? epochMs,
  }) async {
    final profile = await PumpLiveStatusStore.getBasalProfile(pumpSn);
    final nowMs = epochMs ?? DateTime.now().millisecondsSinceEpoch;
    var effectiveStatus = status;
    if (status.recordType == PumpBasalSegmentHistoryRecord.recordTypeRateTemp) {
      final authoritative = await _resolveRateTempAuthoritative(
        pumpSn: pumpSn,
        status: status,
        liveRate: status.rateUnitsPerHour,
        epochMs: nowMs,
      );
      if (authoritative != null && authoritative >= 0) {
        effectiveStatus = status.copyWith(rateUnitsPerHour: authoritative);
      }
    }
    return resolve(
      status: effectiveStatus,
      profile: profile,
      epochMs: nowMs,
    );
  }

  /// 界面展示用：按最新 §5.10 分段 + 基础率方案在 [epochMs] 重算（含 30 分钟档切换）。
  ///
  /// 冷启动/重进 APP 时优先读本地缓存；若临时基础率已结束但 [basalSegmentLive]
  /// 仍为 type=2/3，则回退到 §0x0293 落库分段或 profile 当前档，避免一直显示旧临时速率。
  static Future<double> resolveDisplayRateForPump(
    String pumpSn, {
    int? epochMs,
  }) async {
    if (pumpSn.isEmpty) {
      return -1;
    }
    if (await _isDeliveryPaused(pumpSn)) {
      return -1;
    }
    final nowMs = epochMs ?? DateTime.now().millisecondsSinceEpoch;
    await _reconcileStaleTempBasalState(pumpSn, nowMs);
    final runtimeActive =
        await PumpRuntimeTempBasalStore.isActiveAt(pumpSn, nowMs);

    final status = await PumpLiveStatusStore.getBasalSegmentLiveStatus(pumpSn);
    if (status != null) {
      final tempType = _isTempBasalRecordType(status.recordType);
      // §0x02B3 百分比/速率临时在 run=0 时仍可能继续输注（rate 字段有效）；
      // 须结合运行态窗口判断，不可仅凭 run 回退 profile。
      final tempEnded = tempType &&
          await _isTempBasalLiveSegmentEnded(pumpSn, status, nowMs);
      if (!tempEnded) {
        final snapshot = await resolveForPump(
          pumpSn: pumpSn,
          status: status,
          epochMs: nowMs,
        );
        if (snapshot.isDelivering && snapshot.rateUnitsPerHour >= 0) {
          return _syncAndReturnDisplayRate(pumpSn, snapshot.rateUnitsPerHour);
        }
        if (!tempType) {
          return -1;
        }
      }
    }

    final indexedRate = await _displayRateFromIndexedCovering(pumpSn, nowMs);
    if (indexedRate != null && indexedRate >= 0) {
      return _syncAndReturnDisplayRate(pumpSn, indexedRate);
    }

    if (runtimeActive) {
      final runtimeRate = await _resolveRuntimeTempRate(pumpSn, nowMs);
      if (runtimeRate != null && runtimeRate >= 0) {
        return _syncAndReturnDisplayRate(pumpSn, runtimeRate);
      }
    }

    final profileRate = await _displayRateFromProfile(pumpSn, nowMs);
    if (profileRate != null && profileRate >= 0) {
      return _syncAndReturnDisplayRate(pumpSn, profileRate);
    }

    return _resolveStaleCachedDisplayRate(pumpSn, nowMs);
  }

  /// 解析结果与 [currentBasal] 缓存不一致时写回，保证 UI / savePumpInfo 同源。
  static Future<double> _syncAndReturnDisplayRate(
    String pumpSn,
    double rate,
  ) async {
    if (rate >= 0) {
      await _persistRecoveredDisplayRate(pumpSn, rate);
    }
    return rate;
  }

  /// 兜底：对仍滞留在缓存中的标准分段速率做 profile 槽位对齐。
  static Future<double> _resolveStaleCachedDisplayRate(
    String pumpSn,
    int nowMs,
  ) async {
    final cached = await PumpLiveStatusStore.getCurrentBasal(pumpSn);
    if (cached < 0) {
      return -1;
    }
    final segment = await PumpLiveStatusStore.getBasalSegmentLiveStatus(pumpSn);
    if (segment != null &&
        segment.recordType ==
            PumpBasalSegmentHistoryRecord.recordTypeStandard) {
      final profile = await PumpLiveStatusStore.getBasalProfile(pumpSn);
      final reconciled = _reconcileStandardRateWithProfile(
        segmentRate: cached,
        segmentStartEpochMs: segment.startTime.epochMillis,
        profile: profile,
        nowMs: nowMs,
      );
      return _syncAndReturnDisplayRate(pumpSn, reconciled);
    }
    return cached;
  }

  static bool _isTempBasalRecordType(int recordType) {
    return recordType == PumpBasalSegmentHistoryRecord.recordTypeRateTemp ||
        recordType == PumpBasalSegmentHistoryRecord.recordTypePercentTemp;
  }

  /// 临时基础率 live 分段是否已结束（run=0 且已不在 §0x0502/运行态窗口内）。
  static Future<bool> _isTempBasalLiveSegmentEnded(
    String pumpSn,
    PumpBasalSegmentStatus status,
    int nowMs,
  ) async {
    if (!PumpBasalSegmentHistoryRecord.isRunEnded(status.runStatus)) {
      return false;
    }
    if (await PumpRuntimeTempBasalStore.isActiveAt(pumpSn, nowMs)) {
      return false;
    }
    return true;
  }

  /// 临时基础率窗口已结束或 §0x0293 已有后续标准分段时，清除本地运行态标记。
  static Future<void> _reconcileStaleTempBasalState(
    String pumpSn,
    int nowMs,
  ) async {
    if (pumpSn.isEmpty || !await PumpRuntimeTempBasalStore.isRunning(pumpSn)) {
      return;
    }
    final tempStartMs = await PumpRuntimeTempBasalStore.getStartMs(pumpSn);
    final tempEndMs = await PumpRuntimeTempBasalStore.getEndMs(pumpSn);
    if (tempEndMs > tempStartMs && nowMs >= tempEndMs) {
      await PumpRuntimeTempBasalStore.clearRunning(pumpSn);
      return;
    }
    if (!await PumpRuntimeTempBasalStore.isActiveAt(pumpSn, nowMs)) {
      await PumpRuntimeTempBasalStore.clearRunning(pumpSn);
      return;
    }
    final rows = await DBUtil().getPumpBasal(pumpSn);
    PumpBasalRecord? latestIndexed;
    for (final row in rows) {
      if (!PumpBasalSegmentRecordPersist.isUploadableRecordIndex(
        row.recordIndex,
      )) {
        continue;
      }
      if (latestIndexed == null ||
          _compareRecordIndex(row.recordIndex, latestIndexed.recordIndex) > 0) {
        latestIndexed = row;
      }
    }
    if (latestIndexed == null ||
        latestIndexed.basalType != 1 ||
        tempStartMs <= 0) {
      return;
    }
    final latestStartMs =
        PumpDateUtils.parseRecordEpochMs(latestIndexed.startTime);
    if (latestStartMs >= tempStartMs && latestStartMs <= nowMs) {
      await PumpRuntimeTempBasalStore.clearRunning(pumpSn);
    }
  }

  /// 取当前时刻落在区间内的 §0x0293 落库分段速率（忽略仅作切换点的同分钟起止段）。
  static Future<double?> _displayRateFromIndexedCovering(
    String pumpSn,
    int nowMs,
  ) async {
    if (pumpSn.isEmpty) {
      return null;
    }
    final rows = await DBUtil().getPumpBasal(pumpSn);
    PumpBasalRecord? latestStandard;
    var latestStandardIndex = '';
    for (final row in rows) {
      if (!PumpBasalSegmentRecordPersist.isUploadableRecordIndex(
        row.recordIndex,
      )) {
        continue;
      }
      if (row.basalType != 1) {
        continue;
      }
      if (latestStandard == null ||
          _compareRecordIndex(row.recordIndex, latestStandardIndex) > 0) {
        latestStandard = row;
        latestStandardIndex = row.recordIndex;
      }
    }
    PumpBasalRecord? best;
    var bestStartMs = 0;
    for (final row in rows) {
      if (!PumpBasalSegmentRecordPersist.isUploadableRecordIndex(
        row.recordIndex,
      )) {
        continue;
      }
      final startMs = PumpDateUtils.parseRecordEpochMs(row.startTime);
      var endMs = PumpDateUtils.parseRecordEpochMs(row.endTime);
      if (startMs <= 0) {
        continue;
      }
      if (endMs <= startMs) {
        final isLatestStandardSwitch =
            row.basalType == 1 && row.recordIndex == latestStandardIndex;
        final isOngoingTempBasal = row.basalType == 2 && nowMs >= startMs;
        if (isLatestStandardSwitch && nowMs >= startMs) {
          endMs = nowMs;
        } else if (isOngoingTempBasal) {
          endMs = nowMs;
        } else if (nowMs - startMs > 60000) {
          continue;
        } else {
          endMs = nowMs;
        }
      }
      if (startMs <= nowMs && nowMs <= endMs) {
        if (best == null || startMs >= bestStartMs) {
          best = row;
          bestStartMs = startMs;
        }
      }
    }
    best ??= _latestStandardBeforeNow(latestStandard, nowMs);
    if (best != null) {
      bestStartMs = PumpDateUtils.parseRecordEpochMs(best.startTime);
    }
    final row = best;
    final rate = row?.baseRate;
    if (rate == null || rate < 0) {
      return null;
    }
    final stored = InsulinDosageFormat.toStorageDouble(rate);
    if (stored == null || stored < 0) {
      return null;
    }
    if (row!.basalType == 1) {
      final profile = await PumpLiveStatusStore.getBasalProfile(pumpSn);
      return _reconcileStandardRateWithProfile(
        segmentRate: stored,
        segmentStartEpochMs: bestStartMs,
        profile: profile,
        nowMs: nowMs,
      );
    }
    return stored;
  }

  /// 最新标准分段切换点（start==end）在 [nowMs] 之后仍视为当前标准率。
  static PumpBasalRecord? _latestStandardBeforeNow(
    PumpBasalRecord? latestStandard,
    int nowMs,
  ) {
    if (latestStandard == null) {
      return null;
    }
    final startMs = PumpDateUtils.parseRecordEpochMs(latestStandard.startTime);
    if (startMs <= 0 || startMs > nowMs) {
      return null;
    }
    return latestStandard;
  }

  static Future<double?> _displayRateFromProfile(
    String pumpSn,
    int nowMs,
  ) async {
    final profile = await PumpLiveStatusStore.getBasalProfile(pumpSn);
    final rate = profile?.rateAtEpochMs(nowMs);
    if (rate == null || rate < 0) {
      return null;
    }
    return InsulinDosageFormat.toStorageDouble(rate);
  }

  static Future<void> _persistRecoveredDisplayRate(
    String pumpSn,
    double rate,
  ) async {
    if (pumpSn.isEmpty || rate < 0) {
      return;
    }
    final cached = await PumpLiveStatusStore.getCurrentBasal(pumpSn);
    if (cached >= 0 &&
        InsulinDosageFormat.equalsForMatch(
          InsulinDosageFormat.forStorage(cached),
          InsulinDosageFormat.forStorage(rate),
        )) {
      return;
    }
    await PumpLiveStatusStore.patchCurrentBasal(pumpSn, rate);
  }

  /// §0x0502 / 本地运行态：在 §0x02B3 尚未切到 type=3 或仍返回滞后的 type=1 时保持临时基础率展示。
  static Future<double?> _resolveRuntimeTempRate(
    String pumpSn,
    int epochMs,
  ) async {
    if (!await PumpRuntimeTempBasalStore.isActiveAt(pumpSn, epochMs)) {
      return null;
    }
    final segment = await PumpLiveStatusStore.getBasalSegmentLiveStatus(pumpSn);
    if (segment?.recordType ==
        PumpBasalSegmentHistoryRecord.recordTypeRateTemp) {
      final rate = await PumpRuntimeTempBasalStore.getTempRate(pumpSn);
      if (rate > 0) {
        return InsulinDosageFormat.toStorageDouble(rate);
      }
      return null;
    }
    final mode = await PumpRuntimeTempBasalStore.getMode(pumpSn);
    if (mode == PumpRuntimeTempBasalStore.modeAbsolute) {
      final rate = await PumpRuntimeTempBasalStore.getTempRate(pumpSn);
      if (rate > 0) {
        return InsulinDosageFormat.toStorageDouble(rate);
      }
    }
    if (mode == PumpRuntimeTempBasalStore.modePercent) {
      final profile = await PumpLiveStatusStore.getBasalProfile(pumpSn);
      final percent = await PumpRuntimeTempBasalStore.getPercent(pumpSn);
      if (profile != null && percent > 0) {
        final base = profile.rateAtEpochMs(epochMs);
        if (base >= 0) {
          return InsulinDosageFormat.toStorageDouble(base * percent / 100);
        }
      }
      final fallback = await PumpRuntimeTempBasalStore.getTempRate(pumpSn);
      if (fallback > 0) {
        return InsulinDosageFormat.toStorageDouble(fallback);
      }
    }
    return null;
  }

  static Future<bool> _isDeliveryPaused(String pumpSn) async {
    if (await PumpRuntimePauseStore.isPaused(pumpSn)) {
      return true;
    }
    final delivery = await PumpLiveStatusStore.getDeliveryStatus(pumpSn);
    return delivery?.paused == true;
  }

  static PumpBasalSegmentLiveSnapshot resolve({
    required PumpBasalSegmentStatus status,
    PumpBasalProfile? profile,
    int? epochMs,
  }) {
    if (PumpBasalSegmentHistoryRecord.isPauseInfusionType(status.recordType)) {
      return PumpBasalSegmentLiveSnapshot.notDelivering(status);
    }

    final nowMs = epochMs ?? DateTime.now().millisecondsSinceEpoch;

    final rate = _resolveRateUnitsPerHourFromSegment(status, profile, nowMs);
    if (rate == null || rate < 0) {
      return PumpBasalSegmentLiveSnapshot.notDelivering(status);
    }
    return PumpBasalSegmentLiveSnapshot(
      isDelivering: true,
      rateUnitsPerHour: rate,
      status: status,
    );
  }

  /// type=2 展示速率：§0x0D02 运行态 → §0x0293 落库 → §0x02B3 live 字段。
  static Future<double?> _resolveRateTempAuthoritative({
    required String pumpSn,
    required PumpBasalSegmentStatus status,
    required double liveRate,
    required int epochMs,
  }) async {
    if (await PumpRuntimeTempBasalStore.isActiveAt(pumpSn, epochMs)) {
      final mode = await PumpRuntimeTempBasalStore.getMode(pumpSn);
      if (mode == PumpRuntimeTempBasalStore.modeAbsolute) {
        final rate = await PumpRuntimeTempBasalStore.getTempRate(pumpSn);
        if (rate > 0) {
          return InsulinDosageFormat.toStorageDouble(rate);
        }
      }
    }
    final fromIndexed = await _rateFromIndexedBasalSegment(
      pumpSn: pumpSn,
      status: status,
    );
    if (fromIndexed != null && fromIndexed >= 0) {
      return fromIndexed;
    }
    if (liveRate >= 0) {
      return InsulinDosageFormat.toStorageDouble(liveRate);
    }
    return null;
  }

  /// 取 §0x0293 已落库、可上传的临时基础率分段（优先同起始时刻，否则最新 index）。
  static Future<double?> _rateFromIndexedBasalSegment({
    required String pumpSn,
    required PumpBasalSegmentStatus status,
  }) async {
    if (pumpSn.isEmpty) {
      return null;
    }
    final rows = await DBUtil().getPumpBasal(pumpSn);
    if (rows.isEmpty) {
      return null;
    }
    const tempBasalType = 2;
    final segmentStartMs = PumpDateUtils.truncateEpochToMinute(
      status.startTime.epochMillis,
    );
    PumpBasalRecord? matched;
    PumpBasalRecord? latest;
    for (final row in rows) {
      if (row.basalType != tempBasalType) {
        continue;
      }
      if (!PumpBasalSegmentRecordPersist.isUploadableRecordIndex(
        row.recordIndex,
      )) {
        continue;
      }
      final rowStartMs = PumpDateUtils.truncateEpochToMinute(
        PumpDateUtils.parseRecordEpochMs(row.startTime),
      );
      if (segmentStartMs > 0 && rowStartMs == segmentStartMs) {
        if (matched == null ||
            _compareRecordIndex(row.recordIndex, matched.recordIndex) > 0) {
          matched = row;
        }
      }
      if (latest == null ||
          _compareRecordIndex(row.recordIndex, latest.recordIndex) > 0) {
        latest = row;
      }
    }
    final picked = matched ?? latest;
    final rate = picked?.baseRate;
    if (rate == null || rate < 0) {
      return null;
    }
    return InsulinDosageFormat.toStorageDouble(rate);
  }

  static int _compareRecordIndex(String a, String b) {
    final ai = int.tryParse(a.trim());
    final bi = int.tryParse(b.trim());
    if (ai != null && bi != null) {
      return ai.compareTo(bi);
    }
    return a.compareTo(b);
  }

  static int _profileSlotIndex(int epochMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    final minutesOfDay = dt.hour * 60 + dt.minute;
    return (minutesOfDay ~/ PumpBasalProfile.slotMinutes)
        .clamp(0, PumpBasalProfile.segmentCount - 1);
  }

  /// 标准基础率分段跨 30 分钟档时，以 profile 当前档为准（与 percent 临时基础率同源）。
  static double _reconcileStandardRateWithProfile({
    required double segmentRate,
    required int segmentStartEpochMs,
    required PumpBasalProfile? profile,
    required int nowMs,
  }) {
    final storedSegment =
        InsulinDosageFormat.toStorageDouble(segmentRate) ?? segmentRate;
    if (profile == null || segmentStartEpochMs <= 0) {
      return storedSegment;
    }
    if (_profileSlotIndex(segmentStartEpochMs) == _profileSlotIndex(nowMs)) {
      return storedSegment;
    }
    final profileRate = profile.rateAtEpochMs(nowMs);
    if (profileRate < 0) {
      return storedSegment;
    }
    final storedProfile = InsulinDosageFormat.toStorageDouble(profileRate);
    if (storedProfile == null) {
      return storedSegment;
    }
    if (InsulinDosageFormat.equalsForMatch(
      InsulinDosageFormat.forStorage(storedSegment),
      InsulinDosageFormat.forStorage(storedProfile),
    )) {
      return storedSegment;
    }
    return storedProfile;
  }

  static double? _resolveRateUnitsPerHourFromSegment(
    PumpBasalSegmentStatus status,
    PumpBasalProfile? profile,
    int nowMs,
  ) {
    switch (status.recordType) {
      case PumpBasalSegmentHistoryRecord.recordTypeStandard:
        if (status.rateUnitsPerHour > 0) {
          return _reconcileStandardRateWithProfile(
            segmentRate: status.rateUnitsPerHour,
            segmentStartEpochMs: status.startTime.epochMillis,
            profile: profile,
            nowMs: nowMs,
          );
        }
        final fromProfile = profile?.rateAtEpochMs(nowMs);
        if (fromProfile != null && fromProfile >= 0) {
          return InsulinDosageFormat.toStorageDouble(fromProfile);
        }
        return InsulinDosageFormat.toStorageDouble(
          status.rateUnitsPerHour >= 0 ? status.rateUnitsPerHour : 0,
        );
      case PumpBasalSegmentHistoryRecord.recordTypeRateTemp:
        if (status.rateUnitsPerHour >= 0) {
          return InsulinDosageFormat.toStorageDouble(status.rateUnitsPerHour);
        }
        return null;
      case PumpBasalSegmentHistoryRecord.recordTypePercentTemp:
        return _resolvePercentTempRate(status, profile, nowMs);
      default:
        return null;
    }
  }

  static double? _resolvePercentTempRate(
    PumpBasalSegmentStatus status,
    PumpBasalProfile? profile,
    int nowMs,
  ) {
    if (status.percent > 0 && profile != null) {
      final base = profile.rateAtEpochMs(nowMs);
      if (base >= 0) {
        final fromProfile =
            InsulinDosageFormat.toStorageDouble(base * status.percent / 100);
        if (fromProfile != null && fromProfile >= 0) {
          return fromProfile;
        }
      }
    }
    if (status.rateUnitsPerHour > 0) {
      return InsulinDosageFormat.toStorageDouble(status.rateUnitsPerHour);
    }
    return null;
  }
}

/// `0x02B3` 解析结果：是否正在输注基础率及对应速率。
class PumpBasalSegmentLiveSnapshot {
  const PumpBasalSegmentLiveSnapshot({
    required this.isDelivering,
    required this.rateUnitsPerHour,
    required this.status,
  });

  factory PumpBasalSegmentLiveSnapshot.notDelivering(
    PumpBasalSegmentStatus status,
  ) =>
      PumpBasalSegmentLiveSnapshot(
        isDelivering: false,
        rateUnitsPerHour: -1,
        status: status,
      );

  final bool isDelivering;
  final double rateUnitsPerHour;
  final PumpBasalSegmentStatus status;

  @override
  String toString() {
    if (!isDelivering) {
      return 'BasalLive{delivering=false, type=${status.recordType}, '
          'run=${status.runStatus}}';
    }
    return 'BasalLive{delivering=true, rate=$rateUnitsPerHour U/h, '
        'type=${status.recordType}, run=${status.runStatus}}';
  }
}
