import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/pump_data_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/pump_data_entity.g.dart';

@JsonSerializable()
class PumpDataEntity {
	//胰岛素泵基本信息
	PumpDataPumpBaseInfo? pumpBaseInfo;
	//基础量数组
	List<PumpDataPumpBasal>? pumpBasal;
	//大剂量数组
	List<PumpDataPumpBolus>? pumpBolus;

	PumpDataEntity();

	factory PumpDataEntity.fromJson(Map<String, dynamic> json) => $PumpDataEntityFromJson(json);

	Map<String, dynamic> toJson() => $PumpDataEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class PumpDataPumpBaseInfo {
	//胰岛素泵 SN 号
	String? pumpSN;
	//剩余电量，保留一位小数
	double? pumpBattery;
	//泵当前时间，格式“yyyy-MM-dd HH:MM:ss”
	String? pumpTime;
	//剩余药量，单位U,保留一位小数
	double? pumpRemainingDosage;
	//设备状态，1-正常，11-堵塞，21-低电量，22-无电量，31-低药，32-无药
	int? pumpStatus;

	PumpDataPumpBaseInfo();

	factory PumpDataPumpBaseInfo.fromJson(Map<String, dynamic> json) => $PumpDataPumpBaseInfoFromJson(json);

	Map<String, dynamic> toJson() => $PumpDataPumpBaseInfoToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class PumpDataPumpBasal {
	//开始时间，格式“yyyy-MM-dd HH:MM:ss”
	String? startTime;
	//结束时间，格式“yyyy-MM-dd HH:MM:ss”
	String? endTime;
	//基础率，保留一位小数
	double? baseRate;

	PumpDataPumpBasal();

	factory PumpDataPumpBasal.fromJson(Map<String, dynamic> json) => $PumpDataPumpBasalFromJson(json);

	Map<String, dynamic> toJson() => $PumpDataPumpBasalToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class PumpDataPumpBolus {
	//大剂量注射开始时间，格式“yyyy-MM-dd HH:MM:ss”
	String? measureTime;
	//大剂量注射结束时间（方波/双波或即时注射完成时刻）
	String? measureEndTime;
	//大剂量注射的剂量，单位U，保留一位小数
	double? dose;

	PumpDataPumpBolus();

	factory PumpDataPumpBolus.fromJson(Map<String, dynamic> json) => $PumpDataPumpBolusFromJson(json);

	Map<String, dynamic> toJson() => $PumpDataPumpBolusToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}