import 'package:drift/drift.dart' as drift;
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/utouch/compose/pump_basal_timeline_composer.dart';
import 'package:ecare_health_flutter/pump/utouch/execution/pump_execution_record_builder.dart';
import 'package:ecare_health_flutter/pump/utouch/model/pump_basal_interval.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';

class _PendingBasal {
  const _PendingBasal({
    required this.interval,
    this.recordIndex = '',
  });

  final PumpBasalInterval interval;
  final String recordIndex;
}

/// 基础率落库：与 cgm_dev PumpRecordRepository 对齐的合并/延长逻辑。
abstract final class PumpBasalRecordPersist {
  static const String _tag = 'PumpBasalPersist';

  static Future<int> persistRecords({
    required String pumpSn,
    required List<Map<String, dynamic>> records,
    bool replaceFromCompose = false,
    int composeFromMs = 0,
    bool needUpload = true,
  }) async {
    if (pumpSn.isEmpty || records.isEmpty) {
      return 0;
    }

    final pending = <_PendingBasal>[];
    for (final raw in records) {
      final iv = _intervalFromSaveMap(raw);
      if (iv != null) {
        pending.add(
          _PendingBasal(
            interval: iv,
            recordIndex: '${raw['recordIndex'] ?? ''}',
          ),
        );
      }
    }
    if (pending.isEmpty) {
      return 0;
    }

    final coalesced = _coalescePending(pending);
    if (coalesced.isEmpty) {
      return 0;
    }

    if (replaceFromCompose && composeFromMs > 0) {
      await DBUtil().deletePumpBasalAfter(pumpSn, composeFromMs);
    }

    var saved = 0;
    var startIndex = 0;
    if (replaceFromCompose && composeFromMs > 0) {
      if (await _tryExtendLatestBasalWithFirstInterval(
        pumpSn,
        composeFromMs,
        coalesced.first.interval,
        needUpload: needUpload,
      )) {
        saved++;
        startIndex = 1;
      }
    }

    for (var i = startIndex; i < coalesced.length; i++) {
      if (await _insertOrMergeInterval(
        pumpSn,
        coalesced[i],
        mergeBySameStartKey: !replaceFromCompose,
        needUpload: needUpload,
      )) {
        saved++;
      }
    }

    if (replaceFromCompose) {
      await DBUtil().dedupeStandardBasalSameEndAndRate(pumpSn);
    }

    LogUtil().logI(
      tag: _tag,
      msg: 'persistRecords sn=$pumpSn saved=$saved coalesced=${coalesced.length}',
    );
    return saved;
  }

  static List<_PendingBasal> _coalescePending(List<_PendingBasal> pending) {
    final intervals =
        pending.map((p) => p.interval).toList(growable: false);
    final merged = PumpBasalTimelineComposer.coalesceBasalIntervals(intervals);
    if (merged.isEmpty) {
      return [];
    }

    return merged.map((iv) {
      var recordIndex = '';
      for (final p in pending) {
        if (!_intervalsOverlap(p.interval, iv)) {
          continue;
        }
        recordIndex = _mergeRecordIndex(recordIndex, p.recordIndex);
      }
      return _PendingBasal(interval: iv, recordIndex: recordIndex);
    }).toList(growable: false);
  }

  static bool _intervalsOverlap(PumpBasalInterval a, PumpBasalInterval b) {
    if (a.type != b.type) {
      return false;
    }
    if (!InsulinDosageFormat.equalsForMatch(
      InsulinDosageFormat.forStorage(a.rateUnitsPerHour),
      InsulinDosageFormat.forStorage(b.rateUnitsPerHour),
    )) {
      return false;
    }
    return a.startMs < b.endMs && a.endMs > b.startMs;
  }

  static String _mergeRecordIndex(String current, String incoming) {
    if (current.isEmpty) {
      return incoming;
    }
    if (incoming.isEmpty) {
      return current;
    }
    final currentIndex = int.tryParse(current);
    final incomingIndex = int.tryParse(incoming);
    if (currentIndex == null) {
      return incoming;
    }
    if (incomingIndex == null) {
      return current;
    }
    return '${currentIndex > incomingIndex ? currentIndex : incomingIndex}';
  }

  static PumpBasalInterval? _intervalFromSaveMap(Map<String, dynamic> map) {
    final startMs = PumpDateUtils.parseRecordEpochMs('${map['startTime'] ?? ''}');
    final endMs = PumpDateUtils.parseRecordEpochMs('${map['endTime'] ?? ''}');
    if (startMs <= 0 || endMs <= startMs) {
      return null;
    }
    final recordType = '${map['recordType'] ?? ''}';
    final basalType = map['basalType'] is int
        ? map['basalType'] as int
        : PumpExecutionRecordBuilder.mapBasalType(recordType);
    final type = basalType == 2
        ? PumpBasalInterval.typeTemp
        : PumpBasalInterval.typeStandard;
    final rate = InsulinDosageFormat.toStorageDouble(map['baseRate']);
    if (rate == null) {
      return null;
    }
    return PumpBasalInterval(
      startMs: startMs,
      endMs: endMs,
      rateUnitsPerHour: rate,
      type: type,
    );
  }

