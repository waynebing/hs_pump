import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/bind_analyzer_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/bind_analyzer_entity.g.dart';

@JsonSerializable()
class BindAnalyzerEntity {
	//生化分析仪SN号
	String? analyzerSn;
	//操作 1:绑定 0:解绑
	int? operatType;
	//绑定时间
	String? bindTime;
	//患者id
	int? patientId;
	//设备类型 HS-BF02B（蓝牙） 、HS-BF02W（4G）
	String? equipmentType;
	//生化分析仪mac地址
	String? analyzerMac;
	//蓝牙唯一识别码
	String? btUniqueCode;

	BindAnalyzerEntity();

	factory BindAnalyzerEntity.fromJson(Map<String, dynamic> json) => $BindAnalyzerEntityFromJson(json);

	Map<String, dynamic> toJson() => $BindAnalyzerEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}