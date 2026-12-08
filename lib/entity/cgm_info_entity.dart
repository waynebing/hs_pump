import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/cgm_info_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/cgm_info_entity.g.dart';

@JsonSerializable()
class CgmInfoEntity {
	int? mState;
	String? mSensorSN;
	String? mStartTime;
	int? mSensorRunTime;

	CgmInfoEntity();

	factory CgmInfoEntity.fromJson(Map<String, dynamic> json) => $CgmInfoEntityFromJson(json);

	Map<String, dynamic> toJson() => $CgmInfoEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}