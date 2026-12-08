import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/bgm_history_entity.dart';

BgmHistoryEntity $BgmHistoryEntityFromJson(Map<String, dynamic> json) {
  final BgmHistoryEntity bgmHistoryEntity = BgmHistoryEntity();
  final int? pageNum = jsonConvert.convert<int>(json['pageNum']);
  if (pageNum != null) {
    bgmHistoryEntity.pageNum = pageNum;
  }
  final int? pageSize = jsonConvert.convert<int>(json['pageSize']);
  if (pageSize != null) {
    bgmHistoryEntity.pageSize = pageSize;
  }
  final int? total = jsonConvert.convert<int>(json['total']);
  if (total != null) {
    bgmHistoryEntity.total = total;
  }
  final bool? hasNextPage = jsonConvert.convert<bool>(json['hasNextPage']);
  if (hasNextPage != null) {
    bgmHistoryEntity.hasNextPage = hasNextPage;
  }
  final List<BgmHistoryRows>? rows = (json['rows'] as List<dynamic>?)
      ?.map(
          (e) => jsonConvert.convert<BgmHistoryRows>(e) as BgmHistoryRows)
      .toList();
  if (rows != null) {
    bgmHistoryEntity.rows = rows;
  }
  return bgmHistoryEntity;
}

Map<String, dynamic> $BgmHistoryEntityToJson(BgmHistoryEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['pageNum'] = entity.pageNum;
  data['pageSize'] = entity.pageSize;
  data['total'] = entity.total;
  data['hasNextPage'] = entity.hasNextPage;
  data['rows'] = entity.rows?.map((v) => v.toJson()).toList();
  return data;
}

extension BgmHistoryEntityExtension on BgmHistoryEntity {
  BgmHistoryEntity copyWith({
    int? pageNum,
    int? pageSize,
    int? total,
    bool? hasNextPage,
    List<BgmHistoryRows>? rows,
  }) {
    return BgmHistoryEntity()
      ..pageNum = pageNum ?? this.pageNum
      ..pageSize = pageSize ?? this.pageSize
      ..total = total ?? this.total
      ..hasNextPage = hasNextPage ?? this.hasNextPage
      ..rows = rows ?? this.rows;
  }
}

BgmHistoryRows $BgmHistoryRowsFromJson(Map<String, dynamic> json) {
  final BgmHistoryRows bgmHistoryRows = BgmHistoryRows();
  final int? id = jsonConvert.convert<int>(json['id']);
  if (id != null) {
    bgmHistoryRows.id = id;
  }
  final String? measureTime = jsonConvert.convert<String>(json['measureTime']);
  if (measureTime != null) {
    bgmHistoryRows.measureTime = measureTime;
  }
  final double? measureValue = jsonConvert.convert<double>(
      json['measureValue']);
  if (measureValue != null) {
    bgmHistoryRows.measureValue = measureValue;
  }
  final String? measurePeriod = jsonConvert.convert<String>(
      json['measurePeriod']);
  if (measurePeriod != null) {
    bgmHistoryRows.measurePeriod = measurePeriod;
  }
  return bgmHistoryRows;
}

Map<String, dynamic> $BgmHistoryRowsToJson(BgmHistoryRows entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['id'] = entity.id;
  data['measureTime'] = entity.measureTime;
  data['measureValue'] = entity.measureValue;
  data['measurePeriod'] = entity.measurePeriod;
  return data;
}

extension BgmHistoryRowsExtension on BgmHistoryRows {
  BgmHistoryRows copyWith({
    int? id,
    String? measureTime,
    double? measureValue,
    String? measurePeriod,
  }) {
    return BgmHistoryRows()
      ..id = id ?? this.id
      ..measureTime = measureTime ?? this.measureTime
      ..measureValue = measureValue ?? this.measureValue
      ..measurePeriod = measurePeriod ?? this.measurePeriod;
  }
}