import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/cgm_entity.dart';

CgmEntity $CgmEntityFromJson(Map<String, dynamic> json) {
  final CgmEntity cgmEntity = CgmEntity();
  final String? cgmSN = jsonConvert.convert<String>(json['cgmSN']);
  if (cgmSN != null) {
    cgmEntity.cgmSN = cgmSN;
  }
  final String? manufactor = jsonConvert.convert<String>(json['manufactor']);
  if (manufactor != null) {
    cgmEntity.manufactor = manufactor;
  }
  final String? measureTime = jsonConvert.convert<String>(json['measureTime']);
  if (measureTime != null) {
    cgmEntity.measureTime = measureTime;
  }
  final double? value = jsonConvert.convert<double>(json['value']);
  if (value != null) {
    cgmEntity.value = value;
  }
  final double? originalValue = jsonConvert.convert<double>(
      json['originalValue']);
  if (originalValue != null) {
    cgmEntity.originalValue = originalValue;
  }
  final int? dataType = jsonConvert.convert<int>(json['dataType']);
  if (dataType != null) {
    cgmEntity.dataType = dataType;
  }
  final String? index = jsonConvert.convert<String>(json['index']);
  if (index != null) {
    cgmEntity.index = index;
  }
  return cgmEntity;
}

Map<String, dynamic> $CgmEntityToJson(CgmEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['cgmSN'] = entity.cgmSN;
  data['manufactor'] = entity.manufactor;
  data['measureTime'] = entity.measureTime;
  data['value'] = entity.value;
  data['originalValue'] = entity.originalValue;
  data['dataType'] = entity.dataType;
  data['index'] = entity.index;
  return data;
}

extension CgmEntityExtension on CgmEntity {
  CgmEntity copyWith({
    String? cgmSN,
    String? manufactor,
    String? measureTime,
    double? value,
    double? originalValue,
    int? dataType,
    String? index,
  }) {
    return CgmEntity()
      ..cgmSN = cgmSN ?? this.cgmSN
      ..manufactor = manufactor ?? this.manufactor
      ..measureTime = measureTime ?? this.measureTime
      ..value = value ?? this.value
      ..originalValue = originalValue ?? this.originalValue
      ..dataType = dataType ?? this.dataType
      ..index = index ?? this.index;
  }
}