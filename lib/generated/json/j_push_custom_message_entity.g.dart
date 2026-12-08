import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/j_push_custom_message_entity.dart';

JPushCustomMessageEntity $JPushCustomMessageEntityFromJson(
    Map<String, dynamic> json) {
  final JPushCustomMessageEntity jPushCustomMessageEntity = JPushCustomMessageEntity();
  final String? messageId = jsonConvert.convert<String>(json['message_id']);
  if (messageId != null) {
    jPushCustomMessageEntity.messageId = messageId;
  }
  final String? registrationId = jsonConvert.convert<String>(
      json['registration_id']);
  if (registrationId != null) {
    jPushCustomMessageEntity.registrationId = registrationId;
  }
  final String? type = jsonConvert.convert<String>(json['type']);
  if (type != null) {
    jPushCustomMessageEntity.type = type;
  }
  final String? subType = jsonConvert.convert<String>(json['sub_type']);
  if (subType != null) {
    jPushCustomMessageEntity.subType = subType;
  }
  final String? level = jsonConvert.convert<String>(json['level']);
  if (level != null) {
    jPushCustomMessageEntity.level = level;
  }
  final String? title = jsonConvert.convert<String>(json['title']);
  if (title != null) {
    jPushCustomMessageEntity.title = title;
  }
  final String? content = jsonConvert.convert<String>(json['content']);
  if (content != null) {
    jPushCustomMessageEntity.content = content;
  }
  final JPushCustomMessageData? data = jsonConvert.convert<
      JPushCustomMessageData>(json['data']);
  if (data != null) {
    jPushCustomMessageEntity.data = data;
  }
  final String? createdAt = jsonConvert.convert<String>(json['created_at']);
  if (createdAt != null) {
    jPushCustomMessageEntity.createdAt = createdAt;
  }
  final JPushCustomMessageAction? action = jsonConvert.convert<
      JPushCustomMessageAction>(json['action']);
  if (action != null) {
    jPushCustomMessageEntity.action = action;
  }
  return jPushCustomMessageEntity;
}

Map<String, dynamic> $JPushCustomMessageEntityToJson(
    JPushCustomMessageEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['message_id'] = entity.messageId;
  data['registration_id'] = entity.registrationId;
  data['type'] = entity.type;
  data['sub_type'] = entity.subType;
  data['level'] = entity.level;
  data['title'] = entity.title;
  data['content'] = entity.content;
  data['data'] = entity.data?.toJson();
  data['created_at'] = entity.createdAt;
  data['action'] = entity.action?.toJson();
  return data;
}

extension JPushCustomMessageEntityExtension on JPushCustomMessageEntity {
  JPushCustomMessageEntity copyWith({
    String? messageId,
    String? registrationId,
    String? type,
    String? subType,
    String? level,
    String? title,
    String? content,
    JPushCustomMessageData? data,
    String? createdAt,
    JPushCustomMessageAction? action,
  }) {
    return JPushCustomMessageEntity()
      ..messageId = messageId ?? this.messageId
      ..registrationId = registrationId ?? this.registrationId
      ..type = type ?? this.type
      ..subType = subType ?? this.subType
      ..level = level ?? this.level
      ..title = title ?? this.title
      ..content = content ?? this.content
      ..data = data ?? this.data
      ..createdAt = createdAt ?? this.createdAt
      ..action = action ?? this.action;
  }
}

JPushCustomMessageData $JPushCustomMessageDataFromJson(
    Map<String, dynamic> json) {
  final JPushCustomMessageData jPushCustomMessageData = JPushCustomMessageData();
  final double? glucoseValue = jsonConvert.convert<double>(
      json['glucose_value']);
  if (glucoseValue != null) {
    jPushCustomMessageData.glucoseValue = glucoseValue;
  }
  final String? unit = jsonConvert.convert<String>(json['unit']);
  if (unit != null) {
    jPushCustomMessageData.unit = unit;
  }
  final String? trend = jsonConvert.convert<String>(json['trend']);
  if (trend != null) {
    jPushCustomMessageData.trend = trend;
  }
  return jPushCustomMessageData;
}

Map<String, dynamic> $JPushCustomMessageDataToJson(
    JPushCustomMessageData entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['glucose_value'] = entity.glucoseValue;
  data['unit'] = entity.unit;
  data['trend'] = entity.trend;
  return data;
}

extension JPushCustomMessageDataExtension on JPushCustomMessageData {
  JPushCustomMessageData copyWith({
    double? glucoseValue,
    String? unit,
    String? trend,
  }) {
    return JPushCustomMessageData()
      ..glucoseValue = glucoseValue ?? this.glucoseValue
      ..unit = unit ?? this.unit
      ..trend = trend ?? this.trend;
  }
}

JPushCustomMessageAction $JPushCustomMessageActionFromJson(
    Map<String, dynamic> json) {
  final JPushCustomMessageAction jPushCustomMessageAction = JPushCustomMessageAction();
  final String? type = jsonConvert.convert<String>(json['glucose_value']);
  if (type != null) {
    jPushCustomMessageAction.type = type;
  }
  final String? target = jsonConvert.convert<String>(json['target']);
  if (target != null) {
    jPushCustomMessageAction.target = target;
  }
  final String? params = jsonConvert.convert<String>(json['params']);
  if (params != null) {
    jPushCustomMessageAction.params = params;
  }
  return jPushCustomMessageAction;
}

Map<String, dynamic> $JPushCustomMessageActionToJson(
    JPushCustomMessageAction entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['glucose_value'] = entity.type;
  data['target'] = entity.target;
  data['params'] = entity.params;
  return data;
}

extension JPushCustomMessageActionExtension on JPushCustomMessageAction {
  JPushCustomMessageAction copyWith({
    String? type,
    String? target,
    String? params,
  }) {
    return JPushCustomMessageAction()
      ..type = type ?? this.type
      ..target = target ?? this.target
      ..params = params ?? this.params;
  }
}