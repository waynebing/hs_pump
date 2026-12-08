import 'package:ecare_health_flutter/appconfig.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/exception_utils.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/main_setting.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';

Future<void> main() async {
  AppConfig.env = Env.EAGLENOS;
  WidgetsFlutterBinding.ensureInitialized();

  ExceptionUtils.postException(
    callback: () => SystemChrome.setPreferredOrientations(
        [DeviceOrientation.portraitUp]) //强制竖屏
        .then((_) {
      runApp(MyApp());
      configLoading();
    }),
  );
}

void configLoading() {
  EasyLoading.instance
    ..indicatorType = EasyLoadingIndicatorType.fadingCircle // 加载类型
    ..loadingStyle = EasyLoadingStyle.custom // 加载样式
    ..backgroundColor = COLOR_FEFEFE
    ..indicatorColor = COLOR_333333
    ..textColor = COLOR_333333
    ..maskType = EasyLoadingMaskType.black // 遮罩
    ..userInteractions = true // 使用单例模式
    ..dismissOnTap = false;
}
