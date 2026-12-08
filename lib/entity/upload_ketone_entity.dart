import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/upload_ketone_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/upload_ketone_entity.g.dart';

@JsonSerializable()
class UploadKetoneEntity {
	String? patientId;
	String? measureTime;
	String? measureValue;
	String? equipmentSn;
	String? equipmentType;
	int? dataSource;
	String? remark;

	UploadKetoneEntity();

	factory UploadKetoneEntity.fromJson(Map<String, dynamic> json) => $UploadKetoneEntityFromJson(json);

	Map<String, dynamic> toJson() => $UploadKetoneEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}