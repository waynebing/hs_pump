import 'package:ecare_health_flutter/entity/patient_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/login_info_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/login_info_entity.g.dart';

@JsonSerializable()
class LoginInfoEntity {
	String? token;
	String? patientId;
	PatientEntity? patient;
	String? aiToken;
	String? aiUserId;

	LoginInfoEntity();

	factory LoginInfoEntity.fromJson(Map<String, dynamic> json) => $LoginInfoEntityFromJson(json);

	Map<String, dynamic> toJson() => $LoginInfoEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}