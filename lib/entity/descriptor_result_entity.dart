import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/descriptor_result_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/descriptor_result_entity.g.dart';

@JsonSerializable()
class DescriptorResultEntity {
	String? characteristicUUID;
	int? state;

	DescriptorResultEntity();

	factory DescriptorResultEntity.fromJson(Map<String, dynamic> json) => $DescriptorResultEntityFromJson(json);

	Map<String, dynamic> toJson() => $DescriptorResultEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}