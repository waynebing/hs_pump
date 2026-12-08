import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/upload_bgm_entity.dart';

UploadBgmEntity $UploadBgmEntityFromJson(Map<String, dynamic> json) {
  final UploadBgmEntity uploadBgmEntity = UploadBgmEntity();
  final String? patientId = jsonConvert.convert<String>(json['patientId']);
  if (patientId != null) {
    uploadBgmEntity.patientId = patientId;
  }
  final String? measureTime = jsonConvert.convert<String>(json['measureTime']);
  if (measureTime != null) {
    uploadBgmEntity.measureTime = measureTime;
  }
  final String? measurePeriod = jsonConvert.convert<String>(
      json['measurePeriod']);
  if (measurePeriod != null) {
    uploadBgmEntity.measurePeriod = measurePeriod;
  }
  final double? measureValue = jsonConvert.convert<double>(
      json['measureValue']);
  if (measureValue != null) {
    uploadBgmEntity.measureValue = measureValue;
  }
  final String? equipmentSn = jsonConvert.convert<String>(json['equipmentSn']);
  if (equipmentSn != null) {
    uploadBgmEntity.equipmentSn = equipmentSn;
  }
  final String? equipmentType = jsonConvert.convert<String>(
      json['equipmentType']);
  if (equipmentType != null) {
    uploadBgmEntity.equipmentType = equipmentType;
  }
  final int? dataSource = jsonConvert.convert<int>(json['dataSource']);
  if (dataSource != null) {
    uploadBgmEntity.dataSource = dataSource;
  }
  final String? remark = jsonConvert.convert<String>(json['remark']);
  if (remark != null) {
    uploadBgmEntity.remark = remark;
  }
  return uploadBgmEntity;
}

Map<String, dynamic> $UploadBgmEntityToJson(UploadBgmEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['patientId'] = entity.patientId;
  data['measureTime'] = entity.measureTime;
  data['measurePeriod'] = entity.measurePeriod;
  data['measureValue'] = entity.measureValue;
  data['equipmentSn'] = entity.equipmentSn;
  data['equipmentType'] = entity.equipmentType;
  data['dataSource'] = entity.dataSource;
  data['remark'] = entity.remark;
  return data;
}

extension UploadBgmEntityExtension on UploadBgmEntity {
  UploadBgmEntity copyWith({
    String? patientId,
    String? measureTime,
    String? measurePeriod,
    double? measureValue,
    String? equipmentSn,
    String? equipmentType,
    int? dataSource,
    String? remark,
  }) {
    return UploadBgmEntity()
      ..patientId = patientId ?? this.patientId
      ..measureTime = measureTime ?? this.measureTime
      ..measurePeriod = measurePeriod ?? this.measurePeriod
      ..measureValue = measureValue ?? this.measureValue
      ..equipmentSn = equipmentSn ?? this.equipmentSn
      ..equipmentType = equipmentType ?? this.equipmentType
      ..dataSource = dataSource ?? this.dataSource
      ..remark = remark ?? this.remark;
  }
}