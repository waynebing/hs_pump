import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/upload_lipid_entity.dart';

UploadLipidEntity $UploadLipidEntityFromJson(Map<String, dynamic> json) {
  final UploadLipidEntity uploadLipidEntity = UploadLipidEntity();
  final String? patientId = jsonConvert.convert<String>(json['patientId']);
  if (patientId != null) {
    uploadLipidEntity.patientId = patientId;
  }
  final String? measureTime = jsonConvert.convert<String>(json['measureTime']);
  if (measureTime != null) {
    uploadLipidEntity.measureTime = measureTime;
  }
  final double? tc = jsonConvert.convert<double>(json['tc']);
  if (tc != null) {
    uploadLipidEntity.tc = tc;
  }
  final double? tg = jsonConvert.convert<double>(json['tg']);
  if (tg != null) {
    uploadLipidEntity.tg = tg;
  }
  final double? hdlC = jsonConvert.convert<double>(json['hdlC']);
  if (hdlC != null) {
    uploadLipidEntity.hdlC = hdlC;
  }
  final double? ldlC = jsonConvert.convert<double>(json['ldlC']);
  if (ldlC != null) {
    uploadLipidEntity.ldlC = ldlC;
  }
  final double? tcHdlC = jsonConvert.convert<double>(json['tcHdlC']);
  if (tcHdlC != null) {
    uploadLipidEntity.tcHdlC = tcHdlC;
  }
  final String? equipmentSn = jsonConvert.convert<String>(json['equipmentSn']);
  if (equipmentSn != null) {
    uploadLipidEntity.equipmentSn = equipmentSn;
  }
  final String? equipmentType = jsonConvert.convert<String>(
      json['equipmentType']);
  if (equipmentType != null) {
    uploadLipidEntity.equipmentType = equipmentType;
  }
  final int? dataSource = jsonConvert.convert<int>(json['dataSource']);
  if (dataSource != null) {
    uploadLipidEntity.dataSource = dataSource;
  }
  final String? remark = jsonConvert.convert<String>(json['remark']);
  if (remark != null) {
    uploadLipidEntity.remark = remark;
  }
  return uploadLipidEntity;
}

Map<String, dynamic> $UploadLipidEntityToJson(UploadLipidEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['patientId'] = entity.patientId;
  data['measureTime'] = entity.measureTime;
  data['tc'] = entity.tc;
  data['tg'] = entity.tg;
  data['hdlC'] = entity.hdlC;
  data['ldlC'] = entity.ldlC;
  data['tcHdlC'] = entity.tcHdlC;
  data['equipmentSn'] = entity.equipmentSn;
  data['equipmentType'] = entity.equipmentType;
  data['dataSource'] = entity.dataSource;
  data['remark'] = entity.remark;
  return data;
}

extension UploadLipidEntityExtension on UploadLipidEntity {
  UploadLipidEntity copyWith({
    String? patientId,
    String? measureTime,
    double? tc,
    double? tg,
    double? hdlC,
    double? ldlC,
    double? tcHdlC,
    String? equipmentSn,
    String? equipmentType,
    int? dataSource,
    String? remark,
  }) {
    return UploadLipidEntity()
      ..patientId = patientId ?? this.patientId
      ..measureTime = measureTime ?? this.measureTime
      ..tc = tc ?? this.tc
      ..tg = tg ?? this.tg
      ..hdlC = hdlC ?? this.hdlC
      ..ldlC = ldlC ?? this.ldlC
      ..tcHdlC = tcHdlC ?? this.tcHdlC
      ..equipmentSn = equipmentSn ?? this.equipmentSn
      ..equipmentType = equipmentType ?? this.equipmentType
      ..dataSource = dataSource ?? this.dataSource
      ..remark = remark ?? this.remark;
  }
}