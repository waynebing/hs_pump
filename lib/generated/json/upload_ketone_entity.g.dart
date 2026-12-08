import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/upload_ketone_entity.dart';

UploadKetoneEntity $UploadKetoneEntityFromJson(Map<String, dynamic> json) {
  final UploadKetoneEntity uploadKetoneEntity = UploadKetoneEntity();
  final String? patientId = jsonConvert.convert<String>(json['patientId']);
  if (patientId != null) {
    uploadKetoneEntity.patientId = patientId;
  }
  final String? measureTime = jsonConvert.convert<String>(json['measureTime']);
  if (measureTime != null) {
    uploadKetoneEntity.measureTime = measureTime;
  }
  final String? measureValue = jsonConvert.convert<String>(
      json['measureValue']);
  if (measureValue != null) {
    uploadKetoneEntity.measureValue = measureValue;
  }
  final String? equipmentSn = jsonConvert.convert<String>(json['equipmentSn']);
  if (equipmentSn != null) {
    uploadKetoneEntity.equipmentSn = equipmentSn;
  }
  final String? equipmentType = jsonConvert.convert<String>(
      json['equipmentType']);
  if (equipmentType != null) {
    uploadKetoneEntity.equipmentType = equipmentType;
  }
  final int? dataSource = jsonConvert.convert<int>(json['dataSource']);
  if (dataSource != null) {
    uploadKetoneEntity.dataSource = dataSource;
  }
  final String? remark = jsonConvert.convert<String>(json['remark']);
  if (remark != null) {
    uploadKetoneEntity.remark = remark;
  }
  return uploadKetoneEntity;
}

Map<String, dynamic> $UploadKetoneEntityToJson(UploadKetoneEntity entity) {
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

extension UploadKetoneEntityExtension on UploadKetoneEntity {
  UploadKetoneEntity copyWith({
    String? patientId,
    String? measureTime,
    String? measureValue,
    String? equipmentSn,
    String? equipmentType,
    int? dataSource,
    String? remark,
  }) {
    return UploadKetoneEntity()
      ..patientId = patientId ?? this.patientId
      ..measureTime = measureTime ?? this.measureTime
      ..measureValue = measureValue ?? this.measureValue
      ..equipmentSn = equipmentSn ?? this.equipmentSn
      ..equipmentType = equipmentType ?? this.equipmentType
      ..dataSource = dataSource ?? this.dataSource
      ..remark = remark ?? this.remark;
  }
}