import 'dart:async';
import 'dart:convert';

import 'package:ecare_health_flutter/channels/number_auth_channel.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';

enum OneClickLoginStatus { success, cancelled, fallback }

class OneClickLoginResult {
  const OneClickLoginResult(this.status, {this.token});

  final OneClickLoginStatus status;
  final String? token;
}

/// 只负责号码认证：授权页打开后继续等待用户操作，超时或失败则交给验证码登录。
/// 后端登录、加载提示和页面跳转由调用方处理。
class OneClickLoginService {
  OneClickLoginService({
    required Future<String> Function() requestToken,
    required Stream<void> authPageShown,
    required Future<void> Function() closeAuthPage,
    this.timeout = const Duration(seconds: 5),
  })  : _requestToken = requestToken,
        _authPageShown = authPageShown,
        _closeAuthPage = closeAuthPage;

  static final instance = OneClickLoginService(
    requestToken: NumberAuthChannel().getLoginToken,
    authPageShown: NumberAuthChannel().authPageShown,
    closeAuthPage: NumberAuthChannel().closeAuthPage,
  );

  final Future<String> Function() _requestToken;
  final Stream<void> _authPageShown;
  final Future<void> Function() _closeAuthPage;
  final Duration timeout;
  Future<OneClickLoginResult>? _inFlight;

  /// 合并重复点击，避免多个原生取号请求覆盖彼此的回调。
  Future<OneClickLoginResult> authenticate({void Function()? onAuthPageShown}) {
    return _inFlight ??= _authenticate(onAuthPageShown).whenComplete(() {
      _inFlight = null;
    });
  }

  Future<OneClickLoginResult> _authenticate(
      void Function()? onAuthPageShown) async {
    final completer = Completer<OneClickLoginResult>();
    var pageShown = false;
    var timedOut = false;
    final subscription = _authPageShown.listen((_) {
      if (completer.isCompleted) return;
      pageShown = true;
      onAuthPageShown?.call();
    });
    final timer = Timer(timeout, () {
      if (pageShown || completer.isCompleted) return;
      timedOut = true;
      completer.complete(
        const OneClickLoginResult(OneClickLoginStatus.fallback),
      );
    });

    // 超时后忽略迟到的 token 和异常，避免重复登录或再次跳转。
    unawaited(Future<void>.sync(() async {
      try {
        final response = await _requestToken();
        if (!completer.isCompleted) completer.complete(_parse(response));
      } catch (_) {
        if (!completer.isCompleted) {
          completer.complete(
            const OneClickLoginResult(OneClickLoginStatus.fallback),
          );
        }
      }
    }));

    try {
      final result = await completer.future;
      if (timedOut) {
        // 先关闭原生授权流程，避免迟到的授权页覆盖验证码页面。
        try {
          await _closeAuthPage().timeout(const Duration(seconds: 1));
        } catch (_) {
          // 原生通道不可用时仍允许使用验证码登录。
        }
      }
      return result;
    } finally {
      timer.cancel();
      await subscription.cancel();
    }
  }

  OneClickLoginResult _parse(String response) {
    final dynamic decoded = jsonDecode(response);
    if (decoded is! Map) throw const FormatException('Invalid auth response');
    final code = '${decoded['code']}';
    if (code == AuthLoginCode.userCancel ||
        code == AuthLoginCode.userCancelByBtn ||
        code == AuthLoginCode.userCancelByKey) {
      return const OneClickLoginResult(OneClickLoginStatus.cancelled);
    }
    if (code == AuthLoginCode.getTokenSuccess) {
      final dynamic rawData = decoded['data'];
      final dynamic data = rawData is String ? jsonDecode(rawData) : rawData;
      final dynamic token = data is Map ? data['token'] : null;
      if (token is String && token.trim().isNotEmpty) {
        return OneClickLoginResult(OneClickLoginStatus.success, token: token);
      }
    }
    return const OneClickLoginResult(OneClickLoginStatus.fallback);
  }
}
