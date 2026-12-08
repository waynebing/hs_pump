import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/measure_period_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/measure_period_entity.g.dart';

@JsonSerializable()
class MeasurePeriodEntity {
	//时段
	String? measurePeriod;
	//显示时段名
	String? displayName;
	//开始时间，格式HH:mm
	String? startTime;
	//结束时间，格式HH:mm
	String? endTime;
	//范围值最大值
	double? maxValue;
	//范围值最小值
	double? minValue;
	//偏高值颜色
	String? highColor;
	//偏低值颜色
	String? lowColor;

	MeasurePeriodEntity();

	factory MeasurePeriodEntity.fromJson(Map<String, dynamic> json) => $MeasurePeriodEntityFromJson(json);

	Map<String, dynamic> toJson() => $MeasurePeriodEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}