import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/active_result_entity.dart';

ActiveResultEntity $ActiveResultEntityFromJson(Map<String, dynamic> json) {
  final ActiveResultEntity activeResultEntity = ActiveResultEntity();
  final String? status = jsonConvert.convert<String>(json['status']);
  if (status != null) {
    activeResultEntity.status = status;
  }
  final String? message = jsonConvert.convert<String>(json['message']);
  if (message != null) {
    activeResultEntity.message = message;
  }
  final ActiveResultData? data = jsonConvert.convert<ActiveResultData>(
      json['data']);
  if (data != null) {
    activeResultEntity.data = data;
  }
  return activeResultEntity;
}

Map<String, dynamic> $ActiveResultEntityToJson(ActiveResultEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['status'] = entity.status;
  data['message'] = entity.message;
  data['data'] = entity.data?.toJson();
  return data;
}

extension ActiveResultEntityExtension on ActiveResultEntity {
  ActiveResultEntity copyWith({
    String? status,
    String? message,
    ActiveResultData? data,
  }) {
    return ActiveResultEntity()
      ..status = status ?? this.status
      ..message = message ?? this.message
      ..data = data ?? this.data;
  }
}

ActiveResultData $ActiveResultDataFromJson(Map<String, dynamic> json) {
  final ActiveResultData activeResultData = ActiveResultData();
  final int? activeResult = jsonConvert.convert<int>(json['activeResult']);
  if (activeResult != null) {
    activeResultData.activeResult = activeResult;
  }
  return activeResultData;
}

Map<String, dynamic> $ActiveResultDataToJson(ActiveResultData entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['activeResult'] = entity.activeResult;
  return data;
}

extension ActiveResultDataExtension on ActiveResultData {
  ActiveResultData copyWith({
    int? activeResult,
  }) {
    return ActiveResultData()
      ..activeResult = activeResult ?? this.activeResult;
  }
}