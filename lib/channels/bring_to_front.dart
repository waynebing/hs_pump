
//Android 点击通知栏拉起应用
import 'package:ecare_health_flutter/channels/channel_name.dart';
import 'package:flutter/services.dart';

class BringToFrontChannel {
  final String TAG = 'BringToFrontChannel';

  static final BringToFrontChannel _singleton = BringToFrontChannel._init();
  late MethodChannel _methodChannel;

  factory BringToFrontChannel() {
    return _singleton;
  }

  BringToFrontChannel._init() {
    _methodChannel = MethodChannel(ChannelName.BRING_TO_FRONT_CHANNEL);
  }

  Future<bool> bringToFront() async {
    print('$TAG: invoke => bringToFront');
    return await _methodChannel.invokeMethod('bringToFront');
  }
}