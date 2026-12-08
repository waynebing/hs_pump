import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/libre2_long_key_mac_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/libre2_long_key_mac_entity.g.dart';

@JsonSerializable()
class Libre2LongKeyMacEntity {
	String? bluetoothName;
	String? authKey;
	String? macAddress;
	String? tagId;

	Libre2LongKeyMacEntity();

	factory Libre2LongKeyMacEntity.fromJson(Map<String, dynamic> json) => $Libre2LongKeyMacEntityFromJson(json);

	Map<String, dynamic> toJson() => $Libre2LongKeyMacEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}