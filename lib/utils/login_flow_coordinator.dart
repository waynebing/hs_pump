import 'dart:async';

import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/login_backend_gate.dart';
import 'package:ecare_health_flutter/utils/one_click_login_service.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';

/// 两套「我的」页面共用的登录流程，不依赖任何页面控制器。
class LoginFlowCoordinator {
  LoginFlowCoordinator._();

  static final instance = LoginFlowCoordinator._();
  Future<void>? _inFlight;

  Future<void> login() {
    return _inFlight ??= _login().whenComplete(() => _inFlight = null);
  }

  Future<void> _login() async {
    EasyLoading.show();
    try {
      final result = await OneClickLoginService.instance.authenticate(
        onAuthPageShown: () => EasyLoading.dismiss(),
      );
      EasyLoading.dismiss();
      switch (result.status) {
        case OneClickLoginStatus.success:
          await _exchangeToken(result.token!);
          break;
        case OneClickLoginStatus.cancelled:
          break;
        case OneClickLoginStatus.fallback:
          await _openCodeLogin();
          break;
      }
    } finally {
      EasyLoading.dismiss();
    }
  }

  Future<void> _openCodeLogin() async {
    if (Get.currentRoute != Routes.CODE_LOGIN_PAGE) {
      await Get.toNamed<void>(Routes.CODE_LOGIN_PAGE);
    }
  }

  Future<void> _exchangeToken(String token) async {
    // 后端暂不接入：保留原有会话处理，开放前由统一开关拦截。
    if (!LoginBackendGate.ensureAvailable()) return;
    EasyLoading.show();
    try {
      final loginInfo = await HttpRequestManager().login(1, token: token);
      if (loginInfo == null) {
        EasyLoading.dismiss();
        ToastUtil.showToast('一键登录失败，请使用其他方式登录');
        await _openCodeLogin();
        return;
      }
      if ((loginInfo.patientId ?? '').isEmpty || loginInfo.patient == null) {
        ToastUtil.showToast('登录失败');
        return;
      }
      ToastUtil.showToast('登录成功');
      EventBus().emit(EventBusName.REFRESH_LOGIN_INFO, [0]);
      Future.delayed(const Duration(milliseconds: 100), () {
        EventBus().emit(EventBusName.REFRESH_GLU_LOGININFO, [0]);
      });
    } catch (error, stack) {
      LogUtil().logE(
        tag: 'LoginFlowCoordinator',
        msg: 'one-click login failed: $error\n$stack',
      );
      ToastUtil.showToast('登录失败，请重试');
    } finally {
      EasyLoading.dismiss();
    }
  }
}
