import 'package:ecare_health_flutter/pump/patch/data/patch_pump_safety_feature_store.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_drawer.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_firmware_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_proto_icons.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_safety_code_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: child),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('空固件文案为 --', () {
    expect(patchPumpDrawerFirmwareText(null), '--');
    expect(patchPumpDrawerFirmwareText('  '), '--');
    expect(patchPumpDrawerFirmwareText('v1.0.0_260101/A1'), 'v1.0.0_260101/A1');
  });

  test('蓝牙已连接才展示抽屉安全码和固件', () {
    const connected = PatchPumpSnapshot(
      sn: 'HS260412345',
      connectionState: PatchPumpConnectionState.ready,
    );
    const unbound = PatchPumpSnapshot();
    expect(patchPumpShowsDrawerDeviceExtras(connected), isTrue);
    expect(patchPumpShowsDrawerDeviceExtras(unbound), isFalse);
  });

  testWidgets('已连接抽屉展示安全码与泵固件版本', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(PatchPumpAppDrawer(
      snapshot: const PatchPumpSnapshot(
        sn: 'HS260412345',
        connectionState: PatchPumpConnectionState.ready,
        firmwareVersion: 'V2.3.1',
      ),
      onDismiss: () {},
      onNewWear: () {},
      onEndWear: () {},
      onSafety: () {},
    )));
    await tester.pumpAndSettle();
    expect(find.text('安全码'), findsOneWidget);
    expect(find.text('泵固件版本'), findsOneWidget);
    expect(find.text('V2.3.1'), findsOneWidget);
    expect(find.text('固件版本'), findsNothing);
  });

  testWidgets('未连接抽屉不展示安全码和固件', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(const PatchPumpAppDrawer(
      snapshot: PatchPumpSnapshot(),
      onDismiss: _noop,
      onNewWear: _noop,
      onEndWear: _noop,
      onSafety: _noop,
    )));
    await tester.pumpAndSettle();
    expect(find.text('安全码'), findsNothing);
    expect(find.text('泵固件版本'), findsNothing);
  });

  testWidgets('安全码页默认掩码，点眼睛后显示 1234', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(const PatchPumpSafetyCodePage()));
    await tester.pumpAndSettle();
    expect(find.text('安全码'), findsWidgets);
    expect(find.text('泵安全码'), findsOneWidget);
    expect(find.text('*'), findsNWidgets(4));
    expect(find.text('1'), findsNothing);
    await tester.tap(find.byTooltip('显示安全码'));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('大剂量输注校验安全码'), findsOneWidget);
  });

  testWidgets('安全码数字与眼睛图标垂直对齐', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(const PatchPumpSafetyCodePage()));
    await tester.pumpAndSettle();
    final digit = tester.getRect(find.text('*').first);
    final eye = tester.getRect(find.byType(PatchPumpEyeIcon));
    // 原型眼睛相对含 padding 的整块垂直居中，会略高于文字盒子几何中心。
    expect(eye.center.dy, lessThanOrEqualTo(digit.center.dy + 0.5));
    expect((digit.center.dy - eye.center.dy).abs(), lessThan(4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('安全码页开关会写入本机', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(const PatchPumpSafetyCodePage()));
    await tester.pumpAndSettle();
    expect(await PatchPumpSafetyFeatureStore.isBolusPinEnabled(), isFalse);
    await tester.tap(find.text('大剂量输注校验安全码'));
    await tester.pumpAndSettle();
    expect(await PatchPumpSafetyFeatureStore.isBolusPinEnabled(), isTrue);
  });

  testWidgets('安全码弹窗输入正确后通过，错误则提示', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    late Future<bool> result;
    await tester.pumpWidget(_app(Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () {
            result = confirmPatchPumpSafetyCode(context);
          },
          child: const Text('open-pin'),
        ),
      ),
    )));
    await tester.tap(find.text('open-pin'));
    await tester.pumpAndSettle();
    expect(find.text('请输入安全码'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '0000');
    await tester.pump();
    expect(find.text('安全码错误，请重试'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byType(TextField), '1234');
    await tester.pumpAndSettle();
    expect(await result, isTrue);
  });

  testWidgets('固件版本页展示当前版本', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(const PatchPumpFirmwarePage(
      firmwareVersion: 'V2.3.1',
    )));
    await tester.pumpAndSettle();
    expect(find.text('泵固件版本'), findsOneWidget);
    expect(find.text('当前版本'), findsOneWidget);
    expect(find.text('V2.3.1'), findsOneWidget);
  });
}

void _noop() {}
