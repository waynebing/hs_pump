import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/login_info_entity.dart';
import 'package:ecare_health_flutter/entity/patient_entity.dart';


LoginInfoEntity $LoginInfoEntityFromJson(Map<String, dynamic> json) {
  final LoginInfoEntity loginInfoEntity = LoginInfoEntity();
  final String? token = jsonConvert.convert<String>(json['token']);
  if (token != null) {
    loginInfoEntity.token = token;
  }
  final String? patientId = jsonConvert.convert<String>(json['patientId']);
  if (patientId != null) {
    loginInfoEntity.patientId = patientId;
  }
  final PatientEntity? patient = jsonConvert.convert<PatientEntity>(
      json['patient']);
  if (patient != null) {
    loginInfoEntity.patient = patient;
  }
  final String? aiToken = jsonConvert.convert<String>(json['aiToken']);
  if (aiToken != null) {
    loginInfoEntity.aiToken = aiToken;
  }
  final String? aiUserId = jsonConvert.convert<String>(json['aiUserId']);
  if (aiUserId != null) {
    loginInfoEntity.aiUserId = aiUserId;
  }
  return loginInfoEntity;
}

Map<String, dynamic> $LoginInfoEntityToJson(LoginInfoEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['token'] = entity.token;
  data['patientId'] = entity.patientId;
  data['patient'] = entity.patient?.toJson();
  data['aiToken'] = entity.aiToken;
  data['aiUserId'] = entity.aiUserId;
  return data;
}

extension LoginInfoEntityExtension on LoginInfoEntity {
  LoginInfoEntity copyWith({
    String? token,
    String? patientId,
    PatientEntity? patient,
    String? aiToken,
    String? aiUserId,
  }) {
    return LoginInfoEntity()
      ..token = token ?? this.token
      ..patientId = patientId ?? this.patientId
      ..patient = patient ?? this.patient
      ..aiToken = aiToken ?? this.aiToken
      ..aiUserId = aiUserId ?? this.aiUserId;
  }
}