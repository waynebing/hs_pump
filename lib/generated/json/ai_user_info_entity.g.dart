import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/ai_user_info_entity.dart';

AiUserInfoEntity $AiUserInfoEntityFromJson(Map<String, dynamic> json) {
  final AiUserInfoEntity aiUserInfoEntity = AiUserInfoEntity();
  final String? id = jsonConvert.convert<String>(json['id']);
  if (id != null) {
    aiUserInfoEntity.id = id;
  }
  final String? name = jsonConvert.convert<String>(json['name']);
  if (name != null) {
    aiUserInfoEntity.name = name;
  }
  final String? phone = jsonConvert.convert<String>(json['phone']);
  if (phone != null) {
    aiUserInfoEntity.phone = phone;
  }
  final int? age = jsonConvert.convert<int>(json['age']);
  if (age != null) {
    aiUserInfoEntity.age = age;
  }
  final String? gender = jsonConvert.convert<String>(json['gender']);
  if (gender != null) {
    aiUserInfoEntity.gender = gender;
  }
  final bool? isDeviceBound = jsonConvert.convert<bool>(json['isDeviceBound']);
  if (isDeviceBound != null) {
    aiUserInfoEntity.isDeviceBound = isDeviceBound;
  }
  final String? deviceBoundTime = jsonConvert.convert<String>(
      json['deviceBoundTime']);
  if (deviceBoundTime != null) {
    aiUserInfoEntity.deviceBoundTime = deviceBoundTime;
  }
  final String? deviceId = jsonConvert.convert<String>(json['deviceId']);
  if (deviceId != null) {
    aiUserInfoEntity.deviceId = deviceId;
  }
  final dynamic doctor = json['doctor'];
  if (doctor != null) {
    aiUserInfoEntity.doctor = doctor;
  }
  final String? createTime = jsonConvert.convert<String>(json['createTime']);
  if (createTime != null) {
    aiUserInfoEntity.createTime = createTime;
  }
  final String? updateTime = jsonConvert.convert<String>(json['updateTime']);
  if (updateTime != null) {
    aiUserInfoEntity.updateTime = updateTime;
  }
  final String? registrationId = jsonConvert.convert<String>(
      json['registrationId']);
  if (registrationId != null) {
    aiUserInfoEntity.registrationId = registrationId;
  }
  return aiUserInfoEntity;
}

Map<String, dynamic> $AiUserInfoEntityToJson(AiUserInfoEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['id'] = entity.id;
  data['name'] = entity.name;
  data['phone'] = entity.phone;
  data['age'] = entity.age;
  data['gender'] = entity.gender;
  data['isDeviceBound'] = entity.isDeviceBound;
  data['deviceBoundTime'] = entity.deviceBoundTime;
  data['deviceId'] = entity.deviceId;
  data['doctor'] = entity.doctor;
  data['createTime'] = entity.createTime;
  data['updateTime'] = entity.updateTime;
  data['registrationId'] = entity.registrationId;
  return data;
}

extension AiUserInfoEntityExtension on AiUserInfoEntity {
  AiUserInfoEntity copyWith({
    String? id,
    String? name,
    String? phone,
    int? age,
    String? gender,
    bool? isDeviceBound,
    String? deviceBoundTime,
    String? deviceId,
    dynamic doctor,
    String? createTime,
    String? updateTime,
    String? registrationId,
  }) {
    return AiUserInfoEntity()
      ..id = id ?? this.id
      ..name = name ?? this.name
      ..phone = phone ?? this.phone
      ..age = age ?? this.age
      ..gender = gender ?? this.gender
      ..isDeviceBound = isDeviceBound ?? this.isDeviceBound
      ..deviceBoundTime = deviceBoundTime ?? this.deviceBoundTime
      ..deviceId = deviceId ?? this.deviceId
      ..doctor = doctor ?? this.doctor
      ..createTime = createTime ?? this.createTime
      ..updateTime = updateTime ?? this.updateTime
      ..registrationId = registrationId ?? this.registrationId;
  }
}