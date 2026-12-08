import 'package:ecare_health_flutter/channels/channel_name.dart';
import 'package:flutter/services.dart';

//Android点击返回按钮, 回到桌面
class BackDesktopChannel {
  final String TAG = 'BackDesktopChannel';

  static final BackDesktopChannel _singleton = BackDesktopChannel._init();
  late MethodChannel _methodChannel;

  factory BackDesktopChannel() {
    return _singleton;
  }

  BackDesktopChannel._init() {
    _methodChannel = MethodChannel(ChannelName.BACK_DESKTOP_CHANNEL);
  }

  Future<bool> backToDesktop() async {
    print('$TAG: invoke => backToDesktop');
    return await _methodChannel.invokeMethod('backToDesktop');
  }
}