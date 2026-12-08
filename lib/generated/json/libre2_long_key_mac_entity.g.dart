import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/libre2_long_key_mac_entity.dart';

Libre2LongKeyMacEntity $Libre2LongKeyMacEntityFromJson(
    Map<String, dynamic> json) {
  final Libre2LongKeyMacEntity libre2LongKeyMacEntity = Libre2LongKeyMacEntity();
  final String? bluetoothName = jsonConvert.convert<String>(
      json['bluetoothName']);
  if (bluetoothName != null) {
    libre2LongKeyMacEntity.bluetoothName = bluetoothName;
  }
  final String? authKey = jsonConvert.convert<String>(json['authKey']);
  if (authKey != null) {
    libre2LongKeyMacEntity.authKey = authKey;
  }
  final String? macAddress = jsonConvert.convert<String>(json['macAddress']);
  if (macAddress != null) {
    libre2LongKeyMacEntity.macAddress = macAddress;
  }
  final String? tagId = jsonConvert.convert<String>(json['tagId']);
  if (tagId != null) {
    libre2LongKeyMacEntity.tagId = tagId;
  }
  return libre2LongKeyMacEntity;
}

Map<String, dynamic> $Libre2LongKeyMacEntityToJson(
    Libre2LongKeyMacEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['bluetoothName'] = entity.bluetoothName;
  data['authKey'] = entity.authKey;
  data['macAddress'] = entity.macAddress;
  data['tagId'] = entity.tagId;
  return data;
}

extension Libre2LongKeyMacEntityExtension on Libre2LongKeyMacEntity {
  Libre2LongKeyMacEntity copyWith({
    String? bluetoothName,
    String? authKey,
    String? macAddress,
    String? tagId,
  }) {
    return Libre2LongKeyMacEntity()
      ..bluetoothName = bluetoothName ?? this.bluetoothName
      ..authKey = authKey ?? this.authKey
      ..macAddress = macAddress ?? this.macAddress
      ..tagId = tagId ?? this.tagId;
  }
}