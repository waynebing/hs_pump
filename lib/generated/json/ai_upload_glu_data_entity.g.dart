import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/ai_upload_glu_data_entity.dart';

AiUploadGluDataEntity $AiUploadGluDataEntityFromJson(
    Map<String, dynamic> json) {
  final AiUploadGluDataEntity aiUploadGluDataEntity = AiUploadGluDataEntity();
  final String? deviceSN = jsonConvert.convert<String>(json['deviceSN']);
  if (deviceSN != null) {
    aiUploadGluDataEntity.deviceSN = deviceSN;
  }
  final String? manuFactor = jsonConvert.convert<String>(json['manuFactor']);
  if (manuFactor != null) {
    aiUploadGluDataEntity.manuFactor = manuFactor;
  }
  final String? dataType = jsonConvert.convert<String>(json['dataType']);
  if (dataType != null) {
    aiUploadGluDataEntity.dataType = dataType;
  }
  final List<AiUploadGluDataRecords>? records = (json['records'] as List<
      dynamic>?)
      ?.map(
          (e) =>
      jsonConvert.convert<AiUploadGluDataRecords>(e) as AiUploadGluDataRecords)
      .toList();
  if (records != null) {
    aiUploadGluDataEntity.records = records;
  }
  return aiUploadGluDataEntity;
}

Map<String, dynamic> $AiUploadGluDataEntityToJson(
    AiUploadGluDataEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['deviceSN'] = entity.deviceSN;
  data['manuFactor'] = entity.manuFactor;
  data['dataType'] = entity.dataType;
  data['records'] = entity.records?.map((v) => v.toJson()).toList();
  return data;
}

extension AiUploadGluDataEntityExtension on AiUploadGluDataEntity {
  AiUploadGluDataEntity copyWith({
    String? deviceSN,
    String? manuFactor,
    String? dataType,
    List<AiUploadGluDataRecords>? records,
  }) {
    return AiUploadGluDataEntity()
      ..deviceSN = deviceSN ?? this.deviceSN
      ..manuFactor = manuFactor ?? this.manuFactor
      ..dataType = dataType ?? this.dataType
      ..records = records ?? this.records;
  }
}

AiUploadGluDataRecords $AiUploadGluDataRecordsFromJson(
    Map<String, dynamic> json) {
  final AiUploadGluDataRecords aiUploadGluDataRecords = AiUploadGluDataRecords();
  final String? measureTime = jsonConvert.convert<String>(json['measureTime']);
  if (measureTime != null) {
    aiUploadGluDataRecords.measureTime = measureTime;
  }
  final double? value = jsonConvert.convert<double>(json['value']);
  if (value != null) {
    aiUploadGluDataRecords.value = value;
  }
  return aiUploadGluDataRecords;
}

Map<String, dynamic> $AiUploadGluDataRecordsToJson(
    AiUploadGluDataRecords entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['measureTime'] = entity.measureTime;
  data['value'] = entity.value;
  return data;
}

extension AiUploadGluDataRecordsExtension on AiUploadGluDataRecords {
  AiUploadGluDataRecords copyWith({
    String? measureTime,
    double? value,
  }) {
    return AiUploadGluDataRecords()
      ..measureTime = measureTime ?? this.measureTime
      ..value = value ?? this.value;
  }
}