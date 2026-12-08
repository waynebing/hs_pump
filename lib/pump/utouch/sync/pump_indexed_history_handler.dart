import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/common/persistence/pump_record_repository.dart';

import '../execution/pump_execution_record_builder.dart';
import '../model/pump_basal_indexed_history_record.dart';
import '../model/pump_basal_profile_modification_history_record.dart';
import '../model/pump_basal_segment_history_record.dart';
import '../model/pump_bolus_history_record.dart';
import '../model/pump_bolus_indexed_history_record.dart';
import '../model/pump_history_stream_ack.dart';
import '../model/pump_settings_modification_history_record.dart';
import '../model/pump_wall_time.dart';
import '../protocol/pump_protocol_util.dart';
import 'package:ecare_health_flutter/pump/common/storage/pump_bind_time_helper.dart';
import '../storage/pump_history_index_store.dart';

/// 索引历史上传：推进本地 max index，并在非同步采集期落库大剂量等。
abstract final class PumpIndexedHistoryHandler {
  static const String _tag = 'PumpIndexedHandler';

  static Future<void> updateIndexesFromStreamAck(
    String pumpSn,
    PumpHistoryStreamAck ack, {
    bool deferBasalSegmentIndex = false,
  }) async {
    if (pumpSn.isEmpty || !ack.hasRecords) {
      return;
    }
    final batch = <int, ({int startPrev, int endIndex, int bumps})>{};
    for (final rec in ack.records) {
      final bump = await updateIndexFromRecord(
        pumpSn,
        rec,
        deferBasalSegmentIndex: deferBasalSegmentIndex,
        logChange: false,
      );
      if (bump == null) {
        continue;
      }
      final existing = batch[bump.historyType];
      if (existing == null) {
        batch[bump.historyType] = (
          startPrev: bump.prev,
          endIndex: bump.index,
          bumps: 1,
        );
      } else {
        batch[bump.historyType] = (
          startPrev: existing.startPrev,
          endIndex: bump.index,
          bumps: existing.bumps + 1,
        );
      }
    }
    for (final entry in batch.entries) {
      final summary = entry.value;
      LogUtil().logI(
        tag: _tag,
        msg: 'sn=$pumpSn type=${PumpProtocolUtil.indexedHistoryTypeLabel(entry.key)} '
            'lastIndex ${summary.startPrev} -> ${summary.endIndex} '
            '(${summary.bumps} records in ack)',
      );
    }
  }

  static Future<({int historyType, int prev, int index})?> updateIndexFromRecord(
    String pumpSn,
    Object? rec, {
    bool deferBasalSegmentIndex = false,
    bool logChange = true,
  }) async {
    if (pumpSn.isEmpty || rec == null) {
      return null;
    }
    if (rec is PumpBasalProfileModificationHistoryRecord) {
      if (rec.historyIndex >= 0) {
        final bump = await PumpHistoryIndexStore.updateMaxIndex(
          pumpSn,
          PumpProtocolUtil.indexTypeBasalProfileMod,
          rec.historyIndex,
          logChange: logChange,
        );
        if (bump != null) {
          return (
            historyType: PumpProtocolUtil.indexTypeBasalProfileMod,
            prev: bump.prev,
            index: bump.index,
          );
        }
      }
    } else if (rec is PumpBasalIndexedHistoryRecord) {
      if (rec.historyIndex >= 0) {
        final bump = await PumpHistoryIndexStore.updateMaxIndex(
          pumpSn,
          PumpProtocolUtil.indexTypeBasalTemp,
          rec.historyIndex,
          logChange: logChange,
        );
        if (bump != null) {
          return (
            historyType: PumpProtocolUtil.indexTypeBasalTemp,
            prev: bump.prev,
            index: bump.index,
          );
        }
      }
    } else if (rec is PumpBasalSegmentHistoryRecord) {
      if (deferBasalSegmentIndex) {
        return null;
      }
      if (rec.historyIndex >= 0) {
        final bump = await PumpHistoryIndexStore.updateMaxIndex(
          pumpSn,
          PumpProtocolUtil.indexTypeBasalSegment,
          rec.historyIndex,
          logChange: logChange,
        );
        if (bump != null) {
          return (
            historyType: PumpProtocolUtil.indexTypeBasalSegment,
            prev: bump.prev,
            index: bump.index,
          );
        }
      }
    } else if (rec is PumpSettingsModificationHistoryRecord) {
      if (rec.historyIndex >= 0) {
        final bump = await PumpHistoryIndexStore.updateMaxIndex(
          pumpSn,
          PumpProtocolUtil.indexTypeSettingsMod,
          rec.historyIndex,
          logChange: logChange,
        );
        if (bump != null) {
          return (
            historyType: PumpProtocolUtil.indexTypeSettingsMod,
            prev: bump.prev,
            index: bump.index,
          );
        }
      }
    } else if (rec is PumpBolusIndexedHistoryRecord) {
      if (rec.historyIndex >= 0) {
        final bump = await PumpHistoryIndexStore.updateMaxIndex(
          pumpSn,
          PumpProtocolUtil.indexTypeBolus,
          rec.historyIndex,
          logChange: logChange,
        );
        if (bump != null) {
          return (
            historyType: PumpProtocolUtil.indexTypeBolus,
            prev: bump.prev,
            index: bump.index,
          );
        }
      }
    }
    return null;
  }

