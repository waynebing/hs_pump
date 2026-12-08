import 'package:ecare_health_flutter/db/base/database_manage.dart';

class AddUricAcidState {
  AddUricAcidState() {
    ///Initialize variables
  }

  //患者信息
  HSPatientModelData? patient;
  String measureTime = '';
  //是否已保存数据
  bool saveDataSuccess = false;
  //绑定的设备
  BindDeviceData? device;
}
