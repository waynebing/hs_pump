import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/upload_lipid_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/upload_lipid_entity.g.dart';

@JsonSerializable()
class UploadLipidEntity {
	String? patientId;
	String? measureTime;
	double? tc;
	double? tg;
	double? hdlC;
	double? ldlC;
	double? tcHdlC;
	String? equipmentSn;
	String? equipmentType;
	int? dataSource;
	String? remark;

	UploadLipidEntity();

	factory UploadLipidEntity.fromJson(Map<String, dynamic> json) => $UploadLipidEntityFromJson(json);

	Map<String, dynamic> toJson() => $UploadLipidEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}