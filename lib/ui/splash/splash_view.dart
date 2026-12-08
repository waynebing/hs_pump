import 'dart:io';

import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/utils/app_system_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'splash_logic.dart';
import 'splash_state.dart';

/// Splash 页面主体布局。
class SplashPageBody extends StatelessWidget {
  const SplashPageBody({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(height: 272.w),
        Image.asset(
          ImageConfig.iconSplashAi,
          width: 63.w,
          height: 50.w,
        ),
        SizedBox(height: 26.w),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              ImageConfig.iconAi,
              width: 24.w,
              height: 18.w,
            ),
            SizedBox(width: 3.w),
            Text(
              '健康行 ，一路伴你行',
              style: TextStyle(
                color: COLOR_PRIMARY,
                fontSize: CommonTextStyles.TEXT_SIZE_20,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ],
        ),
        SizedBox(height: 6.w),
        Text(
          'Better Care    Better Health',
          style: TextStyle(
            color: COLOR_666666,
            fontSize: CommonTextStyles.TEXT_SIZE_14,
          ),
        ),
      ],
    );
  }
}

class SplashPage extends StatefulWidget {
  SplashPage({
    Key? key,
  }) : super(key: key);

  @override
  _SplashPageState createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  final SplashLogic logic = Get.put(SplashLogic());
  final SplashState state = Get.find<SplashLogic>().state;

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) {
      AppSystemUi.applySplash();
    } else {
      AppSystemUi.applyLightContent();
    }
  }

  @override
  Widget build(BuildContext context) {
    logic.setContext(context);
    return const Scaffold(
      backgroundColor: Colors.white,
      body: Center(child: SplashPageBody()),
    );
  }
}
