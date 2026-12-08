import 'dart:async';
import 'dart:convert';

import 'package:ecare_health_flutter/channels/channel_name.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:flutter/services.dart';

class LogcatPlugin {
  static const MethodChannel _channel = MethodChannel('logcat_plugin');
  static const basicMessageChannel = BasicMessageChannel(ChannelName.LOG_INFO_CHANNEL, StringCodec());

  static Future init({
    required String rootDir,
  }) async {
    basicMessageChannel.setMessageHandler((String? info) async
    {
      Map logInfo = json.decode(info!);
      String tag = logInfo['tag'];
      String message = logInfo['message'];
      LogUtil().logE(tag: tag, msg: message);
      return '';
    });
    _channel.setMethodCallHandler((MethodCall call) async {
      print("setMethodCallHandler = ${call.method} ${call.arguments}");
      if(call.method == 'reportException') {
        LogUtil().logE(tag: 'reportException', msg: call.arguments.toString());
      }
      return '';
    });

    await _channel.invokeMethod('init', {
      'rootDir': rootDir,
    });
    return;
  }
}
