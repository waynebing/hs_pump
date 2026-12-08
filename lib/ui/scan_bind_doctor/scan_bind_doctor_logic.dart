import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/app_system_ui.dart';
import 'package:ecare_health_flutter/utils/permission_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

import 'scan_bind_doctor_state.dart';

class ScanLogic extends BaseGetxController {
  static const String TAG = 'ScanLogic';

  final ScanState state = ScanState();

  //二维码扫描线划过的高度
  double get scanAreaHeightFraction => 0.60;

  bool get isHospitalLinkScan => state.pageFrom == 0;

  late BuildContext context;
  void setContext(BuildContext context) {
    this.context = context;
  }

  @override
  void onInit() {
    super.onInit();
    state.pageFrom = Get.arguments ?? 0;
    state.isLeavingPage = false;
    state.future = state.completer.future;
    state.future?.then((value) {
      if (!state.isLeavingPage) {
        showCameraDialog();
      }
    });
  }

  @override
  void onReady() async {
    super.onReady();
    final PermissionRequestResult cameraResult =
        await PermissionUtils.requestPermissionsWithTip([Permission.camera]);
    if (cameraResult == PermissionRequestResult.cancelled) {
      leaveAndBack();
      return;
    }
    if (cameraResult != PermissionRequestResult.granted) {
      showCameraDialog();
      return;
    }
    LogUtil().logE(tag: TAG, msg: 'scan bind doctor camera granted');
    _showScanner();
  }

  Future<void> parseBarcode(BarcodeCapture barcodes) async {
    if (state.isLeavingPage || !state.showScanner) {
      return;
    }
    await HapticFeedback.selectionClick();
    state.barcode = barcodes.barcodes.first;
    LogUtil().logD(tag: TAG, msg: 'scan result : ${state.barcode}');
    if (state.barcode != null) {
      try {
        if (state.pageFrom == 1) {
          //扫描晶捷CGM二维码
          _parseEaglenosCode();
        } else {
          //扫描绑定医生二维码
          _parseBindDoctorCode();
        }
      } catch (e) {
        LogUtil().logE(
            tag: TAG,
            msg: 'scan error, barcode = ${state.barcode}, ex: ${e.toString()}');
        ToastUtil.showToast('请扫描正确的二维码');
      }
    }
  }

  void goManualHospitalLink() {
    if (state.isLeavingPage) {
      return;
    }
    _leaveScannerPage();
    Get.offNamed(Routes.HOSPITAL_LINK_HOSPITAL_PAGE);
  }

  /// 返回上一页：先恢复系统栏，再 pop，避免灰状态栏在过渡动画中闪一下。
  void leaveAndBack({dynamic result = ''}) {
    if (state.isLeavingPage) {
      return;
    }
    _leaveScannerPage();
    Get.back(result: result);
  }

  /// 恢复 App 默认系统栏（浅色页深色字 + 隐藏底部虚拟键）。
  static void restoreAppSystemUi() {
    AppSystemUi.restoreAppDefault();
  }

  //扫描绑定医生二维码
  void _parseBindDoctorCode() {
    String barcodeContent = state.barcode?.displayValue ?? '';
    if (barcodeContent.startsWith(state.barcodeStart)) {
      Uri uri = Uri.parse(barcodeContent);
      Map<String, String> params = uri.queryParameters;

      state.hospitalId = params['hospitalId'] ?? '';
      state.hospitalName = params['hospitalName'] ?? '';
      state.deptId = params['deptId'] ?? '';
      state.deptName = params['deptName'] ?? '';
      state.doctorId = params['doctorId'] ?? '';
      state.doctorName = params['doctorName'] ?? '';
      state.codeType = params['qrcodeType'] ?? '';

      Map<String, String> pageParams = {};
      pageParams['hospitalId'] = state.hospitalId;
      pageParams['hospitalName'] = state.hospitalName;
      pageParams['deptId'] = state.deptId;
      pageParams['deptName'] = state.deptName;
      pageParams['doctorId'] = state.doctorId;
      pageParams['doctorName'] = state.doctorName;
      pageParams['codeType'] = state.codeType;
      _leaveScannerPage();
      Get.offNamed(Routes.PATIENT_EDIT_PAGE,
          arguments: 1, parameters: pageParams);
    } else {
      ToastUtil.showToast('请扫描正确的二维码');
    }
  }

  //扫描晶捷CGM二维码
  /*
   * 考虑两种二维码：一种包含网址 + sn号，一种只是sn号
   * 第一种二维码内容规格：
   * https://www.eaglenos.com?ble_code=AA2A2506 或 https://www.eaglenos.com/?ble_code=AA2A2506
   * 第二种二维码内容规格：AA2A2506
   */
  void _parseEaglenosCode() {
    String barcodeContent = state.barcode?.rawValue ?? '';
    String connCode = '';
    if (barcodeContent.startsWith(state.cgmBarcodeStart)) {
      List<String> resultArr = barcodeContent.split("=");
      if (resultArr.length != 2) {
        ToastUtil.showToast('请扫描正确的二维码');
        return;
      }
      connCode = resultArr[1];
      ToastUtil.showToast('扫描成功');
    } else {
      if (barcodeContent.length > 11) {
        ToastUtil.showToast('请扫描正确的二维码');
        return;
      }
      connCode = barcodeContent;
    }
    _leaveScannerPage();
    Get.back(result: connCode);
  }

  void showCameraDialog() {
    PermissionUtils.promptGoToSettingsFor(
      PermissionSettingsKind.camera,
      onCancel: () => leaveAndBack(),
      onOpenSettings: () => leaveAndBack(),
    );
  }

  void _showScanner() {
    if (state.isLeavingPage) {
      return;
    }
    state.showScanner = true;
    update();
  }

  void _leaveScannerPage() {
    state.isLeavingPage = true;
    state.showScanner = false;
    restoreAppSystemUi();
    update();
  }
}
