import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/cgm_active_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/cgm_active_entity.g.dart';

@JsonSerializable()
class CGMActiveEntity {
	int? patientId;
	String? cgmSN;
	String? translatorSN;
	String? manufactor;
	String? activeTime;
	//cgm mac地址
	String? cgmMac;
	//蓝牙唯一识别码
	String? btUniqueCode;
	//nfc连接蓝牙唯一识别码(Libre2用)
	String? nfcLongKey;
	//nfc tagId (Libre2)用
	String? nfcTagId;
	//校准信息 (Libre2用)
	String? calibration;

	CGMActiveEntity();

	factory CGMActiveEntity.fromJson(Map<String, dynamic> json) => $CGMActiveEntityFromJson(json);

	Map<String, dynamic> toJson() => $CGMActiveEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}