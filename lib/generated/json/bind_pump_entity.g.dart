import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/bind_pump_entity.dart';

BindPumpEntity $BindPumpEntityFromJson(Map<String, dynamic> json) {
  final BindPumpEntity bindPumpEntity = BindPumpEntity();
  final String? pumpSn = jsonConvert.convert<String>(json['pumpSn']);
  if (pumpSn != null) {
    bindPumpEntity.pumpSn = pumpSn;
  }
  final String? bindTime = jsonConvert.convert<String>(json['bindTime']);
  if (bindTime != null) {
    bindPumpEntity.bindTime = bindTime;
  }
  final String? equipmentType = jsonConvert.convert<String>(
      json['equipmentType']);
  if (equipmentType != null) {
    bindPumpEntity.equipmentType = equipmentType;
  }
  final int? patientId = jsonConvert.convert<int>(json['patientId']);
  if (patientId != null) {
    bindPumpEntity.patientId = patientId;
  }
  final int? operatType = jsonConvert.convert<int>(json['operatType']);
  if (operatType != null) {
    bindPumpEntity.operatType = operatType;
  }
  final String? pumpMac = jsonConvert.convert<String>(json['pumpMac']);
  if (pumpMac != null) {
    bindPumpEntity.pumpMac = pumpMac;
  }
  final String? btUniqueCode = jsonConvert.convert<String>(
      json['btUniqueCode']);
  if (btUniqueCode != null) {
    bindPumpEntity.btUniqueCode = btUniqueCode;
  }
  final String? extralInfo = jsonConvert.convert<String>(json['extralInfo']);
  if (extralInfo != null) {
    bindPumpEntity.extralInfo = extralInfo;
  }
  return bindPumpEntity;
}

Map<String, dynamic> $BindPumpEntityToJson(BindPumpEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['pumpSn'] = entity.pumpSn;
  data['bindTime'] = entity.bindTime;
  data['equipmentType'] = entity.equipmentType;
  data['patientId'] = entity.patientId;
  data['operatType'] = entity.operatType;
  data['pumpMac'] = entity.pumpMac;
  data['btUniqueCode'] = entity.btUniqueCode;
  data['extralInfo'] = entity.extralInfo;
  return data;
}

extension BindPumpEntityExtension on BindPumpEntity {
  BindPumpEntity copyWith({
    String? pumpSn,
    String? bindTime,
    String? equipmentType,
    int? patientId,
    int? operatType,
    String? pumpMac,
    String? btUniqueCode,
    String? extralInfo,
  }) {
    return BindPumpEntity()
      ..pumpSn = pumpSn ?? this.pumpSn
      ..bindTime = bindTime ?? this.bindTime
      ..equipmentType = equipmentType ?? this.equipmentType
      ..patientId = patientId ?? this.patientId
      ..operatType = operatType ?? this.operatType
      ..pumpMac = pumpMac ?? this.pumpMac
      ..btUniqueCode = btUniqueCode ?? this.btUniqueCode
      ..extralInfo = extralInfo ?? this.extralInfo;
  }
}