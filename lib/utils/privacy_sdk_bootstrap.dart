import 'dart:io';

import 'package:ecare_health_flutter/channels/number_auth_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/jpush/jpush_manager.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:flutter/services.dart';

/// 隐私合规：同意隐私政策后再初始化会采集设备信息的第三方 SDK。
abstract final class PrivacySdkBootstrap {
  static const String _tag = 'PrivacySdkBootstrap';
  static const MethodChannel _nativeJPush =
      MethodChannel('com.hesi.care/privacy_sdk');

  static bool _started = false;

  /// 已同意则初始化；未同意则跳过。可重复调用（幂等）。
  static Future<void> initIfPrivacyAccepted({String reason = ''}) async {
    if (_started) {
      return;
    }
    if (Platform.isAndroid) {
      final String? accepted =
          await LocalStorage.get(LocalStorageKey.PRIVACY_ACCEPTED);
      if (accepted != 'true') {
        LogUtil().logI(
          tag: _tag,
          msg: 'skip SDK init, privacy not accepted reason=$reason',
        );
        return;
      }
    }
    await _startSdks(reason: reason);
  }

  /// 用户点击「同意并继续」后调用。
  static Future<void> initAfterUserAcceptedPrivacy() async {
    await LocalStorage.save(LocalStorageKey.PRIVACY_ACCEPTED, 'true');
    await _startSdks(reason: 'userAccepted');
  }

  static Future<void> _startSdks({required String reason}) async {
    if (_started) {
      return;
    }
    _started = true;
    LogUtil().logI(tag: _tag, msg: 'init privacy-sensitive SDKs reason=$reason');
    try {
      if (Platform.isAndroid) {
        await _nativeJPush.invokeMethod('initJPush');
      }
    } catch (e) {
      LogUtil().logW(tag: _tag, msg: 'native initJPush failed: $e');
    }
    await JPushManager().init();
    if (Platform.isAndroid || Platform.isIOS) {
      await NumberAuthChannel().preInitAuthSdk();
    }
  }
}
