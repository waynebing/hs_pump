import 'dart:async';

import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/common_widget/loading_dialog.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'privacy_policy_logic.dart';
import 'privacy_policy_state.dart';

class PrivacyPolicyPage extends StatefulWidget {
  const PrivacyPolicyPage({super.key});

  @override
  PrivacyPolicyPageState createState() => PrivacyPolicyPageState();
}

class PrivacyPolicyPageState extends State<PrivacyPolicyPage> {
  final PrivacyPolicyLogic logic = Get.put(PrivacyPolicyLogic());
  final PrivacyPolicyState state = Get.find<PrivacyPolicyLogic>().state;
  late final WebViewController _controller;

  Timer? countdownTimer;
  int countdownNum = 1;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int progress) {},
          onPageStarted: (String url) {
            _showProgress('正在加载页面，请稍等...');
            startTimer();
          },
          onPageFinished: (String url) {
          },
          onHttpError: (HttpResponseError error) {},
          onWebResourceError: (WebResourceError error) {},
          onNavigationRequest: (NavigationRequest request) {
            return NavigationDecision.navigate;
          },
        ),
      )
      ..enableZoom(false)
      ..loadFlutterAsset('assets/privacyPolicy.html');
  }

  @override
  Widget build(BuildContext context) {
    return CommonCustomScaffold(
      context: context,
      title: '隐私政策',
      navBackgroundColor: Colors.white,
      titleColor: COLOR_242424,
      leftImage: Image.asset(
        ImageConfig.pageBack,
        height: 18.w,
        width: 18.w,
      ),
      leftImageColor: COLOR_242424,
      pageBackgroundColor: Colors.white,
      body: WebViewWidget(controller: _controller),
    );
  }

  @override
  void dispose() {
    resetTimer();
    super.dispose();
  }

  void startTimer() {
    countdownTimer ??= Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (countdownNum > 1) {
        countdownNum--;
      } else {
        _dismissProgress();
        resetTimer();
      }
    });
  }

  void resetTimer() {
    countdownNum = 60;
    countdownTimer?.cancel();
    countdownTimer = null;
  }

  _showProgress(String content){
    LoadingDialogUtil.instance.showLoading(content,true);
  }

  _dismissProgress(){
    LoadingDialogUtil.instance.hideLoading();
  }

}
