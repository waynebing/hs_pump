import 'package:ecare_health_flutter/entity/device_entity.dart';
import 'package:ecare_health_flutter/entity/measure_period_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/config_info_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/config_info_entity.g.dart';

///APP启动时获取基础信息
@JsonSerializable()
class ConfigInfoEntity {
	@JSONField(name: "cgmReportIntervalHours")
	int? cGMReportIntervalHours;
	List<DeviceEntity>? deviceList;
	List<MeasurePeriodEntity>? glucoseMeasurePeriod;

	ConfigInfoEntity();

	factory ConfigInfoEntity.fromJson(Map<String, dynamic> json) => $ConfigInfoEntityFromJson(json);

	Map<String, dynamic> toJson() => $ConfigInfoEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}