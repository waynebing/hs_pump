import 'dart:convert';

import 'package:ecare_health_flutter/entity/cgm_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/cgm_data_entity.g.dart';

@JsonSerializable()
class CgmDataEntity {
  String? pageSize;
  String? pageNum;
  int? total;
  bool? hasNextPage;
  List<CgmEntity>? rows;

  CgmDataEntity();

  factory CgmDataEntity.fromJson(Map<String, dynamic> json) => $CgmDataEntityFromJson(json);

  Map<String, dynamic> toJson() => $CgmDataEntityToJson(this);

  @override
  String toString() {
    return jsonEncode(this);
  }
}