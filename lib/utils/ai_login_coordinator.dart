import 'dart:async';

import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/entity/login_info_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

/// 主账号登录与 AI 登录解耦：按需完成 AI 登录，合并并发请求，并在成功后通知 AI 相关页面刷新。
class AiLoginCoordinator {
  AiLoginCoordinator._();

  static final AiLoginCoordinator instance = AiLoginCoordinator._();

  static const String _tag = 'AiLoginCoordinator';

  Future<bool>? _inFlight;

  /// 确保本地存在有效 AI token。主账号未登录时直接返回 false。
  ///
  /// [forceRefresh] 为 true 时先清空本地 AI token 再重新登录（用于 401 过期刷新）。
  Future<bool> ensureAiLoggedIn({
    bool forceRefresh = false,
    LoginInfoEntity? loginInfo,
  }) async {
    if (!forceRefresh) {
      final String? existing =
          await LocalStorage.get(LocalStorageKey.AI_TOKEN_KEY);
      if (existing != null && existing.isNotEmpty) {
        return true;
      }
    } else {
      await LocalStorage.save(LocalStorageKey.AI_TOKEN_KEY, '');
    }

    if (!await LoginUtils.isLogin()) {
      return false;
    }

    if (_inFlight != null) {
      return _inFlight!;
    }

    final completer = Completer<bool>();
    _inFlight = completer.future;
    try {
      final bool ok =
          await HttpRequestManager().syncAiLoginSession(loginInfo: loginInfo);
      if (ok) {
        _notifyAiLoginSuccess();
      }
      completer.complete(ok);
      return ok;
    } catch (e, stack) {
      LogUtil().logE(
        tag: _tag,
        msg: 'ensureAiLoggedIn failed: $e\n$stack',
      );
      completer.complete(false);
      return false;
    } finally {
      _inFlight = null;
    }
  }

  void _notifyAiLoginSuccess() {
    EventBus().emit(EventBusName.LOGIN_REFRESH_AI_HEALTH, [0]);
    EventBus().emit(EventBusName.LOGIN_REFRESH_ASSISTANT, EventArgs.LOGIN_ARG);
  }
}
