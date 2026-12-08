import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/descriptor_result_entity.dart';

DescriptorResultEntity $DescriptorResultEntityFromJson(
    Map<String, dynamic> json) {
  final DescriptorResultEntity descriptorResultEntity = DescriptorResultEntity();
  final String? characteristicUUID = jsonConvert.convert<String>(
      json['characteristicUUID']);
  if (characteristicUUID != null) {
    descriptorResultEntity.characteristicUUID = characteristicUUID;
  }
  final int? state = jsonConvert.convert<int>(json['state']);
  if (state != null) {
    descriptorResultEntity.state = state;
  }
  return descriptorResultEntity;
}

Map<String, dynamic> $DescriptorResultEntityToJson(
    DescriptorResultEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['characteristicUUID'] = entity.characteristicUUID;
  data['state'] = entity.state;
  return data;
}

extension DescriptorResultEntityExtension on DescriptorResultEntity {
  DescriptorResultEntity copyWith({
    String? characteristicUUID,
    int? state,
  }) {
    return DescriptorResultEntity()
      ..characteristicUUID = characteristicUUID ?? this.characteristicUUID
      ..state = state ?? this.state;
  }
}