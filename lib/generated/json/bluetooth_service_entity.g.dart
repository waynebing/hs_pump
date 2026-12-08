import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/bluetooth_service_entity.dart';

BluetoothServiceEntity $BluetoothServiceEntityFromJson(
    Map<String, dynamic> json) {
  final BluetoothServiceEntity bluetoothServiceEntity = BluetoothServiceEntity();
  final String? serviceUUID = jsonConvert.convert<String>(json['serviceUUID']);
  if (serviceUUID != null) {
    bluetoothServiceEntity.serviceUUID = serviceUUID;
  }
  final String? characteristicUUID = jsonConvert.convert<String>(
      json['characteristicUUID']);
  if (characteristicUUID != null) {
    bluetoothServiceEntity.characteristicUUID = characteristicUUID;
  }
  final BluetoothServiceProperty? property = jsonConvert.convert<
      BluetoothServiceProperty>(json['property']);
  if (property != null) {
    bluetoothServiceEntity.property = property;
  }
  return bluetoothServiceEntity;
}

Map<String, dynamic> $BluetoothServiceEntityToJson(
    BluetoothServiceEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['serviceUUID'] = entity.serviceUUID;
  data['characteristicUUID'] = entity.characteristicUUID;
  data['property'] = entity.property?.toJson();
  return data;
}

extension BluetoothServiceEntityExtension on BluetoothServiceEntity {
  BluetoothServiceEntity copyWith({
    String? serviceUUID,
    String? characteristicUUID,
    BluetoothServiceProperty? property,
  }) {
    return BluetoothServiceEntity()
      ..serviceUUID = serviceUUID ?? this.serviceUUID
      ..characteristicUUID = characteristicUUID ?? this.characteristicUUID
      ..property = property ?? this.property;
  }
}

BluetoothServiceProperty $BluetoothServicePropertyFromJson(
    Map<String, dynamic> json) {
  final BluetoothServiceProperty bluetoothServiceProperty = BluetoothServiceProperty();
  final bool? readable = jsonConvert.convert<bool>(json['readable']);
  if (readable != null) {
    bluetoothServiceProperty.readable = readable;
  }
  final bool? writeable = jsonConvert.convert<bool>(json['writeable']);
  if (writeable != null) {
    bluetoothServiceProperty.writeable = writeable;
  }
  final bool? writeWithoutResponse = jsonConvert.convert<bool>(
      json['writeWithoutResponse']);
  if (writeWithoutResponse != null) {
    bluetoothServiceProperty.writeWithoutResponse = writeWithoutResponse;
  }
  final bool? notifiable = jsonConvert.convert<bool>(json['notifiable']);
  if (notifiable != null) {
    bluetoothServiceProperty.notifiable = notifiable;
  }
  final bool? indicatable = jsonConvert.convert<bool>(json['indicatable']);
  if (indicatable != null) {
    bluetoothServiceProperty.indicatable = indicatable;
  }
  return bluetoothServiceProperty;
}

Map<String, dynamic> $BluetoothServicePropertyToJson(
    BluetoothServiceProperty entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['readable'] = entity.readable;
  data['writeable'] = entity.writeable;
  data['writeWithoutResponse'] = entity.writeWithoutResponse;
  data['notifiable'] = entity.notifiable;
  data['indicatable'] = entity.indicatable;
  return data;
}

extension BluetoothServicePropertyExtension on BluetoothServiceProperty {
  BluetoothServiceProperty copyWith({
    bool? readable,
    bool? writeable,
    bool? writeWithoutResponse,
    bool? notifiable,
    bool? indicatable,
  }) {
    return BluetoothServiceProperty()
      ..readable = readable ?? this.readable
      ..writeable = writeable ?? this.writeable
      ..writeWithoutResponse = writeWithoutResponse ?? this.writeWithoutResponse
      ..notifiable = notifiable ?? this.notifiable
      ..indicatable = indicatable ?? this.indicatable;
  }
}