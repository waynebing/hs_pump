import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/upload_cgm_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/upload_cgm_entity.g.dart';

@JsonSerializable()
class UploadCgmEntity {
	int? patientId;
	String? readerSN;
	String? cgmSN;
	String? manufactor;
	String? measureTime;
	double? value;
	double? originalValue;
	int? dataType;
	int? index;

	UploadCgmEntity();

	factory UploadCgmEntity.fromJson(Map<String, dynamic> json) => $UploadCgmEntityFromJson(json);

	Map<String, dynamic> toJson() => $UploadCgmEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}