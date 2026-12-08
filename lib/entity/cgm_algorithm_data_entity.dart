import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/cgm_algorithm_data_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/cgm_algorithm_data_entity.g.dart';

@JsonSerializable()
class CgmAlgorithmDataEntity {
	String? cgmSn;
	String? connCode;
	String? k1;
	String? b1;
	String? t1;
	String? kv;
	String? b0;
	String? tc;
	String? e1;
	String? k2;
	String? addition;

	CgmAlgorithmDataEntity();

	factory CgmAlgorithmDataEntity.fromJson(Map<String, dynamic> json) => $CgmAlgorithmDataEntityFromJson(json);

	Map<String, dynamic> toJson() => $CgmAlgorithmDataEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}