import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/device_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/device_entity.g.dart';

///设备列表
@JsonSerializable()
class DeviceEntity {
	//类别名称,CGM血糖、胰岛素泵、BGM血糖、血脂等
	String? categoryName;
	//类别类型,cgm、pump、bgm、bloodLipid
	String? categoryType;
	List<DeviceCategoryDeviceList>? categoryDeviceList;

	DeviceEntity();

	factory DeviceEntity.fromJson(Map<String, dynamic> json) => $DeviceEntityFromJson(json);

	Map<String, dynamic> toJson() => $DeviceEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class DeviceCategoryDeviceList {
	//设备名称全称，例如联影550S
	String? equipmentName;
	//设备厂商
	String? manufacturer;
	//设备类型，例如 uAP_550s
	String? equipmentType;
	//通讯方式，4G、蓝牙、NFC
	int? communicationMethod;

	DeviceCategoryDeviceList();

	factory DeviceCategoryDeviceList.fromJson(Map<String, dynamic> json) => $DeviceCategoryDeviceListFromJson(json);

	Map<String, dynamic> toJson() => $DeviceCategoryDeviceListToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}