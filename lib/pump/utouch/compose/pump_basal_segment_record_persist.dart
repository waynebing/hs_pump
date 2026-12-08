import 'package:drift/drift.dart' as drift;
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/utouch/execution/pump_execution_record_builder.dart';
import 'package:ecare_health_flutter/pump/utouch/model/pump_basal_segment_history_record.dart';
import 'package:ecare_health_flutter/pump/utouch/model/pump_basal_segment_status.dart';
import 'package:ecare_health_flutter/pump/utouch/protocol/pump_protocol_util.dart';
import 'package:ecare_health_flutter/pump/common/storage/pump_bind_time_helper.dart';
import 'package:ecare_health_flutter/pump/utouch/storage/pump_history_index_store.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';

/// §4.4.3.8 / §5.10 基础率分段直落库（对齐 cgm_dev [PumpRecordRepository]）。
///
/// 落库范围：绑泵时刻 ~ 当前（图表窗口在 UI 层过滤）。
///
/// record_index 约定：
/// - 数字字符串：type=7 泵历史 index
/// - [liveSnapshotRecordIndex]：§5.10 0x02b3 实时当前段
/// - 空串：合成基础率（compose 补齐），与实时段区分
abstract final class PumpBasalSegmentRecordPersist {
  static const String _tag = 'PumpBasalSegmentPersist';

  /// §5.10 实时运行段标记；合成基础率仍用空 record_index。
  static const String liveSnapshotRecordIndex = '@live';

  static bool isLiveSnapshotRecord(PumpBasalRecord row) {
    return row.recordIndex.trim() == liveSnapshotRecordIndex;
  }

  /// 上传服务端时忽略实时段标记。
  static bool isUploadableRecordIndex(String recordIndex) {
    final trimmed = recordIndex.trim();
    return trimmed.isNotEmpty && trimmed != liveSnapshotRecordIndex;
  }

