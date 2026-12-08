import 'dart:async';

import 'package:flutter/material.dart';

import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_widget/loading_dialog.dart';

/// 未登录场景下的统一提示弹窗（复用 [LoadingDialogUtil] 样式）。
class LoginPromptUtils {
  LoginPromptUtils._();

  /// [EventBusName.JUMP_TO_MINE_PAGE] 携带此参数时，切到「我的」后自动走一键登录。
  static const String jumpToMineAutoLoginArg = 'autoLogin';

  /// 登录成功后切回 AI Tab（与 [jumpToMineAutoLoginArg] 可同时携带）。
  static const String jumpToMineReturnToAiArg = 'returnToAi';

  /// 本次启动 App 内用户曾在 AI 登录弹窗点过「取消」，则不再在切 Tab 进入 AI 时弹窗。
  static bool _aiTabLoginPromptSuppressedThisSession = false;

  static bool get isAiTabLoginPromptSuppressed =>
      _aiTabLoginPromptSuppressedThisSession;

  static void suppressAiTabLoginPromptForSession() {
    _aiTabLoginPromptSuppressedThisSession = true;
  }

  /// 切到底部「AI 助手」Tab：未登录改为页内引导，不再弹窗。
  static Future<void> maybeShowAiLoginRequiredOnTabEntry() async {
    // 保留方法供旧调用点编译；未登录引导已改为 AI 页内「请您登录」。
  }

  /// AI 页「请您登录」：与弹窗「去登录」相同（切到我的 + 自动一键登录），并在登录成功后回 AI。
  static void navigateToLoginFromAi() {
    EventBus().emit(EventBusName.JUMP_TO_MINE_PAGE, {
      jumpToMineAutoLoginArg: true,
      jumpToMineReturnToAiArg: true,
    });
  }

  /// 功能操作前：主账号未登录时弹窗引导登录。
  static Future<void> promptAiAccessIfNeeded() async {
    if (!await LoginUtils.isLogin()) {
      showAiLoginRequired();
    }
  }

  /// 发送消息、快捷入口等功能操作：未登录一律弹窗（替代 Toast）。
  static void showAiLoginRequiredForAction() {
    unawaited(promptAiAccessIfNeeded());
  }

  static void showAiLoginRequired() {
    _show(
      'AI服务需要登录后才能使用',
      onLogin: navigateToLoginFromAi,
      onCancel: suppressAiTabLoginPromptForSession,
    );
  }

  static void showNfcBindLoginRequired() {
    _show(
      '绑定设备需登录账号',
      onLogin: () => EventBus().emit(EventBusName.JUMP_TO_MINE_PAGE, {
        jumpToMineAutoLoginArg: true,
      }),
    );
  }

  static void _show(
    String message, {
    required VoidCallback onLogin,
    VoidCallback? onCancel,
  }) {
    LoadingDialogUtil.instance.showLoading(
      message,
      false,
      showCancel: true,
      okText: '去登录',
      onOkTap: () {
        LoadingDialogUtil.instance.hideLoading();
        onLogin();
      },
      onCancelTap: () {
        LoadingDialogUtil.instance.hideLoading();
        onCancel?.call();
      },
    );
  }
}
