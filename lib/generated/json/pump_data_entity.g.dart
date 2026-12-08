import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/pump_data_entity.dart';

PumpDataEntity $PumpDataEntityFromJson(Map<String, dynamic> json) {
  final PumpDataEntity pumpDataEntity = PumpDataEntity();
  final PumpDataPumpBaseInfo? pumpBaseInfo = jsonConvert.convert<
      PumpDataPumpBaseInfo>(json['pumpBaseInfo']);
  if (pumpBaseInfo != null) {
    pumpDataEntity.pumpBaseInfo = pumpBaseInfo;
  }
  final List<PumpDataPumpBasal>? pumpBasal = (json['pumpBasal'] as List<
      dynamic>?)
      ?.map(
          (e) => jsonConvert.convert<PumpDataPumpBasal>(e) as PumpDataPumpBasal)
      .toList();
  if (pumpBasal != null) {
    pumpDataEntity.pumpBasal = pumpBasal;
  }
  final List<PumpDataPumpBolus>? pumpBolus = (json['pumpBolus'] as List<
      dynamic>?)
      ?.map(
          (e) => jsonConvert.convert<PumpDataPumpBolus>(e) as PumpDataPumpBolus)
      .toList();
  if (pumpBolus != null) {
    pumpDataEntity.pumpBolus = pumpBolus;
  }
  return pumpDataEntity;
}

Map<String, dynamic> $PumpDataEntityToJson(PumpDataEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['pumpBaseInfo'] = entity.pumpBaseInfo?.toJson();
  data['pumpBasal'] = entity.pumpBasal?.map((v) => v.toJson()).toList();
  data['pumpBolus'] = entity.pumpBolus?.map((v) => v.toJson()).toList();
  return data;
}

extension PumpDataEntityExtension on PumpDataEntity {
  PumpDataEntity copyWith({
    PumpDataPumpBaseInfo? pumpBaseInfo,
    List<PumpDataPumpBasal>? pumpBasal,
    List<PumpDataPumpBolus>? pumpBolus,
  }) {
    return PumpDataEntity()
      ..pumpBaseInfo = pumpBaseInfo ?? this.pumpBaseInfo
      ..pumpBasal = pumpBasal ?? this.pumpBasal
      ..pumpBolus = pumpBolus ?? this.pumpBolus;
  }
}

PumpDataPumpBaseInfo $PumpDataPumpBaseInfoFromJson(Map<String, dynamic> json) {
  final PumpDataPumpBaseInfo pumpDataPumpBaseInfo = PumpDataPumpBaseInfo();
  final String? pumpSN = jsonConvert.convert<String>(json['pumpSN']);
  if (pumpSN != null) {
    pumpDataPumpBaseInfo.pumpSN = pumpSN;
  }
  final double? pumpBattery = jsonConvert.convert<double>(json['pumpBattery']);
  if (pumpBattery != null) {
    pumpDataPumpBaseInfo.pumpBattery = pumpBattery;
  }
  final String? pumpTime = jsonConvert.convert<String>(json['pumpTime']);
  if (pumpTime != null) {
    pumpDataPumpBaseInfo.pumpTime = pumpTime;
  }
  final double? pumpRemainingDosage = jsonConvert.convert<double>(
      json['pumpRemainingDosage']);
  if (pumpRemainingDosage != null) {
    pumpDataPumpBaseInfo.pumpRemainingDosage = pumpRemainingDosage;
  }
  final int? pumpStatus = jsonConvert.convert<int>(json['pumpStatus']);
  if (pumpStatus != null) {
    pumpDataPumpBaseInfo.pumpStatus = pumpStatus;
  }
  return pumpDataPumpBaseInfo;
}

Map<String, dynamic> $PumpDataPumpBaseInfoToJson(PumpDataPumpBaseInfo entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['pumpSN'] = entity.pumpSN;
  data['pumpBattery'] = entity.pumpBattery;
  data['pumpTime'] = entity.pumpTime;
  data['pumpRemainingDosage'] = entity.pumpRemainingDosage;
  data['pumpStatus'] = entity.pumpStatus;
  return data;
}

extension PumpDataPumpBaseInfoExtension on PumpDataPumpBaseInfo {
  PumpDataPumpBaseInfo copyWith({
    String? pumpSN,
    double? pumpBattery,
    String? pumpTime,
    double? pumpRemainingDosage,
    int? pumpStatus,
  }) {
    return PumpDataPumpBaseInfo()
      ..pumpSN = pumpSN ?? this.pumpSN
      ..pumpBattery = pumpBattery ?? this.pumpBattery
      ..pumpTime = pumpTime ?? this.pumpTime
      ..pumpRemainingDosage = pumpRemainingDosage ?? this.pumpRemainingDosage
      ..pumpStatus = pumpStatus ?? this.pumpStatus;
  }
}

PumpDataPumpBasal $PumpDataPumpBasalFromJson(Map<String, dynamic> json) {
  final PumpDataPumpBasal pumpDataPumpBasal = PumpDataPumpBasal();
  final String? startTime = jsonConvert.convert<String>(json['startTime']);
  if (startTime != null) {
    pumpDataPumpBasal.startTime = startTime;
  }
  final String? endTime = jsonConvert.convert<String>(json['endTime']);
  if (endTime != null) {
    pumpDataPumpBasal.endTime = endTime;
  }
  final double? baseRate = jsonConvert.convert<double>(json['baseRate']);
  if (baseRate != null) {
    pumpDataPumpBasal.baseRate = baseRate;
  }
  return pumpDataPumpBasal;
}

Map<String, dynamic> $PumpDataPumpBasalToJson(PumpDataPumpBasal entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['startTime'] = entity.startTime;
  data['endTime'] = entity.endTime;
  data['baseRate'] = entity.baseRate;
  return data;
}

extension PumpDataPumpBasalExtension on PumpDataPumpBasal {
  PumpDataPumpBasal copyWith({
    String? startTime,
    String? endTime,
    double? baseRate,
  }) {
    return PumpDataPumpBasal()
      ..startTime = startTime ?? this.startTime
      ..endTime = endTime ?? this.endTime
      ..baseRate = baseRate ?? this.baseRate;
  }
}

PumpDataPumpBolus $PumpDataPumpBolusFromJson(Map<String, dynamic> json) {
  final PumpDataPumpBolus pumpDataPumpBolus = PumpDataPumpBolus();
  final String? measureTime = jsonConvert.convert<String>(json['measureTime']);
  if (measureTime != null) {
    pumpDataPumpBolus.measureTime = measureTime;
  }
  final String? measureEndTime = jsonConvert.convert<String>(
      json['measureEndTime']);
  if (measureEndTime != null) {
    pumpDataPumpBolus.measureEndTime = measureEndTime;
  }
  final double? dose = jsonConvert.convert<double>(json['dose']);
  if (dose != null) {
    pumpDataPumpBolus.dose = dose;
  }
  return pumpDataPumpBolus;
}

Map<String, dynamic> $PumpDataPumpBolusToJson(PumpDataPumpBolus entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['measureTime'] = entity.measureTime;
  data['measureEndTime'] = entity.measureEndTime;
  data['dose'] = entity.dose;
  return data;
}

extension PumpDataPumpBolusExtension on PumpDataPumpBolus {
  PumpDataPumpBolus copyWith({
    String? measureTime,
    String? measureEndTime,
    double? dose,
  }) {
    return PumpDataPumpBolus()
      ..measureTime = measureTime ?? this.measureTime
      ..measureEndTime = measureEndTime ?? this.measureEndTime
      ..dose = dose ?? this.dose;
  }
}