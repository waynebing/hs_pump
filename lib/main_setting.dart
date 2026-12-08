import 'dart:io';

import 'package:ecare_health_flutter/api/in_hospital_token_interceptor.dart';
import 'package:ecare_health_flutter/api/token_interceptor.dart';
import 'package:ecare_health_flutter/appconfig.dart';
import 'package:ecare_health_flutter/channels/nfc_channel.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/jpush/jpush_manager.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/ui/splash/splash_view.dart';
import 'package:ecare_health_flutter/utils/mqtt_manager.dart';
import 'package:ecare_health_flutter/utils/privacy_sdk_bootstrap.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get_navigation/src/root/get_material_app.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';

import 'base/getx_pages.dart';

class MyApp extends StatefulWidget {
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  bool _pluginsInitialized = false;

  @override
  void initState() {
    WidgetsBinding.instance.addObserver(this);
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_pluginsInitialized) {
        _pluginsInitialized = true;
        initPlugins();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      JPushManager().clearIosBadgeWhenAppResumed();
    }
    super.didChangeAppLifecycleState(state);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final RouteObserver<PageRoute> routeObserver = RouteObserver<PageRoute>();
    var themData = ThemeData(
      brightness: Brightness.light,
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: COLOR_PRIMARY,
        brightness: Brightness.light,
      ),
      visualDensity: VisualDensity.adaptivePlatformDensity,
      scaffoldBackgroundColor: COLOR_PAGE_BACKGROUND,
      appBarTheme: AppBarTheme(surfaceTintColor: COLOR_EAEDF4),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: COLOR_PRIMARY,
        selectionColor: Color(0x330066FF),
        selectionHandleColor: COLOR_PRIMARY,
      ),
      textTheme: TextTheme(
        headlineSmall: TextStyle(
          fontSize: 14.0,
          decorationColor: Color(0xff29353F),
          color: Color(0xff2A3250),
        ),
      ),
    );
    return ScreenUtilInit(
      designSize: const Size(375, 812),
      minTextAdapt: true,
      ensureScreenSize: true,
      builder: (context, child) => RefreshConfiguration(
      footerTriggerDistance: 10,
      dragSpeedRatio: 0.91,
      headerBuilder: () => MaterialClassicHeader(),
      footerBuilder: () => ClassicFooter(),
      springDescription:
          SpringDescription(stiffness: 800, damping: 20, mass: 2),
      child: GetMaterialApp(
        navigatorKey: AppConfig.navigatorKey,
        title: ConstantString.APP_NAME,
        home: SplashPage(),
        getPages: PageConfig.pages,
        theme: themData,
        navigatorObservers: [routeObserver],
        //本地化代理类
        localizationsDelegates: [
          RefreshLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        //支持的语言
        supportedLocales: [const Locale('zh', 'CH'), const Locale('en', 'US')],
        builder: EasyLoading.init(
          builder: (context, child) {
            final routedChild = child ??
                const ColoredBox(
                  color: Colors.white,
                  child: SizedBox.expand(),
                );
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.noScaling,
              ),
              child: GestureDetector(
                onTap: () {
                  hideKeyboard(context);
                },
                behavior: HitTestBehavior.deferToChild,
                child: routedChild,
              ),
            );
          },
        ),
      ),
    ),
    );
  }

  void hideKeyboard(BuildContext context) {
    var currentFocus = FocusScope.of(context);
    if (!currentFocus.hasPrimaryFocus && currentFocus.focusedChild != null) {
      FocusManager.instance.primaryFocus!.unfocus();
    }
  }

  void initPlugins() async {
    //初始化日志打印功能
    LogUtil().initLog();
    //初始化NFCChannel
    NfcChannel();
    //初始化网络参数
    await setupNet();
    //初始化数据库
    await DBUtil().initDB();
    // if (Platform.isIOS) {
    //   //初始化MQTT
    //   await _initMqtt();
    // }
    // 极光 / 一键登录：Android 须等隐私同意后再初始化（合规）
    await PrivacySdkBootstrap.initIfPrivacyAccepted(reason: 'appStart');
  }

  Future<void> _initMqtt() async {
    MqttManager().init(MqttConfig(
      server: AppConfig.mqttServer,
      port: AppConfig.mqttPort,
      clientId: 'ecare_${DateTime.now().millisecondsSinceEpoch}',
      username:
          AppConfig.mqttUsername.isNotEmpty ? AppConfig.mqttUsername : null,
      password:
          AppConfig.mqttPassword.isNotEmpty ? AppConfig.mqttPassword : null,
    ));
  }

  Future<void> setupNet() async {
    // 初始化所需网络请求
    await AppConfig.loadBaseUrlOverride();
    HttpManager().setBaseUrl(AppConfig.baseUrl);
    HttpManager().setInterceptors(TokenInterceptor());
    HttpManager()
        .setBaseUrl(AppConfig.aiBaseUrl, baseKey: HttpManager.baseAIDioKey);
    HttpManager().setInterceptors(AITokenInterceptor(),
        baseKey: HttpManager.baseAIDioKey);
    HttpManager().setBaseUrl(
      AppConfig.inHospitalBaseUrl,
      baseKey: HttpManager.baseInHospitalDioKey,
    );
    HttpManager().setInterceptors(
      InHospitalTokenInterceptor(),
      baseKey: HttpManager.baseInHospitalDioKey,
    );
  }
}
