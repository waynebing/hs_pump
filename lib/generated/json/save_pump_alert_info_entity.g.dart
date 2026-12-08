import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/save_pump_alert_info_entity.dart';

SavePumpAlertInfoEntity $SavePumpAlertInfoEntityFromJson(
    Map<String, dynamic> json) {
  final SavePumpAlertInfoEntity savePumpAlertInfoEntity = SavePumpAlertInfoEntity();
  final String? pumpSn = jsonConvert.convert<String>(json['pumpSn']);
  if (pumpSn != null) {
    savePumpAlertInfoEntity.pumpSn = pumpSn;
  }
  final String? alertTime = jsonConvert.convert<String>(json['alertTime']);
  if (alertTime != null) {
    savePumpAlertInfoEntity.alertTime = alertTime;
  }
  final int? alertType = jsonConvert.convert<int>(json['alertType']);
  if (alertType != null) {
    savePumpAlertInfoEntity.alertType = alertType;
  }
  final int? alarmStatus = jsonConvert.convert<int>(json['alarmStatus']);
  if (alarmStatus != null) {
    savePumpAlertInfoEntity.alarmStatus = alarmStatus;
  }
  final String? recordIndex = jsonConvert.convert<String>(json['recordIndex']);
  if (recordIndex != null) {
    savePumpAlertInfoEntity.recordIndex = recordIndex;
  }
  return savePumpAlertInfoEntity;
}

Map<String, dynamic> $SavePumpAlertInfoEntityToJson(
    SavePumpAlertInfoEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['pumpSn'] = entity.pumpSn;
  data['alertTime'] = entity.alertTime;
  data['alertType'] = entity.alertType;
  data['alarmStatus'] = entity.alarmStatus;
  data['recordIndex'] = entity.recordIndex;
  return data;
}

extension SavePumpAlertInfoEntityExtension on SavePumpAlertInfoEntity {
  SavePumpAlertInfoEntity copyWith({
    String? pumpSn,
    String? alertTime,
    int? alertType,
    int? alarmStatus,
    String? recordIndex,
  }) {
    return SavePumpAlertInfoEntity()
      ..pumpSn = pumpSn ?? this.pumpSn
      ..alertTime = alertTime ?? this.alertTime
      ..alertType = alertType ?? this.alertType
      ..alarmStatus = alarmStatus ?? this.alarmStatus
      ..recordIndex = recordIndex ?? this.recordIndex;
  }
}