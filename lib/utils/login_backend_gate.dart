import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';

/// 登录后端暂不接入，页面入口和号码认证流程仍可使用。
class LoginBackendGate {
  LoginBackendGate._();

  // TODO: 后续确认短信发送、token 换取账号及会话保存接口后，再开放后端登录。
  static const bool enabled = false;

  /// 必须在发送短信、账号登录以及启动倒计时等操作之前检查。
  static bool ensureAvailable() {
    if (enabled) return true;
    ToastUtil.showToast('登录功能暂未开放');
    return false;
  }
}
