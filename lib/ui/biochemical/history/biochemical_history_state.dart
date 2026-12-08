import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/entity/biochemical_data.dart';

class BiochemicalHistoryState {
  BiochemicalHistoryState() {
    ///Initialize variables
  }

  String historyTip = '数据加载中...';
  //患者信息
  HSPatientModelData? patient;
  List<BiochemicalData> mHistoryDataList = [];
  BindDeviceData? device;
}
