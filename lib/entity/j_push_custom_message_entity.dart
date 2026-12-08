import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/j_push_custom_message_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/j_push_custom_message_entity.g.dart';

@JsonSerializable()
class JPushCustomMessageEntity {
	@JSONField(name: "message_id")
	String? messageId;
	@JSONField(name: "registration_id")
	String? registrationId;
	String? type;
	@JSONField(name: "sub_type")
	String? subType;
	String? level;
	String? title;
	String? content;
	JPushCustomMessageData? data;
	@JSONField(name: "created_at")
	String? createdAt;
	JPushCustomMessageAction? action;

	JPushCustomMessageEntity();

	factory JPushCustomMessageEntity.fromJson(Map<String, dynamic> json) => $JPushCustomMessageEntityFromJson(json);

	Map<String, dynamic> toJson() => $JPushCustomMessageEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class JPushCustomMessageData {
	@JSONField(name: "glucose_value")
	double? glucoseValue;
	String? unit;
	String? trend;

	JPushCustomMessageData();

	factory JPushCustomMessageData.fromJson(Map<String, dynamic> json) => $JPushCustomMessageDataFromJson(json);

	Map<String, dynamic> toJson() => $JPushCustomMessageDataToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class JPushCustomMessageAction {
	@JSONField(name: "glucose_value")
	String? type;
	String? target;
	String? params;

	JPushCustomMessageAction();

	factory JPushCustomMessageAction.fromJson(Map<String, dynamic> json) => $JPushCustomMessageActionFromJson(json);

	Map<String, dynamic> toJson() => $JPushCustomMessageActionToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}