import 'package:ecare_health_flutter/db/base/database_manage.dart';

class AddBloodLipidState {
  AddBloodLipidState() {
    ///Initialize variables
  }

  //测量时间
  String measureTime = '';
  //患者信息
  HSPatientModelData? patient;
  //TC/HDL
  String tcHDLValue = '自动计算';
  //是否已保存数据
  bool saveDataSuccess = false;
  //绑定的设备
  BindDeviceData? device;
}
