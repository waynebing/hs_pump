import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/bluetooth_service_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/bluetooth_service_entity.g.dart';

@JsonSerializable()
class BluetoothServiceEntity {
	String? serviceUUID;
	String? characteristicUUID;
	BluetoothServiceProperty? property;

	BluetoothServiceEntity();

	factory BluetoothServiceEntity.fromJson(Map<String, dynamic> json) => $BluetoothServiceEntityFromJson(json);

	Map<String, dynamic> toJson() => $BluetoothServiceEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class BluetoothServiceProperty {
	bool? readable;
	bool? writeable;
	bool? writeWithoutResponse;
	bool? notifiable;
	bool? indicatable;

	BluetoothServiceProperty();

	factory BluetoothServiceProperty.fromJson(Map<String, dynamic> json) => $BluetoothServicePropertyFromJson(json);

	Map<String, dynamic> toJson() => $BluetoothServicePropertyToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}