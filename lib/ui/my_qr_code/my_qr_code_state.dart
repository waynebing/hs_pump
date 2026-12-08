import 'package:ecare_health_flutter/db/base/database_manage.dart';

class MyQrCodeState {
  MyQrCodeState() {
    ///Initialize variables
  }

  HSPatientModelData? patient;
  //绑定的CGM设备
  BindDeviceData? bindCGMDevice;
  //已绑定的胰岛素泵
  BindDeviceData? bindPumpDevice;
  String qrCodeStart = 'http://doctormp.hesicare.cn/qrcode/doctor';
}
