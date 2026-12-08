import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';

import 'my_qr_code_state.dart';

class MyQrCodeLogic extends BaseGetxController {
  final MyQrCodeState state = MyQrCodeState();

  @override
  void onInit() {
    super.onInit();
  }

  @override
  void onReady() {
    super.onReady();
    _getPatientInfo();
  }

  @override
  void onClose() {
    super.onClose();
  }

  //获取个人信息
  Future<void> _getPatientInfo() async {
    state.patient = await DBUtil().getSinglePatient();

    List<BindDeviceData> bindDeviceList = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_CGM);
    if (bindDeviceList.isNotEmpty) {
      state.bindCGMDevice = bindDeviceList[0];
    }

    List<BindDeviceData> bindPumpDeviceList = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_PUMP, status: '1');
    bindPumpDeviceList =
        bindPumpDeviceList.where(UtouchPumpHelper.isUtouchPump).toList();
    if (bindPumpDeviceList.isNotEmpty) {
      state.bindPumpDevice = bindPumpDeviceList[0];
    }

    update();
  }

  //显示个人信息二维码
  String generateQRData() {
    String patientName = state.patient?.patientName ?? '';
    String mobile = state.patient?.mobile ?? '';
    String cGMSn = state.bindCGMDevice?.deviceSN ?? '';
    String pumpSn = state.bindPumpDevice?.deviceSN ?? '';

    List<String> queryParams = [
      'patientName=$patientName',
      'mobile=$mobile',
      'cgmSn=$cGMSn',
      'pumpSn=$pumpSn',
    ];
    String queryString = queryParams.join('&');
    String qrString = '${state.qrCodeStart}?$queryString';
    return qrString;
  }

}
