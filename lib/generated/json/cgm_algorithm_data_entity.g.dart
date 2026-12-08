import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/cgm_algorithm_data_entity.dart';

CgmAlgorithmDataEntity $CgmAlgorithmDataEntityFromJson(
    Map<String, dynamic> json) {
  final CgmAlgorithmDataEntity cgmAlgorithmDataEntity = CgmAlgorithmDataEntity();
  final String? cgmSn = jsonConvert.convert<String>(json['cgmSn']);
  if (cgmSn != null) {
    cgmAlgorithmDataEntity.cgmSn = cgmSn;
  }
  final String? connCode = jsonConvert.convert<String>(json['connCode']);
  if (connCode != null) {
    cgmAlgorithmDataEntity.connCode = connCode;
  }
  final String? k1 = jsonConvert.convert<String>(json['k1']);
  if (k1 != null) {
    cgmAlgorithmDataEntity.k1 = k1;
  }
  final String? b1 = jsonConvert.convert<String>(json['b1']);
  if (b1 != null) {
    cgmAlgorithmDataEntity.b1 = b1;
  }
  final String? t1 = jsonConvert.convert<String>(json['t1']);
  if (t1 != null) {
    cgmAlgorithmDataEntity.t1 = t1;
  }
  final String? kv = jsonConvert.convert<String>(json['kv']);
  if (kv != null) {
    cgmAlgorithmDataEntity.kv = kv;
  }
  final String? b0 = jsonConvert.convert<String>(json['b0']);
  if (b0 != null) {
    cgmAlgorithmDataEntity.b0 = b0;
  }
  final String? tc = jsonConvert.convert<String>(json['tc']);
  if (tc != null) {
    cgmAlgorithmDataEntity.tc = tc;
  }
  final String? e1 = jsonConvert.convert<String>(json['e1']);
  if (e1 != null) {
    cgmAlgorithmDataEntity.e1 = e1;
  }
  final String? k2 = jsonConvert.convert<String>(json['k2']);
  if (k2 != null) {
    cgmAlgorithmDataEntity.k2 = k2;
  }
  final String? addition = jsonConvert.convert<String>(json['addition']);
  if (addition != null) {
    cgmAlgorithmDataEntity.addition = addition;
  }
  return cgmAlgorithmDataEntity;
}

Map<String, dynamic> $CgmAlgorithmDataEntityToJson(
    CgmAlgorithmDataEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['cgmSn'] = entity.cgmSn;
  data['connCode'] = entity.connCode;
  data['k1'] = entity.k1;
  data['b1'] = entity.b1;
  data['t1'] = entity.t1;
  data['kv'] = entity.kv;
  data['b0'] = entity.b0;
  data['tc'] = entity.tc;
  data['e1'] = entity.e1;
  data['k2'] = entity.k2;
  data['addition'] = entity.addition;
  return data;
}

extension CgmAlgorithmDataEntityExtension on CgmAlgorithmDataEntity {
  CgmAlgorithmDataEntity copyWith({
    String? cgmSn,
    String? connCode,
    String? k1,
    String? b1,
    String? t1,
    String? kv,
    String? b0,
    String? tc,
    String? e1,
    String? k2,
    String? addition,
  }) {
    return CgmAlgorithmDataEntity()
      ..cgmSn = cgmSn ?? this.cgmSn
      ..connCode = connCode ?? this.connCode
      ..k1 = k1 ?? this.k1
      ..b1 = b1 ?? this.b1
      ..t1 = t1 ?? this.t1
      ..kv = kv ?? this.kv
      ..b0 = b0 ?? this.b0
      ..tc = tc ?? this.tc
      ..e1 = e1 ?? this.e1
      ..k2 = k2 ?? this.k2
      ..addition = addition ?? this.addition;
  }
}