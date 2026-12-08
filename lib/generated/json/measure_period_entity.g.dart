import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/measure_period_entity.dart';

MeasurePeriodEntity $MeasurePeriodEntityFromJson(Map<String, dynamic> json) {
  final MeasurePeriodEntity measurePeriodEntity = MeasurePeriodEntity();
  final String? measurePeriod = jsonConvert.convert<String>(
      json['measurePeriod']);
  if (measurePeriod != null) {
    measurePeriodEntity.measurePeriod = measurePeriod;
  }
  final String? displayName = jsonConvert.convert<String>(json['displayName']);
  if (displayName != null) {
    measurePeriodEntity.displayName = displayName;
  }
  final String? startTime = jsonConvert.convert<String>(json['startTime']);
  if (startTime != null) {
    measurePeriodEntity.startTime = startTime;
  }
  final String? endTime = jsonConvert.convert<String>(json['endTime']);
  if (endTime != null) {
    measurePeriodEntity.endTime = endTime;
  }
  final double? maxValue = jsonConvert.convert<double>(json['maxValue']);
  if (maxValue != null) {
    measurePeriodEntity.maxValue = maxValue;
  }
  final double? minValue = jsonConvert.convert<double>(json['minValue']);
  if (minValue != null) {
    measurePeriodEntity.minValue = minValue;
  }
  final String? highColor = jsonConvert.convert<String>(json['highColor']);
  if (highColor != null) {
    measurePeriodEntity.highColor = highColor;
  }
  final String? lowColor = jsonConvert.convert<String>(json['lowColor']);
  if (lowColor != null) {
    measurePeriodEntity.lowColor = lowColor;
  }
  return measurePeriodEntity;
}

Map<String, dynamic> $MeasurePeriodEntityToJson(MeasurePeriodEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['measurePeriod'] = entity.measurePeriod;
  data['displayName'] = entity.displayName;
  data['startTime'] = entity.startTime;
  data['endTime'] = entity.endTime;
  data['maxValue'] = entity.maxValue;
  data['minValue'] = entity.minValue;
  data['highColor'] = entity.highColor;
  data['lowColor'] = entity.lowColor;
  return data;
}

extension MeasurePeriodEntityExtension on MeasurePeriodEntity {
  MeasurePeriodEntity copyWith({
    String? measurePeriod,
    String? displayName,
    String? startTime,
    String? endTime,
    double? maxValue,
    double? minValue,
    String? highColor,
    String? lowColor,
  }) {
    return MeasurePeriodEntity()
      ..measurePeriod = measurePeriod ?? this.measurePeriod
      ..displayName = displayName ?? this.displayName
      ..startTime = startTime ?? this.startTime
      ..endTime = endTime ?? this.endTime
      ..maxValue = maxValue ?? this.maxValue
      ..minValue = minValue ?? this.minValue
      ..highColor = highColor ?? this.highColor
      ..lowColor = lowColor ?? this.lowColor;
  }
}