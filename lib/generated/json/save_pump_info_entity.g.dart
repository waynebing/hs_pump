import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/save_pump_info_entity.dart';

SavePumpInfoEntity $SavePumpInfoEntityFromJson(Map<String, dynamic> json) {
  final SavePumpInfoEntity savePumpInfoEntity = SavePumpInfoEntity();
  final String? manufacturer = jsonConvert.convert<String>(
      json['manufacturer']);
  if (manufacturer != null) {
    savePumpInfoEntity.manufacturer = manufacturer;
  }
  final String? equipmentType = jsonConvert.convert<String>(
      json['equipmentType']);
  if (equipmentType != null) {
    savePumpInfoEntity.equipmentType = equipmentType;
  }
  final int? communicationMethod = jsonConvert.convert<int>(
      json['communicationMethod']);
  if (communicationMethod != null) {
    savePumpInfoEntity.communicationMethod = communicationMethod;
  }
  final String? pumpSn = jsonConvert.convert<String>(json['pumpSn']);
  if (pumpSn != null) {
    savePumpInfoEntity.pumpSn = pumpSn;
  }
  final int? battery = jsonConvert.convert<int>(json['battery']);
  if (battery != null) {
    savePumpInfoEntity.battery = battery;
  }
  final double? surplus = jsonConvert.convert<double>(json['surplus']);
  if (surplus != null) {
    savePumpInfoEntity.surplus = surplus;
  }
  final double? basalRate = jsonConvert.convert<double>(json['basalRate']);
  if (basalRate != null) {
    savePumpInfoEntity.basalRate = basalRate;
  }
  final int? pumpStatus = jsonConvert.convert<int>(json['pumpStatus']);
  if (pumpStatus != null) {
    savePumpInfoEntity.pumpStatus = pumpStatus;
  }
  final String? pumpTime = jsonConvert.convert<String>(json['pumpTime']);
  if (pumpTime != null) {
    savePumpInfoEntity.pumpTime = pumpTime;
  }
  final String? extraInfo = jsonConvert.convert<String>(json['extraInfo']);
  if (extraInfo != null) {
    savePumpInfoEntity.extraInfo = extraInfo;
  }
  return savePumpInfoEntity;
}

Map<String, dynamic> $SavePumpInfoEntityToJson(SavePumpInfoEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['manufacturer'] = entity.manufacturer;
  data['equipmentType'] = entity.equipmentType;
  data['communicationMethod'] = entity.communicationMethod;
  data['pumpSn'] = entity.pumpSn;
  data['battery'] = entity.battery;
  data['surplus'] = entity.surplus;
  data['basalRate'] = entity.basalRate;
  data['pumpStatus'] = entity.pumpStatus;
  data['pumpTime'] = entity.pumpTime;
  data['extraInfo'] = entity.extraInfo;
  return data;
}

extension SavePumpInfoEntityExtension on SavePumpInfoEntity {
  SavePumpInfoEntity copyWith({
    String? manufacturer,
    String? equipmentType,
    int? communicationMethod,
    String? pumpSn,
    int? battery,
    double? surplus,
    double? basalRate,
    int? pumpStatus,
    String? pumpTime,
    String? extraInfo,
  }) {
    return SavePumpInfoEntity()
      ..manufacturer = manufacturer ?? this.manufacturer
      ..equipmentType = equipmentType ?? this.equipmentType
      ..communicationMethod = communicationMethod ?? this.communicationMethod
      ..pumpSn = pumpSn ?? this.pumpSn
      ..battery = battery ?? this.battery
      ..surplus = surplus ?? this.surplus
      ..basalRate = basalRate ?? this.basalRate
      ..pumpStatus = pumpStatus ?? this.pumpStatus
      ..pumpTime = pumpTime ?? this.pumpTime
      ..extraInfo = extraInfo ?? this.extraInfo;
  }
}