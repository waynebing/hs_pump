import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';

/// 贴敷泵 0x21/0x22/0x20 协议记录 → 联影泵 SQLite 落库字段。
abstract final class PatchPumpRecordMapper {
  static Map<String, dynamic>? basalFromInfusion(Map<String, dynamic> record) {
    final flag = record['infusionFlag'] as int?;
    if (flag != PatchPumpProtocolConstants.infusionFlagBasal &&
        flag != PatchPumpProtocolConstants.infusionFlagTempBasal) {
      return null;
    }
    final startEpochMs = _epochMs(record['startTimestamp']);
    var endEpochMs = _epochMs(record['finishTimestamp']);
    if (endEpochMs <= 0) {
      endEpochMs = DateTime.now().millisecondsSinceEpoch;
    }
    if (startEpochMs <= 0 || endEpochMs <= startEpochMs) {
      return null;
    }
    final rate = (record['doseX100'] as int? ?? 0) / 100.0;
    return {
      'startTime': PumpDateUtils.formatEpochToStorage(startEpochMs),
      'endTime': PumpDateUtils.formatEpochToStorage(endEpochMs),
      'baseRate': rate,
      'basalType': flag == PatchPumpProtocolConstants.infusionFlagTempBasal ? 2 : 1,
      'recordIndex': _infusionRecordKey(record),
    };
  }

  static Map<String, dynamic>? bolusFromInfusion(Map<String, dynamic> record) {
    final flag = record['infusionFlag'] as int?;
    if (flag == null || flag < PatchPumpProtocolConstants.infusionFlagBolusRegular) {
      return null;
    }
    final startEpochMs = _epochMs(record['startTimestamp']);
    var endEpochMs = _epochMs(record['finishTimestamp']);
    if (endEpochMs <= 0) {
      endEpochMs = DateTime.now().millisecondsSinceEpoch;
    }
    if (startEpochMs <= 0) {
      return null;
    }
    final doseX100 = record['doseX100'] as int? ?? 0;
    final bolusType = switch (flag) {
      PatchPumpProtocolConstants.infusionFlagBolusSquare => 2,
      PatchPumpProtocolConstants.infusionFlagBolusDual => 3,
      _ => 1,
    };
    final dose = doseX100 / 100.0;
    double? targetDosage;
    String? measureEndTime;
    if (endEpochMs > startEpochMs) {
      measureEndTime = PumpDateUtils.formatEpochToSecondStorage(endEpochMs);
    }
    if (flag == PatchPumpProtocolConstants.infusionFlagBolusDual) {
      final squareDoseX100 = record['squareDoseX100'] as int?;
      if (squareDoseX100 != null && squareDoseX100 > 0) {
        targetDosage = squareDoseX100 / 100.0;
      }
      final squareFinishMs = _epochMs(record['squareFinishTimestamp']);
      if (squareFinishMs > startEpochMs) {
        measureEndTime = PumpDateUtils.formatEpochToSecondStorage(squareFinishMs);
      }
    }
    return {
      'measureTime': PumpDateUtils.formatEpochToSecondStorage(
        startEpochMs,
      ),
      'measureEndTime': measureEndTime,
      'dose': InsulinDosageFormat.toStorageDouble(dose),
      'targetDosage': InsulinDosageFormat.toStorageDouble(
        targetDosage ?? dose,
      ),
      'bolusType': bolusType,
      'recordIndex': _infusionRecordKey(record),
    };
  }

  static Map<String, dynamic> alertFromEvent(
    Map<String, dynamic> record, {
    bool? raised,
  }) {
    final timestamp = _epochMs(record['timestamp']);
    final eventCode = record['eventCode'] as int? ?? 0;
    final active = raised ?? (record['eventRaised'] as bool? ?? true);
    return {
      'alertTime': PumpDateUtils.formatEpochToSecondStorage(
        timestamp > 0 ? timestamp : DateTime.now().millisecondsSinceEpoch,
      ),
      'alertType': eventCode,
      'alarmStatus': active ? 1 : 0,
    };
  }

  /// 0x21 应答全量映射。不按绑定时间过滤，设备回了多少条就保留多少条。
  static List<Map<String, dynamic>> alertsFromDeviceEventRecords(
    Iterable<Map<String, dynamic>> protocolRecords,
  ) {
    return protocolRecords
        .map(alertFromEvent)
        .where((row) {
          final alertType = row['alertType'];
          final type = alertType is int
              ? alertType
              : int.tryParse('$alertType') ?? 0;
          return type > 0 && '${row['alertTime'] ?? ''}'.isNotEmpty;
        })
        .toList(growable: false);
  }

  static Map<String, dynamic> alertFromLiveEvent({
    required int eventCode,
    required bool raised,
    required DateTime occurredAt,
  }) =>
      {
        'alertTime': PumpDateUtils.formatEpochToSecondStorage(
          occurredAt.millisecondsSinceEpoch,
        ),
        'alertType': eventCode,
        'alarmStatus': raised ? 1 : 0,
      };

  static Map<String, dynamic> bolusFromDelivered(PatchPumpBolusRecord record) {
    final bolusType = switch (record.infusionFlag) {
      PatchPumpProtocolConstants.infusionFlagBolusSquare => 2,
      PatchPumpProtocolConstants.infusionFlagBolusDual => 3,
      _ => 1,
    };
    return {
      'measureTime': PumpDateUtils.formatEpochToSecondStorage(
        record.finishedAt.millisecondsSinceEpoch,
      ),
      'dose': InsulinDosageFormat.toStorageDouble(record.units),
      'targetDosage': InsulinDosageFormat.toStorageDouble(record.units),
      'bolusType': bolusType,
      'recordIndex': 'd:${record.startedAt.millisecondsSinceEpoch}:${record.infusionFlag}',
    };
  }

  static int _epochMs(dynamic seconds) {
    final value = seconds is int ? seconds : int.tryParse('$seconds') ?? 0;
    return value > 0 ? value * 1000 : 0;
  }

  static String _infusionRecordKey(Map<String, dynamic> record) {
    final flag = record['infusionFlag'] as int? ?? -1;
    final start = record['startTimestamp'] as int? ?? 0;
    return 'p:$start:$flag';
  }
}
