import 'dart:convert';

import 'package:ecare_health_flutter/pump/patch/application/patch_pump_service.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_basal_template_store.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_bolus_preset_store.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/patch/presentation/patch_pump_view_model.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_basal_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_bolus_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_drawer.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_run_progress.dart';
import 'package:flutter/material.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_safety_page.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_query_results.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Service implements PatchPumpService {
  _Service(this.snapshot);
  @override
  final PatchPumpSnapshot snapshot;
  @override
  Stream<PatchPumpSnapshot> get snapshots => const Stream.empty();
  @override
  Future<PatchPumpOperationResult<PatchPumpLocalInfusionRecords>>
      queryInfusionHistory(
              {required DateTime start, required DateTime end}) async =>
          const PatchPumpOperationResult.success(PatchPumpLocalInfusionRecords(
              basalRecords: [], bolusRecords: []));
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: child),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  const inserted = PatchPumpSnapshot(
      sn: '65FRD9508FQ1W',
      filled: true,
      lifecycleStage: PatchPumpLifecycleStage.inserted,
      connectionState: PatchPumpConnectionState.ready);

  for (final width in [320.0, 375.0, 414.0]) {
    for (final basal in [true, false]) {
      testWidgets('${basal ? '基础率' : '大剂量'} $width 无溢出且没有删除按钮', (tester) async {
        tester.view.physicalSize = Size(width, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final model = PatchPumpViewModel(service: _Service(inserted));
        addTearDown(model.dispose);
        await tester.pumpWidget(_app(basal
            ? PatchPumpBasalPage(viewModel: model)
            : PatchPumpBolusPage(viewModel: model)));
        await tester.pumpAndSettle();
        expect(find.text('删除'), findsNothing);
        expect(find.text('保存'), findsOneWidget);
        expect(find.text('开始输注'), findsOneWidget);
        expect(find.textContaining('最大可设置'), findsOneWidget);
        expect(tester.takeException(), isNull);
        if (!basal) {
          await tester.tap(find.text('常规'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('双波').last);
          await tester.pumpAndSettle();
          await tester.drag(find.byType(ListView), const Offset(0, -280));
          await tester.pumpAndSettle();
          expect(find.text('时长 (小时)'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      });
    }
  }

  test('时间进度限制在 0 到 1，零时长不推测剂量', () {
    final start = DateTime(2026, 9, 3, 10);
    final end = start.add(const Duration(hours: 1));
    expect(
        patchPumpElapsedProgress(
            start, end, start.subtract(const Duration(seconds: 1))),
        0);
    expect(
        patchPumpElapsedProgress(
            start, end, start.add(const Duration(minutes: 30))),
        .5);
    expect(
        patchPumpElapsedProgress(
            start, end, end.add(const Duration(minutes: 1))),
        1);
    expect(patchPumpElapsedProgress(start, start, end), 0);
  });

  test('输注暂停不提示未连接泵，未连接仍提示', () {
    const paused = PatchPumpSnapshot(
      sn: '65FRD9508FQ1W',
      filled: true,
      lifecycleStage: PatchPumpLifecycleStage.paused,
      connectionState: PatchPumpConnectionState.ready,
    );
    expect(paused.canSendTherapy, isFalse);
    expect(paused.showTherapyDisconnectedHint, isFalse);

    const disconnected = PatchPumpSnapshot(
      sn: '65FRD9508FQ1W',
      filled: true,
      lifecycleStage: PatchPumpLifecycleStage.inserted,
      connectionState: PatchPumpConnectionState.disconnected,
    );
    expect(disconnected.showTherapyDisconnectedHint, isTrue);
  });

  testWidgets('输注进度显示时间、取消入口并在移除时释放计时器', (tester) async {
    final start = DateTime.now().subtract(const Duration(minutes: 10));
    final model = PatchPumpViewModel(
        service: _Service(inserted.copyWith(
      lifecycleStage: PatchPumpLifecycleStage.infusing,
      activeBolus: PatchPumpActiveBolus(
          mode: PatchPumpBolusMode.square,
          doseX100: 500,
          durationMin: 30,
          startedAt: start),
    )));
    addTearDown(model.dispose);
    await tester.pumpWidget(_app(PatchPumpBolusPage(viewModel: model)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('取消输注'), findsOneWidget);
    expect(find.byType(PatchPumpRunProgress), findsOneWidget);
    expect(find.textContaining('约 '), findsOneWidget);
    expect(find.text('开始输注'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('输注暂停时基础率与大剂量页不显示未连接泵提示', (tester) async {
    tester.view.physicalSize = const Size(375, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const paused = PatchPumpSnapshot(
      sn: '65FRD9508FQ1W',
      filled: true,
      lifecycleStage: PatchPumpLifecycleStage.paused,
      connectionState: PatchPumpConnectionState.ready,
    );
    for (final basal in [true, false]) {
      final model = PatchPumpViewModel(service: _Service(paused));
      addTearDown(model.dispose);
      await tester.pumpWidget(_app(basal
          ? PatchPumpBasalPage(viewModel: model)
          : PatchPumpBolusPage(viewModel: model)));
      await tester.pumpAndSettle();
      expect(find.text('* 未连接泵，仅支持编辑模板'), findsNothing);
      expect(find.text('开始输注'), findsNothing);
      expect(find.text('保存'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('未连接时基础率页仍显示未连接泵提示', (tester) async {
    tester.view.physicalSize = const Size(375, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const disconnected = PatchPumpSnapshot(
      sn: '65FRD9508FQ1W',
      filled: true,
      lifecycleStage: PatchPumpLifecycleStage.inserted,
      connectionState: PatchPumpConnectionState.disconnected,
    );
    final model = PatchPumpViewModel(service: _Service(disconnected));
    addTearDown(model.dispose);
    await tester.pumpWidget(_app(PatchPumpBasalPage(viewModel: model)));
    await tester.pumpAndSettle();
    expect(find.text('* 未连接泵，仅支持编辑模板'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('抽屉从左侧滑入，遮罩不跟随平移', (tester) async {
    await tester.pumpWidget(_app(Builder(
        builder: (context) => Scaffold(
              body: TextButton(
                  onPressed: () => showPatchPumpAppDrawer(
                      context: context,
                      snapshot: inserted,
                      onNewWear: () {},
                      onEndWear: () {},
                      onSafety: () {}),
                  child: const Text('菜单')),
            ))));
    await tester.tap(find.text('菜单'));
    await tester.pump();
    final panel = find.text('参数设置');
    final startX = tester.getTopLeft(panel).dx;
    await tester.pump(const Duration(milliseconds: 100));
    final midX = tester.getTopLeft(panel).dx;
    await tester.pumpAndSettle();
    expect(startX, lessThan(midX));
    expect(midX, lessThan(tester.getTopLeft(panel).dx));
    expect(tester.takeException(), isNull);
  });
  testWidgets('已植入空图谱保留标题、记录入口及四档时间筛选', (tester) async {
    tester.view.physicalSize = const Size(375, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(
        Scaffold(body: PatchPumpTrendCard(snapshot: inserted, onMore: () {}))));
    await tester.pumpAndSettle();
    expect(find.text('胰岛素与血糖图谱'), findsOneWidget);
    expect(find.text('输注记录'), findsOneWidget);
    expect(find.text('暂无数据'), findsOneWidget);
    for (final hour in [3, 6, 12, 24]) {
      await tester.tap(find.text('$hour小时'));
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('安全参数单位低于数值中心', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final model = PatchPumpViewModel(service: _Service(inserted));
    addTearDown(model.dispose);
    await tester.pumpWidget(_app(PatchPumpSafetyPage(viewModel: model)));
    await tester.pumpAndSettle();
    final unit = find.text('U').first;
    final number = find.text('10.0').first;
    expect(tester.getCenter(unit).dy, greaterThan(tester.getCenter(number).dy));
    expect(tester.takeException(), isNull);
  });
  testWidgets('临时基础率设置页及数据页展示同一时间进度', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final start = DateTime.now().subtract(const Duration(minutes: 10));
    final profile = PatchPumpBasalProfile([
      PatchPumpBasalSegment(
          sequence: 1, startSecond: 0, endSecond: 86400, rateX100: 120)
    ]);
    final snapshot = inserted.copyWith(
        lifecycleStage: PatchPumpLifecycleStage.infusing,
        appliedBasalProfile: profile,
        activeTempBasal: PatchPumpActiveTempBasal(
            kind: PatchPumpTempBasalKind.absolute,
            percentDelta: 0,
            rateX100: 120,
            durationMinutes: 60,
            startedAt: start,
            standardProfile: profile,
            appliedProfile: profile));
    final model = PatchPumpViewModel(service: _Service(snapshot));
    addTearDown(model.dispose);
    await tester.pumpWidget(_app(PatchPumpBasalPage(viewModel: model)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('取消输注'), findsOneWidget);
    expect(find.byType(PatchPumpRunProgress), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(
        _app(Scaffold(body: PatchPumpTherapyStats(snapshot: snapshot))));
    await tester.pump();
    expect(find.text('临时基础率'), findsOneWidget);
    expect(find.byType(PatchPumpRunProgress), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('安全参数关闭时基础率页不显示临时基础率入口', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'patch_pump.safety.temp_basal_enabled': false,
    });
    final snapshot = inserted.copyWith(
      lifecycleStage: PatchPumpLifecycleStage.infusing,
    );
    final model = PatchPumpViewModel(service: _Service(snapshot));
    addTearDown(model.dispose);
    await tester.pumpWidget(_app(PatchPumpBasalPage(viewModel: model)));
    await tester.pumpAndSettle();
    expect(find.text('临时基础率'), findsNothing);
  });

  testWidgets('安全参数打开且输注中可进入临时基础率页', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'patch_pump.safety.temp_basal_enabled': true,
    });
    final snapshot = inserted.copyWith(
      lifecycleStage: PatchPumpLifecycleStage.infusing,
    );
    final model = PatchPumpViewModel(service: _Service(snapshot));
    addTearDown(model.dispose);
    await tester.pumpWidget(_app(PatchPumpBasalPage(viewModel: model)));
    await tester.pumpAndSettle();
    expect(find.text('临时基础率'), findsOneWidget);
    await tester.tap(find.text('临时基础率'));
    await tester.pumpAndSettle();
    expect(find.text('设置临时基础率'), findsOneWidget);
    expect(find.text('开始输注临时基础率'), findsOneWidget);
    expect(find.text('按百分比'), findsOneWidget);
    expect(find.text('持续时长（小时）'), findsOneWidget);
  });

  testWidgets('数据页临时基础率点击会跳转基础率设置', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final start = DateTime.now().subtract(const Duration(minutes: 10));
    final profile = PatchPumpBasalProfile([
      PatchPumpBasalSegment(
          sequence: 1, startSecond: 0, endSecond: 86400, rateX100: 120)
    ]);
    final snapshot = inserted.copyWith(
        lifecycleStage: PatchPumpLifecycleStage.infusing,
        appliedBasalProfile: profile,
        activeTempBasal: PatchPumpActiveTempBasal(
            kind: PatchPumpTempBasalKind.absolute,
            percentDelta: 0,
            rateX100: 120,
            durationMinutes: 60,
            startedAt: start,
            standardProfile: profile,
            appliedProfile: profile));
    var opened = false;
    await tester.pumpWidget(_app(Scaffold(
        body: PatchPumpTherapyStats(
            snapshot: snapshot, onBasalTap: () => opened = true))));
    await tester.pump();
    await tester.tap(find.text('临时基础率'));
    await tester.pump();
    expect(opened, isTrue);
  });

  test('默认基础率模板不可删，下一个名称按模式序号递增', () {
    expect(patchPumpIsDefaultBasalTemplate(name: '模式1', locked: false), isTrue);
    expect(patchPumpIsDefaultBasalTemplate(name: '工作日', locked: true), isTrue);
    expect(
      patchPumpIsDefaultBasalTemplate(name: '工作日', locked: false),
      isFalse,
    );
    expect(
      patchPumpNextBasalTemplateName(['模式1', '模式2', '模式3']),
      '模式4',
    );
  });

  test('临时大剂量名称从临时开始并补齐缺失序号', () {
    expect(patchPumpNextTempBolusName(['早餐', '中餐', '晚餐']), '临时');
    expect(
      patchPumpNextTempBolusName(['早餐', '中餐', '晚餐', '临时']),
      '临时1',
    );
    expect(
      patchPumpNextTempBolusName(['临时', '临时2']),
      '临时1',
    );
  });

  testWidgets('临时大剂量每行四项、支持删除且底栏不溢出', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final model = PatchPumpViewModel(service: _Service(inserted));
    addTearDown(model.dispose);

    await tester.pumpWidget(_app(PatchPumpBolusPage(viewModel: model)));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('+'));
      await tester.pumpAndSettle();
    }

    Finder chip(String label) => find.descendant(
          of: find.byType(PatchPumpSchemeChip),
          matching: find.text(label),
        );

    expect(chip('临时'), findsOneWidget);
    expect(chip('临时1'), findsOneWidget);
    expect(chip('临时2'), findsOneWidget);
    expect(find.text('+'), findsNothing);
    final firstRowTop = tester.getTopLeft(chip('早餐')).dy;
    expect(tester.getTopLeft(chip('临时')).dy, closeTo(firstRowTop, 1));
    expect(tester.getTopLeft(chip('临时1')).dy, greaterThan(firstRowTop));
    expect(
      tester.getTopLeft(chip('临时2')).dy,
      closeTo(tester.getTopLeft(chip('临时1')).dy, 1),
    );
    expect(find.text('删除'), findsOneWidget);
    final dispatchText = tester.widget<Text>(find.text('开始输注'));
    expect(dispatchText.maxLines, 1);
    expect(dispatchText.softWrap, isFalse);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.byType(PatchPumpCenterDialog), findsOneWidget);
    expect(find.text('确认删除配置'), findsOneWidget);
    expect(find.text('确认删除「临时2」？删除后无法恢复。'), findsOneWidget);
    await tester.tap(find.text('确认删除'));
    await tester.pumpAndSettle();
    expect(find.text('临时2'), findsNothing);
    expect(find.text('+'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('输注中且蓝牙已连接时，已下发模板显示输注中', () {
    final profile = PatchPumpBasalTemplateStore.profileForMode(1);
    final other = PatchPumpBasalTemplateStore.profileForMode(3);
    final snapshot = inserted.copyWith(
      lifecycleStage: PatchPumpLifecycleStage.infusing,
      appliedBasalProfile: profile,
    );
    expect(
      patchPumpShowsBasalTemplateInfusing(
        snapshot: snapshot,
        templateProfile: profile,
      ),
      isTrue,
    );
    expect(
      patchPumpShowsBasalTemplateInfusing(
        snapshot: snapshot.copyWith(
          connectionState: PatchPumpConnectionState.disconnected,
        ),
        templateProfile: profile,
      ),
      isFalse,
    );
    expect(
      patchPumpShowsBasalTemplateInfusing(
        snapshot: snapshot,
        templateProfile: other,
        templateIndex: 0,
        infusingIndex: 0,
      ),
      isTrue,
    );
    expect(
      patchPumpShowsBasalTemplateInfusing(
        snapshot: snapshot,
        templateProfile: other,
        templateIndex: 1,
        infusingIndex: 0,
      ),
      isFalse,
    );
  });

  testWidgets('基础率页按原型用下拉选择模板，自定义模板显示删除', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final profile = PatchPumpBasalTemplateStore.profileForMode(1);
    SharedPreferences.setMockInitialValues({
      'patch_pump.basal_templates.v1': jsonEncode({
        'activeIndex': 1,
        'templates': [
          {
            'name': '模式1',
            'segmentCount': 1,
            'locked': true,
            'profile': profile.toJson(),
          },
          {
            'name': '工作日',
            'segmentCount': 1,
            'locked': false,
            'profile': profile.toJson(),
          },
        ],
      }),
    });
    final model = PatchPumpViewModel(service: _Service(inserted));
    addTearDown(model.dispose);
    await tester.pumpWidget(_app(PatchPumpBasalPage(viewModel: model)));
    await tester.pumpAndSettle();
    expect(find.text('工作日'), findsOneWidget);
    expect(find.text('模式2'), findsNothing);
    expect(find.text('删除'), findsOneWidget);
    expect(find.text('（输注中）'), findsNothing);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.byType(PatchPumpCenterDialog), findsOneWidget);
    expect(find.text('确认删除配置'), findsOneWidget);
    expect(find.text('确认删除「工作日」？删除后无法恢复。'), findsOneWidget);
    final confirmButton = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, '确认删除'),
    );
    expect(
      confirmButton.style?.backgroundColor?.resolve({}),
      patchPumpHomeRed,
    );
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('工作日'));
    await tester.pumpAndSettle();
    expect(find.text('模式1'), findsOneWidget);
    await tester.tap(find.text('模式1').last);
    await tester.pumpAndSettle();
    expect(find.text('删除'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('输注中基础率设置当前模式显示输注中', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final profile = PatchPumpBasalTemplateStore.profileForMode(1);
    SharedPreferences.setMockInitialValues({
      'patch_pump.basal_templates.v1': jsonEncode({
        'activeIndex': 0,
        'infusingIndex': 0,
        'templates': [
          {
            'name': '模式1',
            'segmentCount': 1,
            'locked': true,
            'profile': profile.toJson(),
          },
        ],
      }),
    });
    final model = PatchPumpViewModel(
      service: _Service(inserted.copyWith(
        lifecycleStage: PatchPumpLifecycleStage.infusing,
        appliedBasalProfile: profile,
      )),
    );
    addTearDown(model.dispose);
    await tester.pumpWidget(_app(PatchPumpBasalPage(viewModel: model)));
    await tester.pumpAndSettle();
    expect(find.text('（输注中）'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('常规大剂量数据页显示正在输注，方波显示进度条', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final start = DateTime.now().subtract(const Duration(seconds: 10));
    final regular = inserted.copyWith(
      lifecycleStage: PatchPumpLifecycleStage.infusing,
      activeBolus: PatchPumpActiveBolus(
        mode: PatchPumpBolusMode.regular,
        doseX100: 500,
        durationMin: 0,
        startedAt: start,
      ),
    );
    await tester.pumpWidget(
        _app(Scaffold(body: PatchPumpTherapyStats(snapshot: regular))));
    await tester.pump();
    expect(find.text('正在输注'), findsOneWidget);
    expect(find.text('常规大剂量'), findsOneWidget);
    expect(find.byType(PatchPumpRunProgress), findsNothing);

    final square = regular.copyWith(
      activeBolus: PatchPumpActiveBolus(
        mode: PatchPumpBolusMode.square,
        doseX100: 800,
        durationMin: 30,
        startedAt: DateTime.now().subtract(const Duration(minutes: 5)),
      ),
    );
    await tester.pumpWidget(
        _app(Scaffold(body: PatchPumpTherapyStats(snapshot: square))));
    await tester.pump();
    expect(find.text('正在输注'), findsNothing);
    expect(find.text('方波大剂量'), findsOneWidget);
    expect(find.byType(PatchPumpRunProgress), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('蓝牙断开遮罩展示原型连接图', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(const SizedBox.expand(
      child: PatchPumpHomeBleDisconnectMask(),
    )));
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
    expect(
      find.bySemanticsLabel(PatchPumpHomeBleDisconnectMask.semanticLabel),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  test('标题栏与状态栏颜色跟页面背景一致', () {
    expect(patchPumpTitleBarBg, patchPumpHomeBg);
    expect(patchPumpHomeOverlayStyle.statusBarColor, patchPumpHomeBg);
  });
}
