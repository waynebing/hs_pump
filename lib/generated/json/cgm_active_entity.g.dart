import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/cgm_active_entity.dart';

CGMActiveEntity $CGMActiveEntityFromJson(Map<String, dynamic> json) {
  final CGMActiveEntity cGMActiveEntity = CGMActiveEntity();
  final int? patientId = jsonConvert.convert<int>(json['patientId']);
  if (patientId != null) {
    cGMActiveEntity.patientId = patientId;
  }
  final String? cgmSN = jsonConvert.convert<String>(json['cgmSN']);
  if (cgmSN != null) {
    cGMActiveEntity.cgmSN = cgmSN;
  }
  final String? translatorSN = jsonConvert.convert<String>(
      json['translatorSN']);
  if (translatorSN != null) {
    cGMActiveEntity.translatorSN = translatorSN;
  }
  final String? manufactor = jsonConvert.convert<String>(json['manufactor']);
  if (manufactor != null) {
    cGMActiveEntity.manufactor = manufactor;
  }
  final String? activeTime = jsonConvert.convert<String>(json['activeTime']);
  if (activeTime != null) {
    cGMActiveEntity.activeTime = activeTime;
  }
  final String? cgmMac = jsonConvert.convert<String>(json['cgmMac']);
  if (cgmMac != null) {
    cGMActiveEntity.cgmMac = cgmMac;
  }
  final String? btUniqueCode = jsonConvert.convert<String>(
      json['btUniqueCode']);
  if (btUniqueCode != null) {
    cGMActiveEntity.btUniqueCode = btUniqueCode;
  }
  final String? nfcLongKey = jsonConvert.convert<String>(json['nfcLongKey']);
  if (nfcLongKey != null) {
    cGMActiveEntity.nfcLongKey = nfcLongKey;
  }
  final String? nfcTagId = jsonConvert.convert<String>(json['nfcTagId']);
  if (nfcTagId != null) {
    cGMActiveEntity.nfcTagId = nfcTagId;
  }
  final String? calibration = jsonConvert.convert<String>(json['calibration']);
  if (calibration != null) {
    cGMActiveEntity.calibration = calibration;
  }
  return cGMActiveEntity;
}

Map<String, dynamic> $CGMActiveEntityToJson(CGMActiveEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['patientId'] = entity.patientId;
  data['cgmSN'] = entity.cgmSN;
  data['translatorSN'] = entity.translatorSN;
  data['manufactor'] = entity.manufactor;
  data['activeTime'] = entity.activeTime;
  data['cgmMac'] = entity.cgmMac;
  data['btUniqueCode'] = entity.btUniqueCode;
  data['nfcLongKey'] = entity.nfcLongKey;
  data['nfcTagId'] = entity.nfcTagId;
  data['calibration'] = entity.calibration;
  return data;
}

extension CGMActiveEntityExtension on CGMActiveEntity {
  CGMActiveEntity copyWith({
    int? patientId,
    String? cgmSN,
    String? translatorSN,
    String? manufactor,
    String? activeTime,
    String? cgmMac,
    String? btUniqueCode,
    String? nfcLongKey,
    String? nfcTagId,
    String? calibration,
  }) {
    return CGMActiveEntity()
      ..patientId = patientId ?? this.patientId
      ..cgmSN = cgmSN ?? this.cgmSN
      ..translatorSN = translatorSN ?? this.translatorSN
      ..manufactor = manufactor ?? this.manufactor
      ..activeTime = activeTime ?? this.activeTime
      ..cgmMac = cgmMac ?? this.cgmMac
      ..btUniqueCode = btUniqueCode ?? this.btUniqueCode
      ..nfcLongKey = nfcLongKey ?? this.nfcLongKey
      ..nfcTagId = nfcTagId ?? this.nfcTagId
      ..calibration = calibration ?? this.calibration;
  }
}