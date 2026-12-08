import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/bind_analyzer_entity.dart';

BindAnalyzerEntity $BindAnalyzerEntityFromJson(Map<String, dynamic> json) {
  final BindAnalyzerEntity bindAnalyzerEntity = BindAnalyzerEntity();
  final String? analyzerSn = jsonConvert.convert<String>(json['analyzerSn']);
  if (analyzerSn != null) {
    bindAnalyzerEntity.analyzerSn = analyzerSn;
  }
  final int? operatType = jsonConvert.convert<int>(json['operatType']);
  if (operatType != null) {
    bindAnalyzerEntity.operatType = operatType;
  }
  final String? bindTime = jsonConvert.convert<String>(json['bindTime']);
  if (bindTime != null) {
    bindAnalyzerEntity.bindTime = bindTime;
  }
  final int? patientId = jsonConvert.convert<int>(json['patientId']);
  if (patientId != null) {
    bindAnalyzerEntity.patientId = patientId;
  }
  final String? equipmentType = jsonConvert.convert<String>(
      json['equipmentType']);
  if (equipmentType != null) {
    bindAnalyzerEntity.equipmentType = equipmentType;
  }
  final String? analyzerMac = jsonConvert.convert<String>(json['analyzerMac']);
  if (analyzerMac != null) {
    bindAnalyzerEntity.analyzerMac = analyzerMac;
  }
  final String? btUniqueCode = jsonConvert.convert<String>(
      json['btUniqueCode']);
  if (btUniqueCode != null) {
    bindAnalyzerEntity.btUniqueCode = btUniqueCode;
  }
  return bindAnalyzerEntity;
}

Map<String, dynamic> $BindAnalyzerEntityToJson(BindAnalyzerEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['analyzerSn'] = entity.analyzerSn;
  data['operatType'] = entity.operatType;
  data['bindTime'] = entity.bindTime;
  data['patientId'] = entity.patientId;
  data['equipmentType'] = entity.equipmentType;
  data['analyzerMac'] = entity.analyzerMac;
  data['btUniqueCode'] = entity.btUniqueCode;
  return data;
}

extension BindAnalyzerEntityExtension on BindAnalyzerEntity {
  BindAnalyzerEntity copyWith({
    String? analyzerSn,
    int? operatType,
    String? bindTime,
    int? patientId,
    String? equipmentType,
    String? analyzerMac,
    String? btUniqueCode,
  }) {
    return BindAnalyzerEntity()
      ..analyzerSn = analyzerSn ?? this.analyzerSn
      ..operatType = operatType ?? this.operatType
      ..bindTime = bindTime ?? this.bindTime
      ..patientId = patientId ?? this.patientId
      ..equipmentType = equipmentType ?? this.equipmentType
      ..analyzerMac = analyzerMac ?? this.analyzerMac
      ..btUniqueCode = btUniqueCode ?? this.btUniqueCode;
  }
}