import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/bind_pump_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/bind_pump_entity.g.dart';

@JsonSerializable()
class BindPumpEntity {
	String? pumpSn;
	String? bindTime;
	String? equipmentType;
	int? patientId;
	int? operatType;
	//泵mac地址
	String? pumpMac;
	//蓝牙唯一识别码
	String? btUniqueCode;
	//泵额外信息(JSON字符串，如配对码)
	String? extralInfo;

	BindPumpEntity();

	factory BindPumpEntity.fromJson(Map<String, dynamic> json) => $BindPumpEntityFromJson(json);

	Map<String, dynamic> toJson() => $BindPumpEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}