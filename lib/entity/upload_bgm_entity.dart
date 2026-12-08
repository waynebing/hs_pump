import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/upload_bgm_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/upload_bgm_entity.g.dart';

@JsonSerializable()
class UploadBgmEntity {
	String? patientId;
	String? measureTime;
	String? measurePeriod;
	double? measureValue;
	String? equipmentSn;
	String? equipmentType;
	int? dataSource;
	String? remark;

	UploadBgmEntity();

	factory UploadBgmEntity.fromJson(Map<String, dynamic> json) => $UploadBgmEntityFromJson(json);

	Map<String, dynamic> toJson() => $UploadBgmEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}