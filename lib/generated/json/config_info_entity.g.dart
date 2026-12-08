import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/config_info_entity.dart';
import 'package:ecare_health_flutter/entity/device_entity.dart';

import 'package:ecare_health_flutter/entity/measure_period_entity.dart';


ConfigInfoEntity $ConfigInfoEntityFromJson(Map<String, dynamic> json) {
  final ConfigInfoEntity configInfoEntity = ConfigInfoEntity();
  final int? cGMReportIntervalHours = jsonConvert.convert<int>(
      json['cgmReportIntervalHours']);
  if (cGMReportIntervalHours != null) {
    configInfoEntity.cGMReportIntervalHours = cGMReportIntervalHours;
  }
  final List<DeviceEntity>? deviceList = (json['deviceList'] as List<dynamic>?)
      ?.map(
          (e) => jsonConvert.convert<DeviceEntity>(e) as DeviceEntity)
      .toList();
  if (deviceList != null) {
    configInfoEntity.deviceList = deviceList;
  }
  final List<
      MeasurePeriodEntity>? glucoseMeasurePeriod = (json['glucoseMeasurePeriod'] as List<
      dynamic>?)
      ?.map(
          (e) =>
      jsonConvert.convert<MeasurePeriodEntity>(e) as MeasurePeriodEntity)
      .toList();
  if (glucoseMeasurePeriod != null) {
    configInfoEntity.glucoseMeasurePeriod = glucoseMeasurePeriod;
  }
  return configInfoEntity;
}

Map<String, dynamic> $ConfigInfoEntityToJson(ConfigInfoEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['cgmReportIntervalHours'] = entity.cGMReportIntervalHours;
  data['deviceList'] = entity.deviceList?.map((v) => v.toJson()).toList();
  data['glucoseMeasurePeriod'] =
      entity.glucoseMeasurePeriod?.map((v) => v.toJson()).toList();
  return data;
}

extension ConfigInfoEntityExtension on ConfigInfoEntity {
  ConfigInfoEntity copyWith({
    int? cGMReportIntervalHours,
    List<DeviceEntity>? deviceList,
    List<MeasurePeriodEntity>? glucoseMeasurePeriod,
  }) {
    return ConfigInfoEntity()
      ..cGMReportIntervalHours = cGMReportIntervalHours ??
          this.cGMReportIntervalHours
      ..deviceList = deviceList ?? this.deviceList
      ..glucoseMeasurePeriod = glucoseMeasurePeriod ??
          this.glucoseMeasurePeriod;
  }
}