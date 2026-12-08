import 'package:ecare_health_flutter/channels/channel_name.dart';
import 'package:flutter/services.dart';

class NotificationChannel {
  final String TAG = 'NotificationChannel';

  static final NotificationChannel _singleton = NotificationChannel._init();
  late MethodChannel _methodChannel;

  factory NotificationChannel() {
    return _singleton;
  }

  NotificationChannel._init() {
    _methodChannel = MethodChannel(ChannelName.NOTIFICATION_CHANNEL);
  }

  Future<String> enableNotification() async {
    print('$TAG: invoke => start_notification');
    return await _methodChannel.invokeMethod('start_notification');
  }
}