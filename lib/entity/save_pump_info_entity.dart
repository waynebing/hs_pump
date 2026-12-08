import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/save_pump_info_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/save_pump_info_entity.g.dart';

@JsonSerializable()
class SavePumpInfoEntity {
  /// 厂家：lianying-联影
  String? manufacturer;
  /// 设备类型，联影 uAP 550s：uAP_550s
  String? equipmentType;
  /// 通讯方式，1-4G，2-蓝牙
  int? communicationMethod;
  String? pumpSn;
  int? battery;
  double? surplus;
  double? basalRate;
  /// 泵状态，0：输注暂停，1：输注中
  int? pumpStatus;
  String? pumpTime;
  /// 额外信息(JSON)，如配对码
  String? extraInfo;

  SavePumpInfoEntity();

  factory SavePumpInfoEntity.fromJson(Map<String, dynamic> json) =>
      $SavePumpInfoEntityFromJson(json);

  Map<String, dynamic> toJson() => $SavePumpInfoEntityToJson(this);

  @override
  String toString() => jsonEncode(this);
}
