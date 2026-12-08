import 'package:ecare_health_flutter/db/base/database_manage.dart';

class AddGlucoseState {
  AddGlucoseState() {
    ///Initialize variables
  }

  //患者信息
  HSPatientModelData? patient;
  String measureTime = '';
  List<MeasurePeriodModelData> periodList = [];
  int selectedPeriodIndex = 0;
  //时段
  String glucosePeriod = '';
  String glucosePeriodName = '';
  double periodMin = 0;
  double periodMax = 0;
  //绑定的设备
  BindDeviceData? device;
}
