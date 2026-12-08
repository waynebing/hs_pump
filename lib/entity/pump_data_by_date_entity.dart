import 'dart:convert';

import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/pump_data_by_date_entity.g.dart';

export 'package:ecare_health_flutter/generated/json/pump_data_by_date_entity.g.dart';

/// 胰岛素泵记录按日期分页（/api/ecare/v2/pump/dataByDate）。
@JsonSerializable()
class PumpDataByDateEntity {
  String? pageSize;
  String? pageNum;
  int? total;
  bool? hasNextPage;
  List<PumpDataByDateDayRow>? rows;

  PumpDataByDateEntity();

  factory PumpDataByDateEntity.fromJson(Map<String, dynamic> json) =>
      $PumpDataByDateEntityFromJson(json);

  Map<String, dynamic> toJson() => $PumpDataByDateEntityToJson(this);

  @override
  String toString() => jsonEncode(this);
}

/// 单日胰岛素记录分组。
@JsonSerializable()
class PumpDataByDateDayRow {
  String? measureDate;
  double? totalDose;
  List<PumpDataByDateRecord>? data;

  PumpDataByDateDayRow();

  factory PumpDataByDateDayRow.fromJson(Map<String, dynamic> json) =>
      $PumpDataByDateDayRowFromJson(json);

  Map<String, dynamic> toJson() => $PumpDataByDateDayRowToJson(this);

  @override
  String toString() => jsonEncode(this);
}

/// 单条胰岛素执行记录。
@JsonSerializable()
class PumpDataByDateRecord {
  /// 1: 基础量 2: 大剂量
  int? execType;
  /// 1: 标准 2: 临时
  int? execMethod;
  String? startTime;
  String? endTime;
  double? baseRate;
  String? measureTime;
  String? measureEndTime;
  String? measurePeriod;
  double? dose;

  PumpDataByDateRecord();

  factory PumpDataByDateRecord.fromJson(Map<String, dynamic> json) =>
      $PumpDataByDateRecordFromJson(json);

  Map<String, dynamic> toJson() => $PumpDataByDateRecordToJson(this);

  @override
  String toString() => jsonEncode(this);
}
