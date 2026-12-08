import 'dart:async';
import 'dart:convert';

import 'package:ecare_health_flutter/channels/channel_name.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:flutter/services.dart';

class NumberAuthChannel {
  static const String _tag = 'NumberAuthChannel';

  static final NumberAuthChannel _singleton = NumberAuthChannel._init();
  static const basicMessageChannel =
      BasicMessageChannel(ChannelName.LOGIN_OPERATION_CHANNEL, StringCodec());
  late MethodChannel _methodChannel;
  final _authPageShown = StreamController<void>.broadcast(sync: true);

  Stream<void> get authPageShown => _authPageShown.stream;

  Future<void> closeAuthPage() async {
    await _methodChannel.invokeMethod<void>('quit_login_page');
  }

  factory NumberAuthChannel() {
    return _singleton;
  }

  NumberAuthChannel._init() {
    _methodChannel = MethodChannel(ChannelName.NUMBER_AUTH_CHANNEL);
    basicMessageChannel.setMessageHandler((String? result) async {
      try {
        Map responseData = json.decode(result ?? '');
        String code = responseData['code'];
        if (AuthLoginCode.openAuthorizationSuccess == code) {
          _authPageShown.add(null);
        }
      } catch (e) {
        LogUtil().logE(tag: _tag, msg: e.toString());
      }
      return '';
    });
  }

  Future<String> getLoginToken() async {
    final result = await _methodChannel.invokeMethod<String>('get_login_token');
    if (result == null) throw const FormatException('Empty auth response');
    return result;
  }

  /// APP启动时预初始化阿里云号码认证SDK，加速后续一键登录授权页弹起。
  Future<void> preInitAuthSdk() async {
    try {
      await _methodChannel.invokeMethod('init_auth_sdk');
    } catch (e) {
      LogUtil().logE(tag: _tag, msg: 'preInitAuthSdk failed: $e');
    }
  }
}
