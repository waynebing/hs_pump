import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/device_entity.dart';

DeviceEntity $DeviceEntityFromJson(Map<String, dynamic> json) {
  final DeviceEntity deviceEntity = DeviceEntity();
  final String? categoryName = jsonConvert.convert<String>(
      json['categoryName']);
  if (categoryName != null) {
    deviceEntity.categoryName = categoryName;
  }
  final String? categoryType = jsonConvert.convert<String>(
      json['categoryType']);
  if (categoryType != null) {
    deviceEntity.categoryType = categoryType;
  }
  final List<
      DeviceCategoryDeviceList>? categoryDeviceList = (json['categoryDeviceList'] as List<
      dynamic>?)?.map(
          (e) =>
      jsonConvert.convert<DeviceCategoryDeviceList>(
          e) as DeviceCategoryDeviceList).toList();
  if (categoryDeviceList != null) {
    deviceEntity.categoryDeviceList = categoryDeviceList;
  }
  return deviceEntity;
}

Map<String, dynamic> $DeviceEntityToJson(DeviceEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['categoryName'] = entity.categoryName;
  data['categoryType'] = entity.categoryType;
  data['categoryDeviceList'] =
      entity.categoryDeviceList?.map((v) => v.toJson()).toList();
  return data;
}

extension DeviceEntityExtension on DeviceEntity {
  DeviceEntity copyWith({
    String? categoryName,
    String? categoryType,
    List<DeviceCategoryDeviceList>? categoryDeviceList,
  }) {
    return DeviceEntity()
      ..categoryName = categoryName ?? this.categoryName
      ..categoryType = categoryType ?? this.categoryType
      ..categoryDeviceList = categoryDeviceList ?? this.categoryDeviceList;
  }
}

DeviceCategoryDeviceList $DeviceCategoryDeviceListFromJson(
    Map<String, dynamic> json) {
  final DeviceCategoryDeviceList deviceCategoryDeviceList = DeviceCategoryDeviceList();
  final String? equipmentName = jsonConvert.convert<String>(
      json['equipmentName']);
  if (equipmentName != null) {
    deviceCategoryDeviceList.equipmentName = equipmentName;
  }
  final String? manufacturer = jsonConvert.convert<String>(
      json['manufacturer']);
  if (manufacturer != null) {
    deviceCategoryDeviceList.manufacturer = manufacturer;
  }
  final String? equipmentType = jsonConvert.convert<String>(
      json['equipmentType']);
  if (equipmentType != null) {
    deviceCategoryDeviceList.equipmentType = equipmentType;
  }
  final int? communicationMethod = jsonConvert.convert<int>(
      json['communicationMethod']);
  if (communicationMethod != null) {
    deviceCategoryDeviceList.communicationMethod = communicationMethod;
  }
  return deviceCategoryDeviceList;
}

Map<String, dynamic> $DeviceCategoryDeviceListToJson(
    DeviceCategoryDeviceList entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['equipmentName'] = entity.equipmentName;
  data['manufacturer'] = entity.manufacturer;
  data['equipmentType'] = entity.equipmentType;
  data['communicationMethod'] = entity.communicationMethod;
  return data;
}

extension DeviceCategoryDeviceListExtension on DeviceCategoryDeviceList {
  DeviceCategoryDeviceList copyWith({
    String? equipmentName,
    String? manufacturer,
    String? equipmentType,
    int? communicationMethod,
  }) {
    return DeviceCategoryDeviceList()
      ..equipmentName = equipmentName ?? this.equipmentName
      ..manufacturer = manufacturer ?? this.manufacturer
      ..equipmentType = equipmentType ?? this.equipmentType
      ..communicationMethod = communicationMethod ?? this.communicationMethod;
  }
}