import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/entity/bgm_history_entity.dart';

class BgmHistoryState {
  BgmHistoryState() {
    ///Initialize variables
  }

  String historyTip = '数据加载中...';
  HSPatientModelData? patient;
  List<BloodGlucoseRecordData> mBGMDataList = [];
  List<MeasurePeriodModelData> mPeriodDataList = [];
  BindDeviceData? device;
}