  /// 合成首段与库内最新基础率同速率且时间连续时，仅延长结束时间。
  static Future<bool> _tryExtendLatestBasalWithFirstInterval(
    String pumpSn,
    int composeFromMs,
    PumpBasalInterval firstIv, {
    bool needUpload = true,
  }) async {
    if (firstIv.endMs <= firstIv.startMs || composeFromMs <= 0) {
      return false;
    }
    final latest = await DBUtil().findLatestBasalRecordEndingAt(
      pumpSn,
      composeFromMs,
    );
    if (latest == null || latest.id == null) {
      return false;
    }

    final ivStart = PumpDateUtils.truncateEpochToMinute(firstIv.startMs);
    final latestEnd = PumpDateUtils.truncateEpochToMinute(
      PumpDateUtils.parseRecordEpochMs(latest.endTime),
    );
    if (ivStart != latestEnd) {
      return false;
    }

    final ivBasalType = firstIv.isTemp ? 2 : 1;
    if (latest.basalType != ivBasalType) {
      return false;
    }

    if (!InsulinDosageFormat.equalsForMatch(
      InsulinDosageFormat.forStorage(firstIv.rateUnitsPerHour),
      InsulinDosageFormat.forStorage(latest.baseRate ?? 0),
    )) {
      return false;
    }

    final newEnd = PumpDateUtils.truncateEpochToMinute(firstIv.endMs);
    if (newEnd <= latestEnd) {
      LogUtil().logI(
        tag: _tag,
        msg: 'extend latest basal skipped: end unchanged ${latest.endTime}',
      );
      return true;
    }

    await DBUtil().updatePumpBasalRecord(
      PumpBasalRecord(
        id: latest.id,
        pumpSN: latest.pumpSN,
        startTime: latest.startTime,
        endTime: PumpDateUtils.formatEpochToStorage(newEnd),
        baseRate: latest.baseRate,
        basalType: latest.basalType,
        recordIndex: latest.recordIndex,
        needUpload: latest.needUpload || needUpload,
      ),
    );
    LogUtil().logI(
      tag: _tag,
      msg: 'extend latest basal ${latest.startTime} -> '
          '${PumpDateUtils.formatEpochToStorage(newEnd)} rate=${latest.baseRate}',
    );
    return true;
  }

  static Future<bool> _insertOrMergeInterval(
    String pumpSn,
    _PendingBasal pending, {
    required bool mergeBySameStartKey,
    bool needUpload = true,
  }) async {
    final iv = pending.interval;
    if (iv.endMs <= iv.startMs) {
      return false;
    }

    final recordType = iv.isTemp
        ? PumpBasalInterval.typeTemp
        : PumpBasalInterval.typeStandard;
    final basalType = PumpExecutionRecordBuilder.mapBasalType(recordType);
    final startTime = PumpDateUtils.formatEpochToStorage(iv.startMs);
    final endTime = PumpDateUtils.formatEpochToStorage(iv.endMs);
    final baseRate = InsulinDosageFormat.toStorageDouble(iv.rateUnitsPerHour);

    if (mergeBySameStartKey) {
      final existing = await DBUtil().findBasalByTypeRateStart(
        pumpSn,
        startTime,
        basalType,
        baseRate,
      );
      if (existing != null &&
          await _mergeBasalSegmentBySameKey(existing, endTime)) {
        return true;
      }
    }

    final duplicate = await DBUtil().findMatchingBasal(
      pumpSn,
      startTime,
      endTime,
      basalType,
      baseRate,
    );
    if (duplicate != null) {
      LogUtil().logI(
        tag: _tag,
        msg: 'duplicate skipped start=$startTime end=$endTime',
      );
      return false;
    }

    await DBUtil().insertPumpBasal([
      PumpBasalRecordsCompanion.insert(
        pumpSN: pumpSn,
        startTime: startTime,
        endTime: endTime,
        baseRate: drift.Value(baseRate),
        basalType: drift.Value(basalType),
        recordIndex: drift.Value(pending.recordIndex),
        needUpload: drift.Value(needUpload),
      ),
    ]);
    return true;
  }

  /// 开始时间、类型、速率相同则合一；结束时间取较大值。
  static Future<bool> _mergeBasalSegmentBySameKey(
    PumpBasalRecord existing,
    String incomingEndTime,
  ) async {
    if (existing.id == null) {
      return false;
    }
    final oldEnd = PumpDateUtils.formatForStorage(existing.endTime);
    final mergedEnd = _maxBasalEndTime(existing.endTime, incomingEndTime);
    if (oldEnd == mergedEnd) {
      return false;
    }
    await DBUtil().updatePumpBasalRecord(
      PumpBasalRecord(
        id: existing.id,
        pumpSN: existing.pumpSN,
        startTime: existing.startTime,
        endTime: mergedEnd,
        baseRate: existing.baseRate,
        basalType: existing.basalType,
        recordIndex: existing.recordIndex,
        needUpload: existing.needUpload,
      ),
    );
    LogUtil().logI(
      tag: _tag,
      msg: 'merged key start=${existing.startTime} end=$oldEnd -> $mergedEnd',
    );
    return true;
  }

  static String _maxBasalEndTime(String endA, String endB) {
    final msA = PumpDateUtils.parseRecordEpochMs(endA);
    final msB = PumpDateUtils.parseRecordEpochMs(endB);
    if (msA <= 0) {
      return PumpDateUtils.formatForStorage(endB);
    }
    if (msB <= 0) {
      return PumpDateUtils.formatForStorage(endA);
    }
    return msA >= msB
        ? PumpDateUtils.formatForStorage(endA)
        : PumpDateUtils.formatForStorage(endB);
  }
}
