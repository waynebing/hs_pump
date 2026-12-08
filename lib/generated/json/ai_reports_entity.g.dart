import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/ai_reports_entity.dart';

ReportsEntity $ReportsEntityFromJson(Map<String, dynamic> json) {
  final ReportsEntity reportsEntity = ReportsEntity();
  final List<ReportsItems>? items = (json['items'] as List<dynamic>?)?.map(
          (e) => jsonConvert.convert<ReportsItems>(e) as ReportsItems).toList();
  if (items != null) {
    reportsEntity.items = items;
  }
  final int? total = jsonConvert.convert<int>(json['total']);
  if (total != null) {
    reportsEntity.total = total;
  }
  return reportsEntity;
}

Map<String, dynamic> $ReportsEntityToJson(ReportsEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['items'] = entity.items?.map((v) => v.toJson()).toList();
  data['total'] = entity.total;
  return data;
}

extension ReportsEntityExtension on ReportsEntity {
  ReportsEntity copyWith({
    List<ReportsItems>? items,
    int? total,
  }) {
    return ReportsEntity()
      ..items = items ?? this.items
      ..total = total ?? this.total;
  }
}

ReportsItems $ReportsItemsFromJson(Map<String, dynamic> json) {
  final ReportsItems reportsItems = ReportsItems();
  final String? id = jsonConvert.convert<String>(json['id']);
  if (id != null) {
    reportsItems.id = id;
  }
  final String? periodType = jsonConvert.convert<String>(json['periodType']);
  if (periodType != null) {
    reportsItems.periodType = periodType;
  }
  final String? periodStart = jsonConvert.convert<String>(json['periodStart']);
  if (periodStart != null) {
    reportsItems.periodStart = periodStart;
  }
  final String? periodEnd = jsonConvert.convert<String>(json['periodEnd']);
  if (periodEnd != null) {
    reportsItems.periodEnd = periodEnd;
  }
  final String? title = jsonConvert.convert<String>(json['title']);
  if (title != null) {
    reportsItems.title = title;
  }
  final String? summary = jsonConvert.convert<String>(json['summary']);
  if (summary != null) {
    reportsItems.summary = summary;
  }
  final int? score = jsonConvert.convert<int>(json['score']);
  if (score != null) {
    reportsItems.score = score;
  }
  final String? createTime = jsonConvert.convert<String>(json['createTime']);
  if (createTime != null) {
    reportsItems.createTime = createTime;
  }
  return reportsItems;
}

Map<String, dynamic> $ReportsItemsToJson(ReportsItems entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['id'] = entity.id;
  data['periodType'] = entity.periodType;
  data['periodStart'] = entity.periodStart;
  data['periodEnd'] = entity.periodEnd;
  data['title'] = entity.title;
  data['summary'] = entity.summary;
  data['score'] = entity.score;
  data['createTime'] = entity.createTime;
  return data;
}

extension ReportsItemsExtension on ReportsItems {
  ReportsItems copyWith({
    String? id,
    String? periodType,
    String? periodStart,
    String? periodEnd,
    String? title,
    String? summary,
    int? score,
    String? createTime,
  }) {
    return ReportsItems()
      ..id = id ?? this.id
      ..periodType = periodType ?? this.periodType
      ..periodStart = periodStart ?? this.periodStart
      ..periodEnd = periodEnd ?? this.periodEnd
      ..title = title ?? this.title
      ..summary = summary ?? this.summary
      ..score = score ?? this.score
      ..createTime = createTime ?? this.createTime;
  }
}