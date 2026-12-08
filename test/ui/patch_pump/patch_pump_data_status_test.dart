import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final cases = {
    PatchPumpProtocolConstants.eventBatteryDepleted: '电量耗尽',
    PatchPumpProtocolConstants.eventReservoirEmpty: '药量耗尽',
    PatchPumpProtocolConstants.eventDeviceChipAbnormal: '设备异常',
    PatchPumpProtocolConstants.eventDriveCumulativeAbnormal: '管路堵塞',
    PatchPumpProtocolConstants.eventDriveDoseOutOfRange: '管路堵塞',
  };
  for (final entry in cases.entries) {
    test('${entry.key} 输注中胶囊只展示报警名并闪烁', () {
      final snapshot = PatchPumpSnapshot(
        sn: '65FRD9508FQ1W',
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.infusing,
        activeAlarms: [
          PatchPumpAlarm(
            code: entry.key,
            name: '',
            severity: PatchPumpAlarmSeverity.critical,
            occurredAt: DateTime(2026, 9, 3),
          ),
        ],
      );
      final chip = patchPumpHomeDeviceChip(snapshot);
      expect(chip?.label, entry.value);
      expect(chip?.kind, PatchPumpHomeDeviceChipKind.danger);
      expect(patchPumpHomeDeviceChipClickable(snapshot), isFalse);
      expect(patchPumpShouldOpenStoppedAlert(snapshot), isFalse);
    });

    test('${entry.key} 已停止展示「报警名，已停止输注」并闪烁', () {
      final snapshot = PatchPumpSnapshot(
        sn: '65FRD9508FQ1W',
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.stopped,
        activeAlarms: [
          PatchPumpAlarm(
            code: entry.key,
            name: '',
            severity: PatchPumpAlarmSeverity.critical,
            occurredAt: DateTime(2026, 9, 3),
          ),
        ],
      );
      final chip = patchPumpHomeDeviceChip(snapshot);
      expect(chip?.label, '${entry.value}，已停止输注');
      expect(chip?.kind, PatchPumpHomeDeviceChipKind.danger);
      expect(patchPumpHomeDeviceChipClickable(snapshot), isTrue);
      expect(patchPumpShowsHomeStopErrorBanner(snapshot), isFalse);
    });
  }

  for (final width in [320.0, 375.0, 414.0]) {
    for (final stage in [
      PatchPumpLifecycleStage.inserted,
      PatchPumpLifecycleStage.infusing,
      PatchPumpLifecycleStage.stopped,
    ]) {
      testWidgets('$width $stage 两组数据在父卡片内垂直居中', (tester) async {
        tester.view.physicalSize = Size(width, 812);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => MaterialApp(
            home: Scaffold(
              body: PatchPumpTherapyStats(
                snapshot: PatchPumpSnapshot(
                  sn: '65FRD9508FQ1W',
                  connectionState: PatchPumpConnectionState.ready,
                  lifecycleStage: stage,
                ),
              ),
            ),
          ),
        ));
        final card = find.byType(PatchPumpTherapyStats);
        for (final label in ['标准基础率', '最近大剂量']) {
          final content = find
              .ancestor(of: find.text(label), matching: find.byType(Column))
              .first;
          expect(tester.getCenter(content).dy,
              closeTo(tester.getCenter(card).dy, 2));
          expect(
            tester.getSize(card).height,
            greaterThanOrEqualTo(
                patchPumpHomeTherapyStatMinHeight * width / 375 - 0.5),
          );
        }
        expect(tester.getSize(card).height, lessThan(180));
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final width in [320.0, 375.0]) {
    testWidgets('$width 蓝牙卡药量电量同一行且右侧贴边', (tester) async {
      tester.view.physicalSize = Size(width, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: PatchPumpHomeDeviceCard(
              snapshot: PatchPumpSnapshot(
                sn: '65FRD9508FQ1W',
                connectionState: PatchPumpConnectionState.ready,
                lifecycleStage: PatchPumpLifecycleStage.infusing,
                batteryPercent: 50,
                reservoirX100: 12000,
              ),
            ),
          ),
        ),
      ));
      final med = tester.getRect(find.textContaining('剩余药量'));
      final bat = tester.getRect(find.textContaining('电量'));
      expect(med.center.dy, closeTo(bat.center.dy, 0.5));
      expect(med.bottom, lessThanOrEqualTo(bat.top + bat.height));
      final card = tester.getRect(find.byType(PatchPumpHomeDeviceCard));
      final chip = tester.getRect(find.text('正常'));
      final hPad = patchPumpHomeDeviceCardHPadding(width);
      expect(card.right - chip.right, lessThanOrEqualTo(hPad + 10));
      expect(card.right - chip.right, greaterThanOrEqualTo(hPad));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('数据页蓝牙卡下方不展示报警详情条', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final snapshot = PatchPumpSnapshot(
      sn: '65FRD9508FQ1W',
      connectionState: PatchPumpConnectionState.ready,
      lifecycleStage: PatchPumpLifecycleStage.infusing,
      batteryPercent: 50,
      reservoirX100: 0,
      activeAlarms: [
        PatchPumpAlarm(
          code: PatchPumpProtocolConstants.eventReservoirEmpty,
          name: 'reservoirEmpty',
          severity: PatchPumpAlarmSeverity.critical,
          occurredAt: DateTime(2026, 9, 3),
        ),
      ],
    );
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: PatchPumpHomeDeviceCard(snapshot: snapshot),
        ),
      ),
    ));
    expect(find.text('药量耗尽'), findsOneWidget);
    expect(find.textContaining('报警  '), findsNothing);
    expect(find.textContaining('请摘除或更换'), findsNothing);
    expect(patchPumpHomeEventBanners(snapshot), isEmpty);
    expect(tester.takeException(), isNull);
  });
}
