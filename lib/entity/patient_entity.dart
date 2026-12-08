import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/patient_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/patient_entity.g.dart';

@JsonSerializable()
class PatientEntity {
	String? patientName;
	String? mobile;
	//性别 0:男 1:女 2:未知
	String? sex;
	//生日
	String? birth;
	//糖尿病类型,1:正常,2:糖尿病前期,3:1型糖尿病,4:2型糖尿病,5:妊娠糖尿病
	int? diabetesType;
	//头像地址
	String? ecareAvatar;
	PatientPumpStudyInfo? pumpStudyInfo;
	AnalyzerStudyInfo? analyzerStudyInfo;
	CgmStudyInfo? cgmStudyInfo;
	InnerHospitalInfo? innerHospitalInfo;

	PatientEntity();

	factory PatientEntity.fromJson(Map<String, dynamic> json) => $PatientEntityFromJson(json);

	Map<String, dynamic> toJson() => $PatientEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class PatientPumpStudyInfo {
	String? pumpSn;
	String? studyStartTime;
	//胰岛素泵mac地址(Android用)
	String? pumpMac;
	//胰岛素泵唯一识别码(iOS用)
	String? btUniqueCode;
	//设备类型
	String? equipmentType;
	//泵额外信息(JSON字符串，如配对码)
	String? extralInfo;

	PatientPumpStudyInfo();

	factory PatientPumpStudyInfo.fromJson(Map<String, dynamic> json) => $PatientPumpStudyInfoFromJson(json);

	Map<String, dynamic> toJson() => $PatientPumpStudyInfoToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AnalyzerStudyInfo {
	String? analyzerSn;
	String? studyStartTime;
	//生化分析仪mac地址(Android用)
	String? analyzerMac;
	//生化分析仪唯一识别码(iOS用)
	String? btUniqueCode;
	//设备类型
	String? equipmentType;

	AnalyzerStudyInfo();

	factory AnalyzerStudyInfo.fromJson(Map<String, dynamic> json) => $AnalyzerStudyInfoFromJson(json);

	Map<String, dynamic> toJson() => $AnalyzerStudyInfoToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class CgmStudyInfo {
	String? cgmSn;
	//CGM mac地址(Android用)
	String? cgmMac;
	//NFC启动蓝牙唯一识别码
	String? nfcLongKey;
	String? nfcTagId;
	//校准信息
	String? calibration;
	//唯一识别码(iOS用)
	String? btUniqueCode;
	String? studyStartTime; //疗程开始时间
	String? studyEndTime; //疗程结束时间
	String? equipmentType; //设备类型

	CgmStudyInfo();

	factory CgmStudyInfo.fromJson(Map<String, dynamic> json) => $CgmStudyInfoFromJson(json);

	Map<String, dynamic> toJson() => $CgmStudyInfoToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class InnerHospitalInfo {
	//院内床号
	String? innerBedNum;
	//患者识别码
	String? innerIdentificationCode;
	//院内科室id
	int? innerDeptId;
	//院内科室名称
	String? innerDeptName;
	//院内医院id
	int? innerHospitalId;
	//院内医院名称
	String? innerHospitalName;
	//院内医生id
	int? innerDoctorId;
	//院内医生名字
	String? innerDoctorName;
	//部门类型 1:住院 2:门诊
	int? innerDeptType;

	InnerHospitalInfo();

	factory InnerHospitalInfo.fromJson(Map<String, dynamic> json) => $InnerHospitalInfoFromJson(json);

	Map<String, dynamic> toJson() => $InnerHospitalInfoToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}