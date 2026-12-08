import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/ai_upload_glu_data_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/ai_upload_glu_data_entity.g.dart';

@JsonSerializable()
class AiUploadGluDataEntity {
	String? deviceSN;
	String? manuFactor;
	String? dataType;
	List<AiUploadGluDataRecords>? records;

	AiUploadGluDataEntity();

	factory AiUploadGluDataEntity.fromJson(Map<String, dynamic> json) => $AiUploadGluDataEntityFromJson(json);

	Map<String, dynamic> toJson() => $AiUploadGluDataEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AiUploadGluDataRecords {
	String? measureTime;
	double? value;

	AiUploadGluDataRecords();

	factory AiUploadGluDataRecords.fromJson(Map<String, dynamic> json) => $AiUploadGluDataRecordsFromJson(json);

	Map<String, dynamic> toJson() => $AiUploadGluDataRecordsToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}