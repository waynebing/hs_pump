import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/save_pump_alert_info_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/save_pump_alert_info_entity.g.dart';

@JsonSerializable()
class SavePumpAlertInfoEntity {
  String? pumpSn;
  String? alertTime;
  int? alertType;
  int? alarmStatus;
  String? recordIndex;

  SavePumpAlertInfoEntity();

  factory SavePumpAlertInfoEntity.fromJson(Map<String, dynamic> json) =>
      $SavePumpAlertInfoEntityFromJson(json);

  Map<String, dynamic> toJson() => $SavePumpAlertInfoEntityToJson(this);

  @override
  String toString() => jsonEncode(this);
}
