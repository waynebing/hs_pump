import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/biochemical_history_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/biochemical_history_entity.g.dart';

@JsonSerializable()
class BiochemicalHistoryEntity {
	int? pageNum;
	int? pageSize;
	int? total;
	bool? hasNextPage;
	List<BiochemicalHistoryRows>? rows;

	BiochemicalHistoryEntity();

	factory BiochemicalHistoryEntity.fromJson(Map<String, dynamic> json) => $BiochemicalHistoryEntityFromJson(json);

	Map<String, dynamic> toJson() => $BiochemicalHistoryEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class BiochemicalHistoryRows {
	int? type;
	int? id;
	String? measureTime;
	double? tc;
	double? tg;
	double? hdlC;
	double? ldlC;
	double? tcHdlC;
	double? measureValue;

	BiochemicalHistoryRows();

	factory BiochemicalHistoryRows.fromJson(Map<String, dynamic> json) => $BiochemicalHistoryRowsFromJson(json);

	Map<String, dynamic> toJson() => $BiochemicalHistoryRowsToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}