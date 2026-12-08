import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/bluetooth_device_entity.dart';

BluetoothDeviceEntity $BluetoothDeviceEntityFromJson(
    Map<String, dynamic> json) {
  final BluetoothDeviceEntity bluetoothDeviceEntity = BluetoothDeviceEntity();
  final String? bluetoothName = jsonConvert.convert<String>(
      json['bluetoothName']);
  if (bluetoothName != null) {
    bluetoothDeviceEntity.bluetoothName = bluetoothName;
  }
  final String? macAddress = jsonConvert.convert<String>(json['macAddress']);
  if (macAddress != null) {
    bluetoothDeviceEntity.macAddress = macAddress;
  }
  final int? rssi = jsonConvert.convert<int>(json['rssi']);
  if (rssi != null) {
    bluetoothDeviceEntity.rssi = rssi;
  }
  final int? state = jsonConvert.convert<int>(json['state']);
  if (state != null) {
    bluetoothDeviceEntity.state = state;
  }
  final int? gattStatus = jsonConvert.convert<int>(json['gattStatus']);
  if (gattStatus != null) {
    bluetoothDeviceEntity.gattStatus = gattStatus;
  }
  return bluetoothDeviceEntity;
}

Map<String, dynamic> $BluetoothDeviceEntityToJson(
    BluetoothDeviceEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['bluetoothName'] = entity.bluetoothName;
  data['macAddress'] = entity.macAddress;
  data['rssi'] = entity.rssi;
  data['state'] = entity.state;
  data['gattStatus'] = entity.gattStatus;
  return data;
}

extension BluetoothDeviceEntityExtension on BluetoothDeviceEntity {
  BluetoothDeviceEntity copyWith({
    String? bluetoothName,
    String? macAddress,
    int? rssi,
    int? state,
    int? gattStatus,
  }) {
    return BluetoothDeviceEntity()
      ..bluetoothName = bluetoothName ?? this.bluetoothName
      ..macAddress = macAddress ?? this.macAddress
      ..rssi = rssi ?? this.rssi
      ..state = state ?? this.state
      ..gattStatus = gattStatus ?? this.gattStatus;
  }
}