import 'dart:async';

import 'package:flutter/material.dart';

class GlobalTimer {
  static final GlobalTimer _instance = GlobalTimer._internal();
  Timer? _timer;
  int countDownTime = 0;

  factory GlobalTimer() {
    return _instance;
  }

  GlobalTimer._internal();

  void startTimer({
    required int totalSeconds,
    required Function(int) action,
    required VoidCallback onFinish,
  }) {
    countDownTime = 0;
    _timer?.cancel(); // 取消之前的计时器（如果存在）
    _timer = Timer.periodic(Duration(seconds: 1), (timer) {
      countDownTime++;
      action(totalSeconds - countDownTime);
      // 计时器执行完成后释放资源
      if(countDownTime >= totalSeconds)
      {
        onFinish();
        countDownTime = 0;
        _timer?.cancel();
        _timer = null;
      }
    });
  }

  void pauseTimer() {
    if (_timer?.isActive ?? false) {
      _timer?.cancel();
    }
  }

  void resumeTimer({
    required int totalSeconds,
    required Function(int) action,
    required VoidCallback onFinish,
  }) {
    pauseTimer(); // 先暂停计时器
    startTimer(totalSeconds: totalSeconds, action: action,onFinish: onFinish); // 重新开始计时器
  }

  void stopTimer() {
    countDownTime = 0;
    _timer?.cancel();
    _timer = null;
  }

  bool isTimerActive() {
    return _timer?.isActive ?? false;
  }
}
