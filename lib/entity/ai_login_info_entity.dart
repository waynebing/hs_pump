import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/ai_login_info_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/ai_login_info_entity.g.dart';

@JsonSerializable()
class AiLoginInfoEntity {
	String? token;

	AiLoginInfoEntity();

	factory AiLoginInfoEntity.fromJson(Map<String, dynamic> json) => $AiLoginInfoEntityFromJson(json);

	Map<String, dynamic> toJson() => $AiLoginInfoEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}