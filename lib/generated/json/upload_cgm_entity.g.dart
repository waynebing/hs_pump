import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/upload_cgm_entity.dart';

UploadCgmEntity $UploadCgmEntityFromJson(Map<String, dynamic> json) {
  final UploadCgmEntity uploadCgmEntity = UploadCgmEntity();
  final int? patientId = jsonConvert.convert<int>(json['patientId']);
  if (patientId != null) {
    uploadCgmEntity.patientId = patientId;
  }
  final String? readerSN = jsonConvert.convert<String>(json['readerSN']);
  if (readerSN != null) {
    uploadCgmEntity.readerSN = readerSN;
  }
  final String? cgmSN = jsonConvert.convert<String>(json['cgmSN']);
  if (cgmSN != null) {
    uploadCgmEntity.cgmSN = cgmSN;
  }
  final String? manufactor = jsonConvert.convert<String>(json['manufactor']);
  if (manufactor != null) {
    uploadCgmEntity.manufactor = manufactor;
  }
  final String? measureTime = jsonConvert.convert<String>(json['measureTime']);
  if (measureTime != null) {
    uploadCgmEntity.measureTime = measureTime;
  }
  final double? value = jsonConvert.convert<double>(json['value']);
  if (value != null) {
    uploadCgmEntity.value = value;
  }
  final double? originalValue = jsonConvert.convert<double>(
      json['originalValue']);
  if (originalValue != null) {
    uploadCgmEntity.originalValue = originalValue;
  }
  final int? dataType = jsonConvert.convert<int>(json['dataType']);
  if (dataType != null) {
    uploadCgmEntity.dataType = dataType;
  }
  final int? index = jsonConvert.convert<int>(json['index']);
  if (index != null) {
    uploadCgmEntity.index = index;
  }
  return uploadCgmEntity;
}

Map<String, dynamic> $UploadCgmEntityToJson(UploadCgmEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['patientId'] = entity.patientId;
  data['readerSN'] = entity.readerSN;
  data['cgmSN'] = entity.cgmSN;
  data['manufactor'] = entity.manufactor;
  data['measureTime'] = entity.measureTime;
  data['value'] = entity.value;
  data['originalValue'] = entity.originalValue;
  data['dataType'] = entity.dataType;
  data['index'] = entity.index;
  return data;
}

extension UploadCgmEntityExtension on UploadCgmEntity {
  UploadCgmEntity copyWith({
    int? patientId,
    String? readerSN,
    String? cgmSN,
    String? manufactor,
    String? measureTime,
    double? value,
    double? originalValue,
    int? dataType,
    int? index,
  }) {
    return UploadCgmEntity()
      ..patientId = patientId ?? this.patientId
      ..readerSN = readerSN ?? this.readerSN
      ..cgmSN = cgmSN ?? this.cgmSN
      ..manufactor = manufactor ?? this.manufactor
      ..measureTime = measureTime ?? this.measureTime
      ..value = value ?? this.value
      ..originalValue = originalValue ?? this.originalValue
      ..dataType = dataType ?? this.dataType
      ..index = index ?? this.index;
  }
}