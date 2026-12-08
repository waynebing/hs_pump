import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/save_pump_execution_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/save_pump_execution_entity.g.dart';

@JsonSerializable()
class SavePumpExecutionEntity {
  String? pumpSn;
  String? patientId;
  String? baseStartTime;
  List<SavePumpBasalItem>? pumpBasal;
  List<SavePumpBolusItem>? pumpBolus;

  SavePumpExecutionEntity();

  factory SavePumpExecutionEntity.fromJson(Map<String, dynamic> json) =>
      $SavePumpExecutionEntityFromJson(json);

  Map<String, dynamic> toJson() => $SavePumpExecutionEntityToJson(this);

  @override
  String toString() => jsonEncode(this);
}

@JsonSerializable()
class SavePumpBasalItem {
  String? startTime;
  String? endTime;
  int? basalType;
  double? baseRate;
  String? recordIndex;

  SavePumpBasalItem();

  factory SavePumpBasalItem.fromJson(Map<String, dynamic> json) =>
      $SavePumpBasalItemFromJson(json);

  Map<String, dynamic> toJson() => $SavePumpBasalItemToJson(this);
}

@JsonSerializable()
class SavePumpBolusItem {
  String? measureTime;
  String? measureEndTime;
  double? dose;
  double? targetDosage;
  int? bolusType;
  String? recordIndex;

  SavePumpBolusItem();

  factory SavePumpBolusItem.fromJson(Map<String, dynamic> json) =>
      $SavePumpBolusItemFromJson(json);

  Map<String, dynamic> toJson() => $SavePumpBolusItemToJson(this);
}
