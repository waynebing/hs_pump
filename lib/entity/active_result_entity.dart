import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/active_result_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/active_result_entity.g.dart';

@JsonSerializable()
class ActiveResultEntity {
	String? status;
	String? message;
	ActiveResultData? data;

	ActiveResultEntity();

	factory ActiveResultEntity.fromJson(Map<String, dynamic> json) => $ActiveResultEntityFromJson(json);

	Map<String, dynamic> toJson() => $ActiveResultEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class ActiveResultData {
	int? activeResult;

	ActiveResultData();

	factory ActiveResultData.fromJson(Map<String, dynamic> json) => $ActiveResultDataFromJson(json);

	Map<String, dynamic> toJson() => $ActiveResultDataToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}