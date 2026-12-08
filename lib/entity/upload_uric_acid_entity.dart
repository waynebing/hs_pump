import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/upload_uric_acid_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/upload_uric_acid_entity.g.dart';

@JsonSerializable()
class UploadUricAcidEntity {
	String? patientId;
	String? measureTime;
	int? measureValue;
	String? equipmentSn;
	String? equipmentType;
	int? dataSource;
	String? remark;

	UploadUricAcidEntity();

	factory UploadUricAcidEntity.fromJson(Map<String, dynamic> json) => $UploadUricAcidEntityFromJson(json);

	Map<String, dynamic> toJson() => $UploadUricAcidEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}