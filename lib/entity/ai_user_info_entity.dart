import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/ai_user_info_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/ai_user_info_entity.g.dart';

@JsonSerializable()
class AiUserInfoEntity {
	String? id;
	String? name;
	String? phone;
	int? age;
	String? gender;
	bool? isDeviceBound;
	String? deviceBoundTime;
	String? deviceId;
	dynamic doctor;
	String? createTime;
	String? updateTime;
	String? registrationId;

	AiUserInfoEntity();

	factory AiUserInfoEntity.fromJson(Map<String, dynamic> json) => $AiUserInfoEntityFromJson(json);

	Map<String, dynamic> toJson() => $AiUserInfoEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}