  static Future<int> saveBasalSegmentIndexedBatch({
    required String pumpSn,
    required List<PumpBasalSegmentHistoryRecord> records,
    bool skipRunningWhenStatusReceived = false,
  }) async {
    if (pumpSn.isEmpty || records.isEmpty) {
      return 0;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final bindFloorMs = await PumpBindTimeHelper.persistWindowStartMs(pumpSn);
    var saved = 0;
    int? indexStartPrev;
    int? indexEnd;
    var indexBumps = 0;

    Future<void> trackIndexBump(
      ({int prev, int index})? bump,
    ) async {
      if (bump == null) {
        return;
      }
      indexStartPrev ??= bump.prev;
      indexEnd = bump.index;
      indexBumps++;
    }

    for (final record in records) {
      if (PumpBasalSegmentHistoryRecord.isPauseInfusionType(record.recordType)) {
        await trackIndexBump(await _advanceBasalSegmentIndex(pumpSn, record));
        continue;
      }
      if (skipRunningWhenStatusReceived && record.isRunning) {
        await trackIndexBump(await _advanceBasalSegmentIndex(pumpSn, record));
        continue;
      }
      final attempt = await _persistSegmentRecord(
        pumpSn: pumpSn,
        record: record,
        bindFloorMs: bindFloorMs,
        nowMs: now,
        isLiveSnapshot: false,
      );
      if (attempt.advanceIndex) {
        await trackIndexBump(await _advanceBasalSegmentIndex(pumpSn, record));
      }
      if (attempt.saved) {
        saved++;
      }
    }
    if (indexBumps > 0 && indexStartPrev != null && indexEnd != null) {
      LogUtil().logI(
        tag: 'PumpHistoryIndex',
        msg: 'sn=$pumpSn type=${PumpProtocolUtil.indexedHistoryTypeLabel(PumpProtocolUtil.indexTypeBasalSegment)} '
            'lastIndex $indexStartPrev -> $indexEnd ($indexBumps records in batch)',
      );
    }
    LogUtil().logI(
      tag: _tag,
      msg: 'saveBasalSegmentIndexedBatch sn=$pumpSn saved=$saved total=${records.length}',
    );
    return saved;
  }

  static Future<bool> saveBasalSegmentStatus({
    required String pumpSn,
    required PumpBasalSegmentStatus status,
  }) async {
    if (pumpSn.isEmpty ||
        PumpBasalSegmentHistoryRecord.isPauseInfusionType(status.recordType)) {
      return false;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final bindFloorMs = await PumpBindTimeHelper.persistWindowStartMs(pumpSn);
    final pseudo = PumpBasalSegmentHistoryRecord(
      startTime: status.startTime,
      recordType: status.recordType,
      rateUnitsPerHour: status.rateUnitsPerHour,
      percent: status.percent,
      runStatus: status.runStatus,
      endTime: status.endTime,
      historyIndex: -1,
    );
    final attempt = await _persistSegmentRecord(
      pumpSn: pumpSn,
      record: pseudo,
      bindFloorMs: bindFloorMs,
      nowMs: now,
      isLiveSnapshot: true,
    );
    return attempt.saved;
  }

  /// 同步后清理重叠：仅删除/合并 §5.10 实时段；合成段（空 index）只做尾部裁剪。
  static Future<int> reconcileStoredOverlaps(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return 0;
    }
    final rows = await DBUtil().getPumpBasal(pumpSn);
    final indexed =
        rows.where((r) => isUploadableRecordIndex(r.recordIndex)).toList();
    final unindexed = rows.where((r) => !isUploadableRecordIndex(r.recordIndex)).toList();
    if (indexed.isEmpty || unindexed.isEmpty) {
      return 0;
    }
    var adjusted = 0;
    final deleteIds = <int>{};
    for (final hist in indexed) {
      if (hist.id == null) {
        continue;
      }
      var histEnd = hist.endTime;
      for (final other in unindexed) {
        if (other.id == null || deleteIds.contains(other.id)) {
          continue;
        }
        if (!_sameTypeAndRateRow(hist, other)) {
          continue;
        }
        if (!_timeRangesOverlapMs(
          hist.startTime,
          histEnd,
          other.startTime,
          other.endTime,
        )) {
          continue;
        }
        if (_shouldAbsorbLiveSnapshot(other, hist.startTime)) {
          histEnd = _maxEndTime(histEnd, other.endTime);
          deleteIds.add(other.id!);
          adjusted++;
          continue;
        }
        if (await _trimComposedOverlapBefore(other, hist.startTime)) {
          adjusted++;
        }
      }
      final normalizedEnd = PumpDateUtils.formatForStorage(histEnd);
      if (normalizedEnd != PumpDateUtils.formatForStorage(hist.endTime)) {
        await DBUtil().updatePumpBasalRecord(
          PumpBasalRecord(
            id: hist.id,
            pumpSN: hist.pumpSN,
            startTime: hist.startTime,
            endTime: normalizedEnd,
            baseRate: hist.baseRate,
            basalType: hist.basalType,
            recordIndex: hist.recordIndex,
            needUpload: true,
          ),
        );
      }
    }
    if (deleteIds.isNotEmpty) {
      await DBUtil().deletePumpBasalByIds(deleteIds.toList());
    }
    if (adjusted > 0) {
      LogUtil().logI(
        tag: _tag,
        msg: 'reconcileStoredOverlaps sn=$pumpSn adjusted=$adjusted '
            'removedLive=${deleteIds.length}',
      );
    }
    return adjusted;
  }

  static Future<({int prev, int index})?> _advanceBasalSegmentIndex(
    String pumpSn,
    PumpBasalSegmentHistoryRecord record,
  ) async {
    if (pumpSn.isEmpty || record.historyIndex < 0) {
      return null;
    }
    return PumpHistoryIndexStore.updateMaxIndex(
      pumpSn,
      PumpProtocolUtil.indexTypeBasalSegment,
      record.historyIndex,
      logChange: false,
    );
  }

  static Future<_PersistAttempt> _persistSegmentRecord({
    required String pumpSn,
    required PumpBasalSegmentHistoryRecord record,
    required int bindFloorMs,
    required int nowMs,
    required bool isLiveSnapshot,
  }) async {
    const noSaveAdvance = _PersistAttempt(saved: false, advanceIndex: true);
    final mapped = _mapToStorage(
      record,
      nowMs,
      isLiveSnapshot: isLiveSnapshot,
    );
    if (mapped == null) {
      return noSaveAdvance;
    }
    final startMs = PumpDateUtils.parseRecordEpochMs(mapped.startTime);
    final endMs = PumpDateUtils.parseRecordEpochMs(mapped.endTime);
    if (startMs <= 0 || endMs <= 0) {
      return noSaveAdvance;
    }
    if (!await _clipBasalSegmentStartToBindTime(pumpSn, mapped)) {
      return noSaveAdvance;
    }
    final clippedStart = PumpDateUtils.parseRecordEpochMs(mapped.startTime);
    final clippedEnd = PumpDateUtils.parseRecordEpochMs(mapped.endTime);
    if (bindFloorMs > 0 && clippedEnd < bindFloorMs) {
      return noSaveAdvance;
    }
    if (clippedStart > nowMs) {
      return noSaveAdvance;
    }

    if (await _resolveLiveIndexedOverlap(pumpSn, mapped)) {
      return const _PersistAttempt(saved: true, advanceIndex: true);
    }

    final existing = await DBUtil().findBasalByTypeRateStart(
      pumpSn,
      mapped.startTime,
      mapped.basalType,
      mapped.baseRate,
    );
    if (existing != null && existing.id != null) {
      final mergedEnd = _maxEndTime(existing.endTime, mapped.endTime);
      if (PumpDateUtils.formatForStorage(existing.endTime) == mergedEnd) {
        return noSaveAdvance;
      }
      await DBUtil().updatePumpBasalRecord(
        PumpBasalRecord(
          id: existing.id,
          pumpSN: existing.pumpSN,
          startTime: existing.startTime,
          endTime: mergedEnd,
          baseRate: existing.baseRate,
          basalType: existing.basalType,
          recordIndex: _mergeRecordIndex(existing.recordIndex, mapped.recordIndex),
          needUpload: true,
        ),
      );
      return const _PersistAttempt(saved: true, advanceIndex: true);
    }

    final duplicate = await DBUtil().findMatchingBasal(
      pumpSn,
      mapped.startTime,
      mapped.endTime,
      mapped.basalType,
      mapped.baseRate,
    );
    if (duplicate != null) {
      return noSaveAdvance;
    }

    await DBUtil().insertPumpBasal([
      PumpBasalRecordsCompanion.insert(
        pumpSN: pumpSn,
        startTime: mapped.startTime,
        endTime: mapped.endTime,
        baseRate: drift.Value(mapped.baseRate),
        basalType: drift.Value(mapped.basalType),
        recordIndex: drift.Value(mapped.recordIndex),
        needUpload: const drift.Value(true),
      ),
    ]);
    return const _PersistAttempt(saved: true, advanceIndex: true);
  }

  static Future<bool> _resolveLiveIndexedOverlap(
    String pumpSn,
    _MappedBasalSegment incoming,
  ) async {
    final inStart = PumpDateUtils.parseRecordEpochMs(incoming.startTime);
    final inEnd = PumpDateUtils.parseRecordEpochMs(incoming.endTime);
    if (inStart <= 0 || inEnd <= 0) {
      return false;
    }

    final rows = await DBUtil().getPumpBasal(pumpSn);
    final incomingIsLive = incoming.recordIndex == liveSnapshotRecordIndex;
    final incomingIndexed = isUploadableRecordIndex(incoming.recordIndex);

    if (incomingIndexed) {
      final deleteIds = <int>[];
      for (final row in rows) {
        if (row.id == null || isUploadableRecordIndex(row.recordIndex)) {
          continue;
        }
        if (!_sameTypeAndRateRowMapped(row, incoming)) {
          continue;
        }
        if (!_timeRangesOverlapMs(
          incoming.startTime,
          incoming.endTime,
          row.startTime,
          row.endTime,
        )) {
          continue;
        }
        if (_shouldAbsorbLiveSnapshot(row, incoming.startTime)) {
          incoming.endTime = _maxEndTime(incoming.endTime, row.endTime);
          deleteIds.add(row.id!);
        } else {
          await _trimComposedOverlapBefore(row, incoming.startTime);
        }
      }
      if (deleteIds.isNotEmpty) {
        await DBUtil().deletePumpBasalByIds(deleteIds);
        LogUtil().logI(
          tag: _tag,
          msg: 'absorbed ${deleteIds.length} live basal into indexed segment',
        );
      }
      return false;
    }

    if (!incomingIsLive) {
      return false;
    }

    for (final row in rows) {
      if (row.id == null || !isUploadableRecordIndex(row.recordIndex)) {
        continue;
      }
      if (!_sameTypeAndRateRowMapped(row, incoming)) {
        continue;
      }
      if (!_timeRangesOverlapMs(
        incoming.startTime,
        incoming.endTime,
        row.startTime,
        row.endTime,
      )) {
        continue;
      }
      final mergedEnd = _maxEndTime(row.endTime, incoming.endTime);
      if (PumpDateUtils.formatForStorage(row.endTime) != mergedEnd) {
        await DBUtil().updatePumpBasalRecord(
          PumpBasalRecord(
            id: row.id,
            pumpSN: row.pumpSN,
            startTime: row.startTime,
            endTime: mergedEnd,
            baseRate: row.baseRate,
            basalType: row.basalType,
            recordIndex: row.recordIndex,
            needUpload: true,
          ),
        );
      }
      return true;
    }
    return false;
  }

  /// 实时段（@live 或旧库：起点不早于 indexed 起点）可被 indexed 吸收。
  static bool _shouldAbsorbLiveSnapshot(
    PumpBasalRecord row,
    String indexedStartTime,
  ) {
    if (isLiveSnapshotRecord(row)) {
      return true;
    }
    if (row.recordIndex.trim().isNotEmpty) {
      return false;
    }
    final rowStart = PumpDateUtils.parseRecordEpochMs(row.startTime);
    final indexedStart = PumpDateUtils.parseRecordEpochMs(indexedStartTime);
    if (rowStart <= 0 || indexedStart <= 0) {
      return false;
    }
    return rowStart >= indexedStart;
  }

  /// 合成段与 indexed 重叠时，将合成段 end 裁到 indexed.start（保留前半段）。
  static Future<bool> _trimComposedOverlapBefore(
    PumpBasalRecord row,
    String indexedStartTime,
  ) async {
    if (row.id == null || isLiveSnapshotRecord(row)) {
      return false;
    }
    if (row.recordIndex.trim().isNotEmpty) {
      return false;
    }
    final rowStart = PumpDateUtils.parseRecordEpochMs(row.startTime);
    final rowEnd = PumpDateUtils.parseRecordEpochMs(row.endTime);
    final indexedStart = PumpDateUtils.parseRecordEpochMs(indexedStartTime);
    if (rowStart <= 0 || rowEnd <= 0 || indexedStart <= 0) {
      return false;
    }
    if (rowStart >= indexedStart || indexedStart >= rowEnd) {
      return false;
    }
    final trimmedEnd = PumpDateUtils.formatEpochToStorage(
      PumpDateUtils.truncateEpochToMinute(indexedStart),
    );
    if (PumpDateUtils.formatForStorage(row.endTime) == trimmedEnd) {
      return false;
    }
    if (PumpDateUtils.parseRecordEpochMs(trimmedEnd) <= rowStart) {
      await DBUtil().deletePumpBasalByIds([row.id!]);
      return true;
    }
    await DBUtil().updatePumpBasalRecord(
      PumpBasalRecord(
        id: row.id,
        pumpSN: row.pumpSN,
        startTime: row.startTime,
        endTime: trimmedEnd,
        baseRate: row.baseRate,
        basalType: row.basalType,
        recordIndex: row.recordIndex,
        needUpload: true,
      ),
    );
    return true;
  }

  static bool _sameTypeAndRateRow(PumpBasalRecord a, PumpBasalRecord b) {
    if (a.basalType != b.basalType) {
      return false;
    }
    return InsulinDosageFormat.equalsForMatch(
      InsulinDosageFormat.forStorage(a.baseRate ?? 0),
      InsulinDosageFormat.forStorage(b.baseRate ?? 0),
    );
  }

  static bool _sameTypeAndRateRowMapped(
    PumpBasalRecord row,
    _MappedBasalSegment incoming,
  ) {
    if (row.basalType != incoming.basalType) {
      return false;
    }
    return InsulinDosageFormat.equalsForMatch(
      InsulinDosageFormat.forStorage(row.baseRate ?? 0),
      InsulinDosageFormat.forStorage(incoming.baseRate),
    );
  }

  static bool _timeRangesOverlapMs(
    String startA,
    String endA,
    String startB,
    String endB,
  ) {
    final a0 = PumpDateUtils.parseRecordEpochMs(startA);
    final a1 = PumpDateUtils.parseRecordEpochMs(endA);
    final b0 = PumpDateUtils.parseRecordEpochMs(startB);
    final b1 = PumpDateUtils.parseRecordEpochMs(endB);
    if (a0 <= 0 || a1 <= 0 || b0 <= 0 || b1 <= 0) {
      return false;
    }
    return a0 < b1 && b0 < a1;
  }

  static _MappedBasalSegment? _mapToStorage(
    PumpBasalSegmentHistoryRecord record,
    int nowMs, {
    required bool isLiveSnapshot,
  }) {
    if (PumpBasalSegmentHistoryRecord.isPauseInfusionType(record.recordType)) {
      return null;
    }
    var startMs = record.startTime.epochMillis;
    if (startMs <= 0) {
      return null;
    }
    startMs = PumpDateUtils.truncateEpochToMinute(startMs);
    var endMs = record.endTime.epochMillis;
    if (endMs > 0) {
      endMs = PumpDateUtils.truncateEpochToMinute(endMs);
    }
    if (endMs <= startMs) {
      if (record.isRunning) {
        // 仍在输注：结束时间用当前时刻，便于图谱延伸；剂量仍按真实时长计算。
        endMs = PumpDateUtils.truncateEpochToMinute(nowMs);
      } else {
        // 已结束且起止同分钟：保留真实事件，不伪造时长；输注量为 0，基础率仍有值。
        endMs = startMs;
      }
    }
    final basalType = _mapBasalType(record.recordType);
    final rate = InsulinDosageFormat.toStorageDouble(
          record.rateUnitsPerHour >= 0 ? record.rateUnitsPerHour : 0,
        ) ??
        0;
    // 泵历史里常见「标准基础率 0 U/h」占位段；绑泵裁剪后会与真实段重叠，图表/上传会显示 0。
    if (!isLiveSnapshot && basalType == 1 && rate <= 0) {
      return null;
    }
    final recordIndex = isLiveSnapshot
        ? liveSnapshotRecordIndex
        : PumpExecutionRecordBuilder.formatRecordIndex(record.historyIndex);
    return _MappedBasalSegment(
      startTime: PumpDateUtils.formatEpochToStorage(startMs),
      endTime: PumpDateUtils.formatEpochToStorage(endMs),
      baseRate: rate,
      basalType: basalType,
      recordIndex: recordIndex,
    );
  }

  static int _mapBasalType(int recordType) {
    if (recordType == PumpBasalSegmentHistoryRecord.recordTypeRateTemp ||
        recordType == PumpBasalSegmentHistoryRecord.recordTypePercentTemp) {
      return 2;
    }
    return 1;
  }

  static Future<bool> _clipBasalSegmentStartToBindTime(
    String pumpSn,
    _MappedBasalSegment incoming,
  ) async {
    final startMs = PumpDateUtils.parseRecordEpochMs(incoming.startTime);
    final endMs = PumpDateUtils.parseRecordEpochMs(incoming.endTime);
    if (startMs <= 0 || endMs <= 0) {
      return false;
    }
    final bindMs = await PumpBindTimeHelper.resolveBindTimeMs(pumpSn);
    if (bindMs <= 0) {
      return true;
    }
    final bindMinute = PumpDateUtils.truncateEpochToMinute(bindMs);
    final endMinute = PumpDateUtils.truncateEpochToMinute(endMs);
    if (endMinute < bindMinute) {
      return false;
    }
    final startMinute = PumpDateUtils.truncateEpochToMinute(startMs);
    if (startMinute >= bindMinute) {
      return true;
    }
    incoming.startTime = PumpDateUtils.formatEpochToStorage(bindMinute);
    return true;
  }

  static String _maxEndTime(String endA, String endB) {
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

  static String _mergeRecordIndex(String current, String incoming) {
    if (current == liveSnapshotRecordIndex) {
      return incoming == liveSnapshotRecordIndex ? current : incoming;
    }
    if (incoming == liveSnapshotRecordIndex) {
      return current;
    }
    if (current.isEmpty) {
      return incoming;
    }
    if (incoming.isEmpty) {
      return current;
    }
    final a = int.tryParse(current);
    final b = int.tryParse(incoming);
    if (a == null) {
      return incoming;
    }
    if (b == null) {
      return current;
    }
    return '${a > b ? a : b}';
  }
}

class _PersistAttempt {
  const _PersistAttempt({
    required this.saved,
    required this.advanceIndex,
  });

  final bool saved;
  final bool advanceIndex;
}

class _MappedBasalSegment {
  _MappedBasalSegment({
    required this.startTime,
    required this.endTime,
    required this.baseRate,
    required this.basalType,
    required this.recordIndex,
  });

  String startTime;
  String endTime;
  final double baseRate;
  final int basalType;
  final String recordIndex;
}
