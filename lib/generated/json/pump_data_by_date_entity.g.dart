import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/pump_data_by_date_entity.dart';

PumpDataByDateEntity $PumpDataByDateEntityFromJson(Map<String, dynamic> json) {
  final PumpDataByDateEntity pumpDataByDateEntity = PumpDataByDateEntity();
  final String? pageSize = jsonConvert.convert<String>(json['pageSize']);
  if (pageSize != null) {
    pumpDataByDateEntity.pageSize = pageSize;
  }
  final String? pageNum = jsonConvert.convert<String>(json['pageNum']);
  if (pageNum != null) {
    pumpDataByDateEntity.pageNum = pageNum;
  }
  final int? total = jsonConvert.convert<int>(json['total']);
  if (total != null) {
    pumpDataByDateEntity.total = total;
  }
  final bool? hasNextPage = jsonConvert.convert<bool>(json['hasNextPage']);
  if (hasNextPage != null) {
    pumpDataByDateEntity.hasNextPage = hasNextPage;
  }
  final List<PumpDataByDateDayRow>? rows = (json['rows'] as List<dynamic>?)
      ?.map(
          (e) =>
      jsonConvert.convert<PumpDataByDateDayRow>(e) as PumpDataByDateDayRow)
      .toList();
  if (rows != null) {
    pumpDataByDateEntity.rows = rows;
  }
  return pumpDataByDateEntity;
}

Map<String, dynamic> $PumpDataByDateEntityToJson(PumpDataByDateEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['pageSize'] = entity.pageSize;
  data['pageNum'] = entity.pageNum;
  data['total'] = entity.total;
  data['hasNextPage'] = entity.hasNextPage;
  data['rows'] = entity.rows?.map((v) => v.toJson()).toList();
  return data;
}

extension PumpDataByDateEntityExtension on PumpDataByDateEntity {
  PumpDataByDateEntity copyWith({
    String? pageSize,
    String? pageNum,
    int? total,
    bool? hasNextPage,
    List<PumpDataByDateDayRow>? rows,
  }) {
    return PumpDataByDateEntity()
      ..pageSize = pageSize ?? this.pageSize
      ..pageNum = pageNum ?? this.pageNum
      ..total = total ?? this.total
      ..hasNextPage = hasNextPage ?? this.hasNextPage
      ..rows = rows ?? this.rows;
  }
}

PumpDataByDateDayRow $PumpDataByDateDayRowFromJson(Map<String, dynamic> json) {
  final PumpDataByDateDayRow pumpDataByDateDayRow = PumpDataByDateDayRow();
  final String? measureDate = jsonConvert.convert<String>(json['measureDate']);
  if (measureDate != null) {
    pumpDataByDateDayRow.measureDate = measureDate;
  }
  final double? totalDose = jsonConvert.convert<double>(json['totalDose']);
  if (totalDose != null) {
    pumpDataByDateDayRow.totalDose = totalDose;
  }
  final List<PumpDataByDateRecord>? data = (json['data'] as List<dynamic>?)
      ?.map(
          (e) =>
      jsonConvert.convert<PumpDataByDateRecord>(e) as PumpDataByDateRecord)
      .toList();
  if (data != null) {
    pumpDataByDateDayRow.data = data;
  }
  return pumpDataByDateDayRow;
}

Map<String, dynamic> $PumpDataByDateDayRowToJson(PumpDataByDateDayRow entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['measureDate'] = entity.measureDate;
  data['totalDose'] = entity.totalDose;
  data['data'] = entity.data?.map((v) => v.toJson()).toList();
  return data;
}

extension PumpDataByDateDayRowExtension on PumpDataByDateDayRow {
  PumpDataByDateDayRow copyWith({
    String? measureDate,
    double? totalDose,
    List<PumpDataByDateRecord>? data,
  }) {
    return PumpDataByDateDayRow()
      ..measureDate = measureDate ?? this.measureDate
      ..totalDose = totalDose ?? this.totalDose
      ..data = data ?? this.data;
  }
}

PumpDataByDateRecord $PumpDataByDateRecordFromJson(Map<String, dynamic> json) {
  final PumpDataByDateRecord pumpDataByDateRecord = PumpDataByDateRecord();
  final int? execType = jsonConvert.convert<int>(json['execType']);
  if (execType != null) {
    pumpDataByDateRecord.execType = execType;
  }
  final int? execMethod = jsonConvert.convert<int>(json['execMethod']);
  if (execMethod != null) {
    pumpDataByDateRecord.execMethod = execMethod;
  }
  final String? startTime = jsonConvert.convert<String>(json['startTime']);
  if (startTime != null) {
    pumpDataByDateRecord.startTime = startTime;
  }
  final String? endTime = jsonConvert.convert<String>(json['endTime']);
  if (endTime != null) {
    pumpDataByDateRecord.endTime = endTime;
  }
  final double? baseRate = jsonConvert.convert<double>(json['baseRate']);
  if (baseRate != null) {
    pumpDataByDateRecord.baseRate = baseRate;
  }
  final String? measureTime = jsonConvert.convert<String>(json['measureTime']);
  if (measureTime != null) {
    pumpDataByDateRecord.measureTime = measureTime;
  }
  final String? measureEndTime = jsonConvert.convert<String>(
      json['measureEndTime']);
  if (measureEndTime != null) {
    pumpDataByDateRecord.measureEndTime = measureEndTime;
  }
  final String? measurePeriod = jsonConvert.convert<String>(
      json['measurePeriod']);
  if (measurePeriod != null) {
    pumpDataByDateRecord.measurePeriod = measurePeriod;
  }
  final double? dose = jsonConvert.convert<double>(json['dose']);
  if (dose != null) {
    pumpDataByDateRecord.dose = dose;
  }
  return pumpDataByDateRecord;
}

Map<String, dynamic> $PumpDataByDateRecordToJson(PumpDataByDateRecord entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['execType'] = entity.execType;
  data['execMethod'] = entity.execMethod;
  data['startTime'] = entity.startTime;
  data['endTime'] = entity.endTime;
  data['baseRate'] = entity.baseRate;
  data['measureTime'] = entity.measureTime;
  data['measureEndTime'] = entity.measureEndTime;
  data['measurePeriod'] = entity.measurePeriod;
  data['dose'] = entity.dose;
  return data;
}

extension PumpDataByDateRecordExtension on PumpDataByDateRecord {
  PumpDataByDateRecord copyWith({
    int? execType,
    int? execMethod,
    String? startTime,
    String? endTime,
    double? baseRate,
    String? measureTime,
    String? measureEndTime,
    String? measurePeriod,
    double? dose,
  }) {
    return PumpDataByDateRecord()
      ..execType = execType ?? this.execType
      ..execMethod = execMethod ?? this.execMethod
      ..startTime = startTime ?? this.startTime
      ..endTime = endTime ?? this.endTime
      ..baseRate = baseRate ?? this.baseRate
      ..measureTime = measureTime ?? this.measureTime
      ..measureEndTime = measureEndTime ?? this.measureEndTime
      ..measurePeriod = measurePeriod ?? this.measurePeriod
      ..dose = dose ?? this.dose;
  }
}