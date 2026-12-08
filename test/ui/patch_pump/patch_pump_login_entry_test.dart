import 'dart:async';

import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/channels/channel_name.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_device_tab.dart';
import 'package:ecare_health_flutter/ui/mine/mine_logic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const channel = MethodChannel(ChannelName.NUMBER_AUTH_CHANNEL);
  late int requests;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Get.testMode = true;
    requests = 0;
    EasyLoading.instance.animationDuration = Duration.zero;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'get_login_token') {
        requests++;
        return '{"code":"700001"}';
      }
      return null;
    });
  });

  tearDown(() {
    EasyLoading.dismiss(animation: false);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    Get.reset();
  });

  Future<void> showMine(WidgetTester tester) async {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => GetMaterialApp(
        builder: EasyLoading.init(),
        initialRoute: '/profile',
        getPages: [
          GetPage(
            name: '/profile',
            page: () => Scaffold(
              body: PatchPumpMineTab(
                snapshot: const PatchPumpSnapshot(),
                onStartWear: () {},
                onEndWear: () {},
              ),
            ),
          ),
          GetPage(
            name: Routes.CODE_LOGIN_PAGE,
            page: () => const Scaffold(body: Text('短信验证码登录')),
          ),
        ],
      ),
    ));
    await tester.pumpAndSettle();
  }

  for (final tapAvatar in [false, true]) {
    testWidgets('贴敷泵我的页点击${tapAvatar ? '头像' : '点击登录'}进入共用登录流程', (tester) async {
      await showMine(tester);
      expect(find.text('点击登录'), findsOneWidget);
      expect(find.text('用户'), findsNothing);
      await tester.tap(
          tapAvatar ? find.byIcon(Icons.person_outline) : find.text('点击登录'));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(requests, 1);
      expect(Get.currentRoute, Routes.CODE_LOGIN_PAGE);
      expect(find.text('短信验证码登录'), findsOneWidget);
      expect(Get.isRegistered<MineLogic>(), isFalse);
      Get.back<void>();
      await tester.pumpAndSettle();
      expect(find.text('点击登录'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('重复点击账户区域只取号一次，取消后仍可再次点击', (tester) async {
    final result = Completer<String>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      requests++;
      return result.future;
    });
    await showMine(tester);
    await tester.tap(find.text('点击登录'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pump();
    expect(requests, 1);
    result.complete('{"code":"700000"}');
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, '/profile');
    expect(find.text('点击登录'), findsOneWidget);
    await tester.tap(find.text('点击登录'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(requests, 2);
    expect(tester.takeException(), isNull);
  });
}
