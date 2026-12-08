import 'dart:async';

import 'package:flutter/material.dart';

/// 与短信验证码下发位数一致（登录页输入限制、iOS 一键填入去重用）。
const int kLoginSmsCodeDigits = 4;

class CodeLoginState {
  CodeLoginState() {
    ///Initialize variables
  }

  late TextEditingController phoneController;
  late TextEditingController codeController;
  FocusNode codeFocusNode = FocusNode();

  //获取验证码时间
  int countdownNum = 60;
  //计时器
  Timer? countdownTimer;
  //是否可以登录
  bool canLogin = false;
  ///是否能获取验证码
  bool canGetVerCode = false;
  //是否同意隐私政策和服务协议
  bool agreement = false;
  //获取验证码按钮是否可点击
  bool buttonEnabled = true;
}
