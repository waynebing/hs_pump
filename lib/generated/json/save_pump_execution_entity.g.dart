import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/save_pump_execution_entity.dart';

SavePumpExecutionEntity $SavePumpExecutionEntityFromJson(
    Map<String, dynamic> json) {
  final SavePumpExecutionEntity savePumpExecutionEntity = SavePumpExecutionEntity();
  final String? pumpSn = jsonConvert.convert<String>(json['pumpSn']);
  if (pumpSn != null) {
    savePumpExecutionEntity.pumpSn = pumpSn;
  }
  final String? patientId = jsonConvert.convert<String>(json['patientId']);
  if (patientId != null) {
    savePumpExecutionEntity.patientId = patientId;
  }
  final String? baseStartTime = jsonConvert.convert<String>(
      json['baseStartTime']);
  if (baseStartTime != null) {
    savePumpExecutionEntity.baseStartTime = baseStartTime;
  }
  final List<SavePumpBasalItem>? pumpBasal = (json['pumpBasal'] as List<
      dynamic>?)
      ?.map(
          (e) => jsonConvert.convert<SavePumpBasalItem>(e) as SavePumpBasalItem)
      .toList();
  if (pumpBasal != null) {
    savePumpExecutionEntity.pumpBasal = pumpBasal;
  }
  final List<SavePumpBolusItem>? pumpBolus = (json['pumpBolus'] as List<
      dynamic>?)
      ?.map(
          (e) => jsonConvert.convert<SavePumpBolusItem>(e) as SavePumpBolusItem)
      .toList();
  if (pumpBolus != null) {
    savePumpExecutionEntity.pumpBolus = pumpBolus;
  }
  return savePumpExecutionEntity;
}

Map<String, dynamic> $SavePumpExecutionEntityToJson(
    SavePumpExecutionEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['pumpSn'] = entity.pumpSn;
  data['patientId'] = entity.patientId;
  data['baseStartTime'] = entity.baseStartTime;
  data['pumpBasal'] = entity.pumpBasal?.map((v) => v.toJson()).toList();
  data['pumpBolus'] = entity.pumpBolus?.map((v) => v.toJson()).toList();
  return data;
}

extension SavePumpExecutionEntityExtension on SavePumpExecutionEntity {
  SavePumpExecutionEntity copyWith({
    String? pumpSn,
    String? patientId,
    String? baseStartTime,
    List<SavePumpBasalItem>? pumpBasal,
    List<SavePumpBolusItem>? pumpBolus,
  }) {
    return SavePumpExecutionEntity()
      ..pumpSn = pumpSn ?? this.pumpSn
      ..patientId = patientId ?? this.patientId
      ..baseStartTime = baseStartTime ?? this.baseStartTime
      ..pumpBasal = pumpBasal ?? this.pumpBasal
      ..pumpBolus = pumpBolus ?? this.pumpBolus;
  }
}

SavePumpBasalItem $SavePumpBasalItemFromJson(Map<String, dynamic> json) {
  final SavePumpBasalItem savePumpBasalItem = SavePumpBasalItem();
  final String? startTime = jsonConvert.convert<String>(json['startTime']);
  if (startTime != null) {
    savePumpBasalItem.startTime = startTime;
  }
  final String? endTime = jsonConvert.convert<String>(json['endTime']);
  if (endTime != null) {
    savePumpBasalItem.endTime = endTime;
  }
  final int? basalType = jsonConvert.convert<int>(json['basalType']);
  if (basalType != null) {
    savePumpBasalItem.basalType = basalType;
  }
  final double? baseRate = jsonConvert.convert<double>(json['baseRate']);
  if (baseRate != null) {
    savePumpBasalItem.baseRate = baseRate;
  }
  final String? recordIndex = jsonConvert.convert<String>(json['recordIndex']);
  if (recordIndex != null) {
    savePumpBasalItem.recordIndex = recordIndex;
  }
  return savePumpBasalItem;
}

Map<String, dynamic> $SavePumpBasalItemToJson(SavePumpBasalItem entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['startTime'] = entity.startTime;
  data['endTime'] = entity.endTime;
  data['basalType'] = entity.basalType;
  data['baseRate'] = entity.baseRate;
  data['recordIndex'] = entity.recordIndex;
  return data;
}

extension SavePumpBasalItemExtension on SavePumpBasalItem {
  SavePumpBasalItem copyWith({
    String? startTime,
    String? endTime,
    int? basalType,
    double? baseRate,
    String? recordIndex,
  }) {
    return SavePumpBasalItem()
      ..startTime = startTime ?? this.startTime
      ..endTime = endTime ?? this.endTime
      ..basalType = basalType ?? this.basalType
      ..baseRate = baseRate ?? this.baseRate
      ..recordIndex = recordIndex ?? this.recordIndex;
  }
}

SavePumpBolusItem $SavePumpBolusItemFromJson(Map<String, dynamic> json) {
  final SavePumpBolusItem savePumpBolusItem = SavePumpBolusItem();
  final String? measureTime = jsonConvert.convert<String>(json['measureTime']);
  if (measureTime != null) {
    savePumpBolusItem.measureTime = measureTime;
  }
  final String? measureEndTime = jsonConvert.convert<String>(
      json['measureEndTime']);
  if (measureEndTime != null) {
    savePumpBolusItem.measureEndTime = measureEndTime;
  }
  final double? dose = jsonConvert.convert<double>(json['dose']);
  if (dose != null) {
    savePumpBolusItem.dose = dose;
  }
  final double? targetDosage = jsonConvert.convert<double>(
      json['targetDosage']);
  if (targetDosage != null) {
    savePumpBolusItem.targetDosage = targetDosage;
  }
  final int? bolusType = jsonConvert.convert<int>(json['bolusType']);
  if (bolusType != null) {
    savePumpBolusItem.bolusType = bolusType;
  }
  final String? recordIndex = jsonConvert.convert<String>(json['recordIndex']);
  if (recordIndex != null) {
    savePumpBolusItem.recordIndex = recordIndex;
  }
  return savePumpBolusItem;
}

Map<String, dynamic> $SavePumpBolusItemToJson(SavePumpBolusItem entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['measureTime'] = entity.measureTime;
  data['measureEndTime'] = entity.measureEndTime;
  data['dose'] = entity.dose;
  data['targetDosage'] = entity.targetDosage;
  data['bolusType'] = entity.bolusType;
  data['recordIndex'] = entity.recordIndex;
  return data;
}

extension SavePumpBolusItemExtension on SavePumpBolusItem {
  SavePumpBolusItem copyWith({
    String? measureTime,
    String? measureEndTime,
    double? dose,
    double? targetDosage,
    int? bolusType,
    String? recordIndex,
  }) {
    return SavePumpBolusItem()
      ..measureTime = measureTime ?? this.measureTime
      ..measureEndTime = measureEndTime ?? this.measureEndTime
      ..dose = dose ?? this.dose
      ..targetDosage = targetDosage ?? this.targetDosage
      ..bolusType = bolusType ?? this.bolusType
      ..recordIndex = recordIndex ?? this.recordIndex;
  }
}