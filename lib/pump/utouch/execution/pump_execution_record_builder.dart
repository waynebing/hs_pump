import 'package:ecare_health_flutter/pump/utouch/model/pump_basal_interval.dart';
import 'package:ecare_health_flutter/pump/utouch/model/pump_bolus_history_record.dart';
import 'package:ecare_health_flutter/pump/utouch/model/pump_bolus_indexed_history_record.dart';
import 'package:ecare_health_flutter/pump/utouch/model/pump_wall_time.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_record_field_mapper.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';

/// 联影泵基础率/大剂量记录 → saveExecution 请求行。
abstract final class PumpExecutionRecordBuilder {
  static Map<String, dynamic> basalFromMap(Map<String, dynamic> map) {
    return {
      'startTime': '${map['startTime'] ?? ''}',
      'endTime': '${map['endTime'] ?? ''}',
      'baseRate': InsulinDosageFormat.toStorageDouble(map['baseRate']),
      'recordType': '${map['recordType'] ?? ''}',
      'recordIndex': '${map['recordIndex'] ?? ''}',
      'basalType': map['basalType'],
    };
  }

  static Map<String, dynamic> bolusFromIndexed(
    PumpBolusIndexedHistoryRecord record,
    String Function(PumpWallTime time) formatTime,
  ) {
    final endText = record.endTime.epochMillis > 0
        ? formatTime(record.endTime)
        : formatTime(record.startTime);
    final dose = InsulinDosageFormat.toStorageDouble(record.effectiveDoseUnits);
    final target = InsulinDosageFormat.toStorageDouble(
      record.targetUnits > 0 ? record.targetUnits : null,
    );
    return {
      'measureTime': endText,
      'measureEndTime':
          record.endTime.epochMillis > record.startTime.epochMillis
              ? endText
              : null,
      'dose': dose,
      'targetDosage': target,
      'bolusType': mapBolusType(record.recordType),
      'recordIndex': formatRecordIndex(record.historyIndex),
    };
  }

  static Map<String, dynamic> bolusFromLegacy(
    PumpBolusHistoryRecord record,
    String measureTime,
  ) {
    return {
      'measureTime': measureTime,
      'dose': InsulinDosageFormat.toStorageDouble(record.doseUnits),
      'bolusType': 1,
      'recordIndex': '',
    };
  }

  static int mapBasalType(String? recordType) {
    return PumpRecordFieldMapper.mapBasalType(recordType);
  }

  static int mapBolusType(int recordType) {
    return PumpRecordFieldMapper.mapBolusType(recordType);
  }

  static String formatRecordIndex(int historyIndex) {
    return historyIndex < 0 ? '' : '$historyIndex';
  }

  static String? resolveBaseStartTime({
    required Iterable<String> basalStartTimes,
    int? bindTimeMs,
  }) {
    DateTime? earliest;
    for (final text in basalStartTimes) {
      final parsed = DateTime.tryParse(text);
      if (parsed == null) {
        continue;
      }
      if (earliest == null || parsed.isBefore(earliest)) {
        earliest = parsed;
      }
    }
    if (earliest != null) {
      return PumpDateUtils.formatEpochToSecondStorage(
        earliest.millisecondsSinceEpoch,
      );
    }
    if (bindTimeMs != null && bindTimeMs > 0) {
      return PumpDateUtils.formatEpochToSecondStorage(bindTimeMs);
    }
    return null;
  }

  /// 上传前合并相邻、同类型同速率的基础率 pending，保证延长后的整条时间一并上报。
  static List<BasalUploadSegment> coalesceBasalSegmentsForUpload(
    List<BasalUploadSegment> rows,
  ) {
    if (rows.length <= 1) {
      return rows;
    }
    final sorted = List<BasalUploadSegment>.from(rows)
      ..sort((a, b) {
        final sa = PumpDateUtils.parseRecordEpochMs(a.startTime);
        final sb = PumpDateUtils.parseRecordEpochMs(b.startTime);
        return sa.compareTo(sb);
      });
    final merged = <BasalUploadSegment>[];
    for (final row in sorted) {
      if (merged.isEmpty) {
        merged.add(row);
        continue;
      }
      final prev = merged.last;
      if (!_canCoalesceBasalUpload(prev, row)) {
        merged.add(row);
        continue;
      }
      merged[merged.length - 1] = BasalUploadSegment(
        startTime: prev.startTime,
        endTime: _maxBasalEndTime(prev.endTime, row.endTime),
        basalType: prev.basalType,
        baseRate: prev.baseRate,
        recordIndex: prev.recordIndex.isNotEmpty ? prev.recordIndex : row.recordIndex,
      );
    }
    return merged;
  }

  static bool _canCoalesceBasalUpload(
    BasalUploadSegment left,
    BasalUploadSegment right,
  ) {
    if (left.basalType != right.basalType) {
      return false;
    }
    if (!InsulinDosageFormat.equalsForMatch(
      InsulinDosageFormat.forStorage(left.baseRate ?? 0),
      InsulinDosageFormat.forStorage(right.baseRate ?? 0),
    )) {
      return false;
    }
    final leftEnd = PumpDateUtils.truncateEpochToMinute(
      PumpDateUtils.parseRecordEpochMs(left.endTime),
    );
    final rightStart = PumpDateUtils.truncateEpochToMinute(
      PumpDateUtils.parseRecordEpochMs(right.startTime),
    );
    return leftEnd == rightStart;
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

/// 基础上报片段（HTTP saveExecution 用，与 DB 行解耦）。
class BasalUploadSegment {
  const BasalUploadSegment({
    required this.startTime,
    required this.endTime,
    required this.basalType,
    required this.baseRate,
    this.recordIndex = '',
  });

  final String startTime;
  final String endTime;
  final int basalType;
  final double? baseRate;
  final String recordIndex;
}
