import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/biochemical_history_entity.dart';

BiochemicalHistoryEntity $BiochemicalHistoryEntityFromJson(
    Map<String, dynamic> json) {
  final BiochemicalHistoryEntity biochemicalHistoryEntity = BiochemicalHistoryEntity();
  final int? pageNum = jsonConvert.convert<int>(json['pageNum']);
  if (pageNum != null) {
    biochemicalHistoryEntity.pageNum = pageNum;
  }
  final int? pageSize = jsonConvert.convert<int>(json['pageSize']);
  if (pageSize != null) {
    biochemicalHistoryEntity.pageSize = pageSize;
  }
  final int? total = jsonConvert.convert<int>(json['total']);
  if (total != null) {
    biochemicalHistoryEntity.total = total;
  }
  final bool? hasNextPage = jsonConvert.convert<bool>(json['hasNextPage']);
  if (hasNextPage != null) {
    biochemicalHistoryEntity.hasNextPage = hasNextPage;
  }
  final List<BiochemicalHistoryRows>? rows = (json['rows'] as List<dynamic>?)
      ?.map(
          (e) =>
      jsonConvert.convert<BiochemicalHistoryRows>(e) as BiochemicalHistoryRows)
      .toList();
  if (rows != null) {
    biochemicalHistoryEntity.rows = rows;
  }
  return biochemicalHistoryEntity;
}

Map<String, dynamic> $BiochemicalHistoryEntityToJson(
    BiochemicalHistoryEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['pageNum'] = entity.pageNum;
  data['pageSize'] = entity.pageSize;
  data['total'] = entity.total;
  data['hasNextPage'] = entity.hasNextPage;
  data['rows'] = entity.rows?.map((v) => v.toJson()).toList();
  return data;
}

extension BiochemicalHistoryEntityExtension on BiochemicalHistoryEntity {
  BiochemicalHistoryEntity copyWith({
    int? pageNum,
    int? pageSize,
    int? total,
    bool? hasNextPage,
    List<BiochemicalHistoryRows>? rows,
  }) {
    return BiochemicalHistoryEntity()
      ..pageNum = pageNum ?? this.pageNum
      ..pageSize = pageSize ?? this.pageSize
      ..total = total ?? this.total
      ..hasNextPage = hasNextPage ?? this.hasNextPage
      ..rows = rows ?? this.rows;
  }
}

BiochemicalHistoryRows $BiochemicalHistoryRowsFromJson(
    Map<String, dynamic> json) {
  final BiochemicalHistoryRows biochemicalHistoryRows = BiochemicalHistoryRows();
  final int? type = jsonConvert.convert<int>(json['type']);
  if (type != null) {
    biochemicalHistoryRows.type = type;
  }
  final int? id = jsonConvert.convert<int>(json['id']);
  if (id != null) {
    biochemicalHistoryRows.id = id;
  }
  final String? measureTime = jsonConvert.convert<String>(json['measureTime']);
  if (measureTime != null) {
    biochemicalHistoryRows.measureTime = measureTime;
  }
  final double? tc = jsonConvert.convert<double>(json['tc']);
  if (tc != null) {
    biochemicalHistoryRows.tc = tc;
  }
  final double? tg = jsonConvert.convert<double>(json['tg']);
  if (tg != null) {
    biochemicalHistoryRows.tg = tg;
  }
  final double? hdlC = jsonConvert.convert<double>(json['hdlC']);
  if (hdlC != null) {
    biochemicalHistoryRows.hdlC = hdlC;
  }
  final double? ldlC = jsonConvert.convert<double>(json['ldlC']);
  if (ldlC != null) {
    biochemicalHistoryRows.ldlC = ldlC;
  }
  final double? tcHdlC = jsonConvert.convert<double>(json['tcHdlC']);
  if (tcHdlC != null) {
    biochemicalHistoryRows.tcHdlC = tcHdlC;
  }
  final double? measureValue = jsonConvert.convert<double>(
      json['measureValue']);
  if (measureValue != null) {
    biochemicalHistoryRows.measureValue = measureValue;
  }
  return biochemicalHistoryRows;
}

Map<String, dynamic> $BiochemicalHistoryRowsToJson(
    BiochemicalHistoryRows entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['type'] = entity.type;
  data['id'] = entity.id;
  data['measureTime'] = entity.measureTime;
  data['tc'] = entity.tc;
  data['tg'] = entity.tg;
  data['hdlC'] = entity.hdlC;
  data['ldlC'] = entity.ldlC;
  data['tcHdlC'] = entity.tcHdlC;
  data['measureValue'] = entity.measureValue;
  return data;
}

extension BiochemicalHistoryRowsExtension on BiochemicalHistoryRows {
  BiochemicalHistoryRows copyWith({
    int? type,
    int? id,
    String? measureTime,
    double? tc,
    double? tg,
    double? hdlC,
    double? ldlC,
    double? tcHdlC,
    double? measureValue,
  }) {
    return BiochemicalHistoryRows()
      ..type = type ?? this.type
      ..id = id ?? this.id
      ..measureTime = measureTime ?? this.measureTime
      ..tc = tc ?? this.tc
      ..tg = tg ?? this.tg
      ..hdlC = hdlC ?? this.hdlC
      ..ldlC = ldlC ?? this.ldlC
      ..tcHdlC = tcHdlC ?? this.tcHdlC
      ..measureValue = measureValue ?? this.measureValue;
  }
}