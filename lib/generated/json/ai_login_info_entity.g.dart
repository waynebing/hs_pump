import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/ai_login_info_entity.dart';

AiLoginInfoEntity $AiLoginInfoEntityFromJson(Map<String, dynamic> json) {
  final AiLoginInfoEntity aiLoginInfoEntity = AiLoginInfoEntity();
  final String? token = jsonConvert.convert<String>(json['token']);
  if (token != null) {
    aiLoginInfoEntity.token = token;
  }
  return aiLoginInfoEntity;
}

Map<String, dynamic> $AiLoginInfoEntityToJson(AiLoginInfoEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['token'] = entity.token;
  return data;
}

extension AiLoginInfoEntityExtension on AiLoginInfoEntity {
  AiLoginInfoEntity copyWith({
    String? token,
  }) {
    return AiLoginInfoEntity()
      ..token = token ?? this.token;
  }
}