  static Future<bool> shouldPersistBolusIndexed(
    String pumpSn,
    PumpBolusIndexedHistoryRecord record,
  ) async {
    if (record.effectiveDoseUnits <= 0) {
      return false;
    }
    return PumpBindTimeHelper.isOnOrAfterBind(pumpSn, record.chartEpochMillis);
  }

  /// 非全量/增量采集期的 0x0293 流式应答：仅落库大剂量（基础率仍走合成器）。
  static Future<bool> persistOrphanStreamAck(
    String pumpSn,
    String pumpMac,
    PumpHistoryStreamAck ack,
  ) async {
    if (pumpSn.isEmpty || !ack.hasRecords) {
      return false;
    }
    final records = <Map<String, dynamic>>[];
    for (final rec in ack.records) {
      if (rec is! PumpBolusIndexedHistoryRecord) {
        continue;
      }
      if (!await shouldPersistBolusIndexed(pumpSn, rec)) {
        continue;
      }
      final dose = rec.effectiveDoseUnits;
      if (dose <= 0) {
        continue;
      }
      records.add(
        PumpExecutionRecordBuilder.bolusFromIndexed(rec, _formatWallTime),
      );
    }
    if (records.isEmpty) {
      return false;
    }
    await PumpRecordRepository.instance.saveBolusRecords({
      'type': 'bolusRecords',
      'pumpSN': pumpSn,
      'records': records,
    });
    LogUtil().logI(tag: _tag, msg: 'orphan stream ack saved bolus=${records.length}');
    return true;
  }

  /// 协议 4.7 近 2h / 4.1 大剂量历史（非索引）。
  static Future<bool> persistLegacyBolusHistory(
    String pumpSn,
    List<PumpBolusHistoryRecord> records,
  ) async {
    if (pumpSn.isEmpty || records.isEmpty) {
      return false;
    }
    final rows = <Map<String, dynamic>>[];
    for (final r in records) {
      if (r.doseUnits <= 0) {
        continue;
      }
      final endMs = r.endTime.epochMillis;
      if (!await PumpBindTimeHelper.isOnOrAfterBind(pumpSn, endMs)) {
        continue;
      }
      rows.add(
        PumpExecutionRecordBuilder.bolusFromLegacy(
          r,
          _formatWallTime(r.endTime),
        ),
      );
    }
    if (rows.isEmpty) {
      return false;
    }
    await PumpRecordRepository.instance.saveBolusRecords({
      'type': 'bolusRecords',
      'pumpSN': pumpSn,
      'records': rows,
    });
    LogUtil().logI(tag: _tag, msg: 'legacy bolus history saved count=${rows.length}');
    return true;
  }

  static String _formatWallTime(PumpWallTime time) {
    if (time.epochMillis <= 0) {
      return MyDateUtil.formatyDateMdHmss(DateTime.now());
    }
    return MyDateUtil.formatyDateMdHmss(
      DateTime.fromMillisecondsSinceEpoch(time.epochMillis),
    );
  }
}
