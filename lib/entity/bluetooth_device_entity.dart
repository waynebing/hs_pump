import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/bluetooth_device_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/bluetooth_device_entity.g.dart';

@JsonSerializable()
class BluetoothDeviceEntity {
	//蓝牙名称
	String? bluetoothName;
	//设备mac
	String? macAddress;
	//信号强度
	int? rssi;
	//连接状态 0:已断开 1连接中 2:已连接 3:正在断开连接
	int? state;
	/// Android GATT 回调 status（如 257 表示连接未建立即失败）
	int? gattStatus;

	BluetoothDeviceEntity();

	factory BluetoothDeviceEntity.fromJson(Map<String, dynamic> json) => $BluetoothDeviceEntityFromJson(json);

	Map<String, dynamic> toJson() => $BluetoothDeviceEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}