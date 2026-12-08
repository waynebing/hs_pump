import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/entity/cgm_data_entity.dart';
import 'package:ecare_health_flutter/entity/cgm_entity.dart';

class HistoryDataState {
  HistoryDataState() {
    ///Initialize variables
  }
  CgmDataEntity? cgmData;
  List<CgmEntity> mCgmDataList = [];
  HSPatientModelData? patient;
  bool enablePullUp = true;
  String tipStr = '血糖数据加载中....';
  int totalCount = 0;
}
