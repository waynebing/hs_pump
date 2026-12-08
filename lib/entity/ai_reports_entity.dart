import 'package:ecare_health_flutter/generated/json/ai_reports_entity.g.dart';
import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'dart:convert';

//报告列表返回实体类
@JsonSerializable()
class ReportsEntity {
	List<ReportsItems>? items;
	int? total;

	ReportsEntity();

	factory ReportsEntity.fromJson(Map<String, dynamic> json) => $ReportsEntityFromJson(json);

	Map<String, dynamic> toJson() => $ReportsEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

//报告列表
@JsonSerializable()
class ReportsItems {
	String? id;
	String? periodType;
	String? periodStart;
	String? periodEnd;
	String? title;
	String? summary;
	int? score;
	String? createTime;

	ReportsItems();

	factory ReportsItems.fromJson(Map<String, dynamic> json) => $ReportsItemsFromJson(json);

	Map<String, dynamic> toJson() => $ReportsItemsToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}