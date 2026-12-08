import 'dart:async';

import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/entity/login_info_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/common_reg_utils.dart';
import 'package:ecare_health_flutter/utils/login_backend_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:get/get_core/src/get_main.dart';

import 'code_login_state.dart';

class CodeLoginLogic extends BaseGetxController {
  static const String TAG = 'CodeLoginLogic';

  final CodeLoginState state = CodeLoginState();

  late BuildContext context;

  void setContext(BuildContext context) {
    this.context = context;
  }

  @override
  void onInit() {
    super.onInit();
    state.phoneController = TextEditingController(text: '');
    state.codeController = TextEditingController(text: '');
  }

  @override
  void onReady() {
    super.onReady();
  }

  @override
  void onClose() {
    state.phoneController.dispose();
    state.codeController.dispose();
    state.codeFocusNode.dispose();
    resetTimer();
    super.onClose();
  }

  void setVerCodeState(bool can) {
    state.canGetVerCode = can;
    update();
  }

  void setLoginState(bool can) {
    state.canLogin = can;
    update();
  }

  void changeAgreement() {
    state.agreement = !state.agreement;
    update();
  }

  //获取验证码
  Future getVerCode() async {
    String phone = state.phoneController.text.trim().toString();
    if(!CommonRegUtils.isPhone(phone)) {
      ToastUtil.showToast('请输入正确的手机号');
      return;
    }
    if(!state.agreement) {
      _showConfirmDialog(false, phone: phone);
      return;
    } else {
      getCode(phone); //获取验证码
    }
  }

  void startTimer() {
    resetTimer();
    state.countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (state.countdownNum > 1) {
        state.countdownNum--;
      } else {
        resetTimer();
      }
      update();
    });
  }

  void resetTimer() {
    state.countdownNum = 60;
    state.countdownTimer?.cancel();
    state.countdownTimer = null;
  }

  //验证码登录
  Future login() async{
    String mobile = state.phoneController.text.trim().toString();
    if(mobile.isEmpty) {
      ToastUtil.showToast('请输入手机号');
      return;
    }
    String code = state.codeController.text.trim().toString();
    if(code.isEmpty) {
      ToastUtil.showToast('请输入验证码');
      return;
    }
    if(!state.agreement) {
      _showConfirmDialog(true);
      return;
    }
    state.codeFocusNode.unfocus();
    if (!LoginBackendGate.ensureAvailable()) return;
    EasyLoading.show();
    try {
      LoginInfoEntity? loginInfo = await HttpRequestManager().login(2,mobile: mobile,mobileCode: code);
      if(loginInfo == null) {
        ToastUtil.showToast('登录失败');
        LogUtil().logE(tag: TAG, msg: 'loginInfo = null');
        return;
      }
      if ((loginInfo.patientId ?? '').isEmpty) {
        ToastUtil.showToast('登录失败');
        LogUtil().logE(tag: TAG, msg: 'patientId = null');
        return;
      }
      if (loginInfo.patient == null) {
        ToastUtil.showToast('登录失败');
        LogUtil().logE(tag: TAG, msg: 'getPatientInfo failed');
        return;
      }
      ToastUtil.showToast('登录成功');
      EventBus().emit(EventBusName.REFRESH_LOGIN_INFO, [0]);
      Future.delayed(Duration(milliseconds: 100), (){
        EventBus().emit(EventBusName.REFRESH_GLU_LOGININFO, [0]);
      });
      Get.back();
    } catch (e, stack) {
      LogUtil().logE(tag: TAG, msg: 'code login failed: $e\n$stack');
      ToastUtil.showToast('登录失败，请重试');
    } finally {
      EasyLoading.dismiss();
    }
  }

  //登录确认弹窗
  Future<void> _showConfirmDialog(bool isLogin,{String? phone}) async {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8.w),
        ),
        title: Text(
          "隐私政策及服务协议",
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            fontWeight: FontWeight.w500,
            color: COLOR_333333,
          ),
        ),
        content: Container(
          margin: EdgeInsets.only(top: 10.w),
          child: Row(children: [
            Text(
              "已阅读并同意",
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_14,
                color: COLOR_888888,
              ),
            ),
            SizedBox(width: 5.w),
            InkWell(
              splashColor: Colors.transparent,
              highlightColor: Colors.transparent,
              onTap: () {
                //跳转隐私政策页面
                Get.toNamed(Routes.PRIVACY_POLICY_PAGE, preventDuplicates: false);
              },
              child: Text(
                "隐私政策",
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                  color: COLOR_333333,
                ),
              ),
            ),
            SizedBox(width: 5.w),
            Text(
              "和",
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_14,
                color: COLOR_888888,
              ),
            ),
            SizedBox(width: 5.w),
            InkWell(
              splashColor: Colors.transparent,
              highlightColor: Colors.transparent,
              onTap: () {
                //跳转服务协议页面
                Get.toNamed(Routes.SERVICE_AGREEMENT_PAGE, preventDuplicates: false);
              },
              child: Text(
                "服务协议",
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                  color: COLOR_333333,
                ),
              ),
            ),
          ],),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actionsPadding: EdgeInsets.zero,
        actions: [
          Column(children: [
            Container(
              alignment: Alignment.center,
              margin: EdgeInsets.only(top: 10.w),
              child: CommonStyleButton(
                style: CommonButtonStyles.mainButtonPositiveStyle,
                onPressed: () {
                  Navigator.pop(context);
                  state.agreement = true;
                  update();
                  if(isLogin) {
                    login(); //登录
                  } else {
                    getCode(phone); //获取验证码
                  }
                },
                child: Text(
                  isLogin ? '同意并登录' : '同意并发送验证码',
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_16, color: Colors.white),
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Container(
                padding: EdgeInsets.all(10.w),
                child: Text(
                  "不同意",
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_14,
                      color: COLOR_888888
                  ),
                ),
              ),
            ),
          ],),
        ],
      ),
    );
  }

  //获取验证码
  Future<void> getCode(String? phone) async {
    if(state.countdownNum < 60) {
      return;
    }
    if (!LoginBackendGate.ensureAvailable()) return;
    state.buttonEnabled = false;
    Future.delayed(Duration(seconds: 10),(){
      state.buttonEnabled = true;
    });
    state.codeFocusNode.requestFocus();
    startTimer();
    ResultBean ret = await HttpManager().post(CommonNetUrl.getMobileCode, params: {'mobile': phone,'verifySign':''});
    if (ret.isSuccess()) {
      state.codeController.text = '';
      update();
    }else{
      LogUtil().logD(tag: TAG, msg: 'getMobileCode Failed ${ret.code}');
      ToastUtil.showToast(ret.message ?? '验证码发送失败');
      resetTimer();
      update();
    }
  }
}
