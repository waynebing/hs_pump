import 'dart:async';
import 'dart:math' as math;

import 'package:ecare_health_flutter/logcat/log_util.dart';

/// Libre2 直连重连调度：区分 GATT 257（连接未建立）与正常断连，避免毫秒级重连风暴。
class Libre2ReconnectScheduler {
  Libre2ReconnectScheduler({this.tag = 'Libre2Reconnect'});

  static const int gattConnectFailStatus = 257;

  /// GATT 释放后的最短防抖，避免立刻再次 connectGatt。
  static const Duration gattReleaseDebounce = Duration(milliseconds: 400);

  /// 正常断连后两次直连尝试的最小间隔（贴近约 2 分钟广播周期）。
  static const Duration normalReconnectMinInterval = Duration(seconds: 100);

  static const Duration gatt257BaseCooldown = Duration(seconds: 3);
  static const Duration gatt257MaxCooldown = Duration(seconds: 15);

  final String tag;

  Timer? _timer;
  int _consecutive257 = 0;
  DateTime? _lastConnectAttemptAt;
  bool _connectInFlight = false;

  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  void reset() {
    cancel();
    _consecutive257 = 0;
    _lastConnectAttemptAt = null;
    _connectInFlight = false;
  }

  /// 连接成功时重置 257 连续失败计数。
  void onConnected() {
    _consecutive257 = 0;
  }

  /// 根据 [gattStatus] 调度下一次直连；[onReconnect] 内应调用 `BleChannel.connectBle`。
  void scheduleReconnect({
    required int? gattStatus,
    required Future<void> Function() onReconnect,
  }) {
    cancel();

    final Duration delay = _delayFor(gattStatus);
    LogUtil().logD(
      tag: tag,
      msg:
          'schedule Libre2 reconnect in ${delay.inMilliseconds}ms '
          '(gattStatus=$gattStatus, consecutive257=$_consecutive257)',
    );

    _timer = Timer(delay, () {
      unawaited(_runReconnect(onReconnect));
    });
  }

  Duration _delayFor(int? gattStatus) {
    if (gattStatus == gattConnectFailStatus) {
      _consecutive257++;
      final int seconds = math.min(
        gatt257BaseCooldown.inSeconds + (_consecutive257 - 1) * 2,
        gatt257MaxCooldown.inSeconds,
      );
      return Duration(seconds: seconds);
    }

    _consecutive257 = 0;
    final DateTime now = DateTime.now();
    if (_lastConnectAttemptAt != null) {
      final Duration elapsed = now.difference(_lastConnectAttemptAt!);
      if (elapsed < normalReconnectMinInterval) {
        return normalReconnectMinInterval - elapsed;
      }
    }
    return gattReleaseDebounce;
  }

  Future<void> _runReconnect(Future<void> Function() onReconnect) async {
    if (_connectInFlight) {
      return;
    }
    _connectInFlight = true;
    _lastConnectAttemptAt = DateTime.now();
    try {
      await onReconnect();
    } finally {
      _connectInFlight = false;
    }
  }
}
