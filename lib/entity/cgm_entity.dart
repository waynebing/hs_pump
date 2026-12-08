import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/cgm_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/cgm_entity.g.dart';

@JsonSerializable()
class CgmEntity {
	String? cgmSN;
	String? manufactor;
	String? measureTime;
	double? value;
	double? originalValue;
	int? dataType;
	String? index;

	CgmEntity();

	factory CgmEntity.fromJson(Map<String, dynamic> json) => $CgmEntityFromJson(json);

	Map<String, dynamic> toJson() => $CgmEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}