import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/cgm_info_entity.dart';

CgmInfoEntity $CgmInfoEntityFromJson(Map<String, dynamic> json) {
  final CgmInfoEntity cgmInfoEntity = CgmInfoEntity();
  final int? mState = jsonConvert.convert<int>(json['mState']);
  if (mState != null) {
    cgmInfoEntity.mState = mState;
  }
  final String? mSensorSN = jsonConvert.convert<String>(json['mSensorSN']);
  if (mSensorSN != null) {
    cgmInfoEntity.mSensorSN = mSensorSN;
  }
  final String? mStartTime = jsonConvert.convert<String>(json['mStartTime']);
  if (mStartTime != null) {
    cgmInfoEntity.mStartTime = mStartTime;
  }
  final int? mSensorRunTime = jsonConvert.convert<int>(json['mSensorRunTime']);
  if (mSensorRunTime != null) {
    cgmInfoEntity.mSensorRunTime = mSensorRunTime;
  }
  return cgmInfoEntity;
}

Map<String, dynamic> $CgmInfoEntityToJson(CgmInfoEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['mState'] = entity.mState;
  data['mSensorSN'] = entity.mSensorSN;
  data['mStartTime'] = entity.mStartTime;
  data['mSensorRunTime'] = entity.mSensorRunTime;
  return data;
}

extension CgmInfoEntityExtension on CgmInfoEntity {
  CgmInfoEntity copyWith({
    int? mState,
    String? mSensorSN,
    String? mStartTime,
    int? mSensorRunTime,
  }) {
    return CgmInfoEntity()
      ..mState = mState ?? this.mState
      ..mSensorSN = mSensorSN ?? this.mSensorSN
      ..mStartTime = mStartTime ?? this.mStartTime
      ..mSensorRunTime = mSensorRunTime ?? this.mSensorRunTime;
  }
}