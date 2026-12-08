import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/bgm_history_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/bgm_history_entity.g.dart';

@JsonSerializable()
class BgmHistoryEntity {
	int? pageNum;
	int? pageSize;
	int? total;
	bool? hasNextPage;
	List<BgmHistoryRows>? rows;

	BgmHistoryEntity();

	factory BgmHistoryEntity.fromJson(Map<String, dynamic> json) => $BgmHistoryEntityFromJson(json);

	Map<String, dynamic> toJson() => $BgmHistoryEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class BgmHistoryRows {
	int? id;
	String? measureTime;
	double? measureValue;
	String? measurePeriod;

	BgmHistoryRows();

	factory BgmHistoryRows.fromJson(Map<String, dynamic> json) => $BgmHistoryRowsFromJson(json);

	Map<String, dynamic> toJson() => $BgmHistoryRowsToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}