import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/upload_uric_acid_entity.dart';

UploadUricAcidEntity $UploadUricAcidEntityFromJson(Map<String, dynamic> json) {
  final UploadUricAcidEntity uploadUricAcidEntity = UploadUricAcidEntity();
  final String? patientId = jsonConvert.convert<String>(json['patientId']);
  if (patientId != null) {
    uploadUricAcidEntity.patientId = patientId;
  }
  final String? measureTime = jsonConvert.convert<String>(json['measureTime']);
  if (measureTime != null) {
    uploadUricAcidEntity.measureTime = measureTime;
  }
  final int? measureValue = jsonConvert.convert<int>(json['measureValue']);
  if (measureValue != null) {
    uploadUricAcidEntity.measureValue = measureValue;
  }
  final String? equipmentSn = jsonConvert.convert<String>(json['equipmentSn']);
  if (equipmentSn != null) {
    uploadUricAcidEntity.equipmentSn = equipmentSn;
  }
  final String? equipmentType = jsonConvert.convert<String>(
      json['equipmentType']);
  if (equipmentType != null) {
    uploadUricAcidEntity.equipmentType = equipmentType;
  }
  final int? dataSource = jsonConvert.convert<int>(json['dataSource']);
  if (dataSource != null) {
    uploadUricAcidEntity.dataSource = dataSource;
  }
  final String? remark = jsonConvert.convert<String>(json['remark']);
  if (remark != null) {
    uploadUricAcidEntity.remark = remark;
  }
  return uploadUricAcidEntity;
}

Map<String, dynamic> $UploadUricAcidEntityToJson(UploadUricAcidEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['patientId'] = entity.patientId;
  data['measureTime'] = entity.measureTime;
  data['measureValue'] = entity.measureValue;
  data['equipmentSn'] = entity.equipmentSn;
  data['equipmentType'] = entity.equipmentType;
  data['dataSource'] = entity.dataSource;
  data['remark'] = entity.remark;
  return data;
}

extension UploadUricAcidEntityExtension on UploadUricAcidEntity {
  UploadUricAcidEntity copyWith({
    String? patientId,
    String? measureTime,
    int? measureValue,
    String? equipmentSn,
    String? equipmentType,
    int? dataSource,
    String? remark,
  }) {
    return UploadUricAcidEntity()
      ..patientId = patientId ?? this.patientId
      ..measureTime = measureTime ?? this.measureTime
      ..measureValue = measureValue ?? this.measureValue
      ..equipmentSn = equipmentSn ?? this.equipmentSn
      ..equipmentType = equipmentType ?? this.equipmentType
      ..dataSource = dataSource ?? this.dataSource
      ..remark = remark ?? this.remark;
  }
}