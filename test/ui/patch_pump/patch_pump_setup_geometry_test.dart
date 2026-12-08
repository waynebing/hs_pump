import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_drawer.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_home_setup.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_wear_flow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

Widget app(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
    );

void main() {
  for (final width in [320.0, 375.0, 414.0]) {
    for (final bound in [false, true]) {
      testWidgets('步骤间距遵循原型108px，绑定=$bound 宽=$width', (tester) async {
        tester.view.physicalSize = Size(width, 812);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var bindCalls = 0;
        var nextCalls = 0;
        final snapshot = PatchPumpSnapshot(
          sn: bound ? '65FRD9508FQ1W' : '',
          lifecycleStage: bound
              ? PatchPumpLifecycleStage.filled
              : PatchPumpLifecycleStage.disconnected,
          connectionState: bound
              ? PatchPumpConnectionState.ready
              : PatchPumpConnectionState.disconnected,
          filled: bound,
        );
        await tester.pumpWidget(app(SingleChildScrollView(
            child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16 * width / 375),
          child: PatchPumpHomeSetupCard(
              snapshot: snapshot,
              showingInsertPrep: false,
              busy: false,
              onBind: () => bindCalls++,
              onNext: () => nextCalls++,
              onCancel: () {},
              onStartInsert: () {}),
        ))));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final first = tester.getTopLeft(find.text('绑定设备'));
        final second = tester.getTopLeft(find.text('抽取注入胰岛素'));
        expect(second.dy - first.dy,
            greaterThanOrEqualTo(108 * width / 375 - 0.1));
        if (bound) {
          expect(find.text('已完成（ > 100U）'), findsOneWidget);
          expect(find.text('已灌药'), findsNothing);
          await tester.tap(find.text('下一步'));
          expect(nextCalls, 1);
        } else {
          await tester.tap(find.text('去绑定'));
          expect(bindCalls, 1);
          expect(nextCalls, 0);
          expect(find.text('已灌药'), findsNothing);
        }
      });
    }
    testWidgets('白色抽屉面板全高且滚动后保持贴边 宽=$width', (tester) async {
      tester.view.physicalSize = Size(width, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(app(PatchPumpAppDrawer(
        snapshot: const PatchPumpSnapshot(),
        onDismiss: () {},
        onNewWear: () {},
        onEndWear: () {},
        onSafety: () {},
      )));
      await tester.pumpAndSettle();
      final panel = find.byKey(const ValueKey('patch-pump-drawer-panel'));
      expect(panel, findsOneWidget);
      expect(tester.getRect(panel).top, 0);
      expect(tester.getRect(panel).bottom, 812);
      expect(tester.getRect(panel).left, 0);
      expect(
        tester.getRect(panel).width,
        closeTo(width * kPatchPumpDrawerWidthFactor, .1),
      );
      await tester.drag(
          find.byType(SingleChildScrollView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.getRect(panel).bottom, 812);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('从有顶栏和底栏的页面打开抽屉仍覆盖全屏', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(app(Builder(
        builder: (context) => Scaffold(
              appBar: AppBar(title: const Text('数据')),
              bottomNavigationBar:
                  const SizedBox(height: 60, child: Text('底部导航')),
              body: TextButton(
                  onPressed: () => showPatchPumpAppDrawer(
                      context: context,
                      snapshot: const PatchPumpSnapshot(),
                      onNewWear: () {},
                      onEndWear: () {},
                      onSafety: () {}),
                  child: const Text('菜单')),
            ))));
    await tester.tap(find.text('菜单'));
    await tester.pumpAndSettle();
    final panel = find.byKey(const ValueKey('patch-pump-drawer-panel'));
    expect(tester.getRect(panel).top, 0);
    expect(tester.getRect(panel).bottom, 812);
    await tester.tapAt(const Offset(350, 400));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('已灌药文案映射保留，抽屉按原型显示运行中且不触发回调', (tester) async {
    var calls = 0;
    await tester.pumpWidget(app(PatchPumpAppDrawer(
      snapshot: const PatchPumpSnapshot(
          sn: '65FRD9508FQ1W',
          filled: true,
          lifecycleStage: PatchPumpLifecycleStage.filled,
          connectionState: PatchPumpConnectionState.ready),
      onDismiss: () => calls++,
      onNewWear: () => calls++,
      onEndWear: () => calls++,
      onSafety: () => calls++,
    )));
    await tester.pumpAndSettle();
    expect(patchPumpHomeStatusLabel(PatchPumpLifecycleStage.filled), '已灌药');
    expect(find.text('运行中'), findsOneWidget);
    expect(calls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('泵固件版本与版本号同一行完整展示', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const firmware = 'v1.0.0_260101/A1';
    await tester.pumpWidget(app(PatchPumpAppDrawer(
      snapshot: const PatchPumpSnapshot(
        sn: '65FRD9508FQ1W',
        firmwareVersion: firmware,
        filled: true,
        lifecycleStage: PatchPumpLifecycleStage.infusing,
        connectionState: PatchPumpConnectionState.ready,
      ),
      onDismiss: () {},
      onNewWear: () {},
      onEndWear: () {},
      onSafety: () {},
    )));
    await tester.pumpAndSettle();
    final label = tester.getRect(find.text('泵固件版本'));
    final value = tester.getRect(find.text(firmware));
    expect(label.center.dy, closeTo(value.center.dy, 1));
    expect(value.width, greaterThan(0));
    expect(value.right, lessThanOrEqualTo(375 * kPatchPumpDrawerWidthFactor));
    expect(tester.takeException(), isNull);
  });

  testWidgets('01 未灌药时可点测试已灌药再进入下一步', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var nextCalls = 0;
    var filled = false;
    await tester.pumpWidget(app(StatefulBuilder(
      builder: (context, setState) => SingleChildScrollView(
        child: PatchPumpHomeSetupCard(
          snapshot: PatchPumpSnapshot(
            sn: 'HS260412345',
            lifecycleStage: PatchPumpLifecycleStage.awaitingFill,
            connectionState: PatchPumpConnectionState.ready,
            filled: filled,
          ),
          showingInsertPrep: false,
          busy: false,
          onBind: () {},
          onNext: () => nextCalls++,
          onCancel: () {},
          onStartInsert: () {},
          onMarkFilled: () => setState(() => filled = true),
        ),
      ),
    )));
    await tester.pumpAndSettle();
    expect(find.text('已灌药'), findsOneWidget);
    expect(find.text('未注入'), findsOneWidget);
    await tester.tap(find.text('下一步'));
    expect(nextCalls, 0);
    await tester.tap(find.text('已灌药'));
    await tester.pumpAndSettle();
    expect(find.text('已完成（ > 100U）'), findsOneWidget);
    expect(find.text('已灌药'), findsNothing);
    await tester.tap(find.text('下一步'));
    expect(nextCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('植入准备第5步展示部位图，无需确认佩戴即可开始植入', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var insertCalls = 0;
    await tester.pumpWidget(app(SingleChildScrollView(
      child: PatchPumpHomeSetupCard(
        snapshot: const PatchPumpSnapshot(
          sn: 'HS260412345',
          lifecycleStage: PatchPumpLifecycleStage.primed,
          connectionState: PatchPumpConnectionState.ready,
          filled: true,
        ),
        showingInsertPrep: true,
        busy: false,
        onBind: () {},
        onNext: () {},
        onCancel: () {},
        onStartInsert: () => insertCalls++,
      ),
    )));
    await tester.pumpAndSettle();
    expect(find.text('确认佩戴'), findsNothing);
    expect(
      find.image(const AssetImage(ImageConfig.patchPumpInsertSites)),
      findsOneWidget,
    );
    expect(find.text('开始植入'), findsOneWidget);
    await tester.ensureVisible(find.text('开始植入'));
    await tester.tap(find.text('开始植入'));
    expect(insertCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('开始植入先二次确认，取消不发植入指令', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var insertCalls = 0;
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => GetMaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () {
                showPatchPumpInsertProgress(
                  onInsert: () async {
                    insertCalls++;
                    return const PatchPumpOperationResult.success();
                  },
                );
              },
              child: const Text('go'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('泵已正确佩戴，确认开始植入'), findsOneWidget);
    expect(insertCalls, 0);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(insertCalls, 0);
    expect(find.text('泵已正确佩戴，确认开始植入'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
