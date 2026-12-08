import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_alarm_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_chart.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_home_action.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_pause_dialog.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatPatchPumpLastBolusTime', () {
    test('当天只显示时分', () {
      final now = DateTime(2026, 8, 31, 19, 20);
      final bolus = DateTime(2026, 8, 31, 8, 15);
      expect(formatPatchPumpLastBolusTime(bolus, now: now), '08:15');
    });

    test('非当天显示月日与时分', () {
      final now = DateTime(2026, 8, 31, 19, 20);
      final bolus = DateTime(2026, 8, 30, 18, 26);
      expect(formatPatchPumpLastBolusTime(bolus, now: now), '08-30 18:26');
    });

    test('空时间返回空字符串', () {
      expect(formatPatchPumpLastBolusTime(null), '');
    });
  });

  group('formatPatchPumpWearDuration', () {
    test('格式化为已佩戴整小时', () {
      final start = DateTime(2026, 8, 30, 6, 51);
      final now = DateTime(2026, 8, 31, 19, 20);
      expect(
        formatPatchPumpWearDuration(start, now: now),
        '已佩戴36小时',
      );
    });

    test('首页佩戴时长从植入成功时刻起算，不用绑定时刻', () {
      final snapshot = PatchPumpSnapshot(
        lifecycleStage: PatchPumpLifecycleStage.infusing,
        boundAt: DateTime(2026, 8, 30, 6, 0),
        insertedAt: DateTime(2026, 8, 30, 8, 0),
      );
      expect(
        patchPumpHomeWearDurationText(
          snapshot,
          now: DateTime(2026, 8, 30, 10, 15),
        ),
        '已佩戴2小时',
      );
    });

    test('未记录植入成功时刻时仍展示已佩戴0小时', () {
      const snapshot = PatchPumpSnapshot(
        lifecycleStage: PatchPumpLifecycleStage.inserted,
      );
      expect(patchPumpShowsHomeWearDuration(snapshot), isTrue);
      expect(patchPumpHomeWearDurationText(snapshot).startsWith('已佩戴'), isTrue);
    });
  });

  group('蓝牙连接后首页不再展示 0x20 事件条', () {
    PatchPumpAlarm alarm(
        int code, String name, PatchPumpAlarmSeverity severity) {
      return PatchPumpAlarm(
        code: code,
        name: name,
        severity: severity,
        occurredAt: DateTime(2026, 8, 31, 17, 23),
      );
    }

    test('连接成功后紧急/普通 0x20 都不在蓝牙卡下方出条', () {
      final snapshot = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.infusing,
        activeAlarms: [
          alarm(
            PatchPumpProtocolConstants.eventDeviceChipAbnormal,
            'deviceChipAbnormal',
            PatchPumpAlarmSeverity.critical,
          ),
          alarm(
            PatchPumpProtocolConstants.eventLowBatteryWarning,
            'lowBatteryWarning',
            PatchPumpAlarmSeverity.advisory,
          ),
        ],
      );
      expect(patchPumpShowsHomeEventBanner(snapshot), isFalse);
      expect(patchPumpHomeEventBanners(snapshot), isEmpty);
      expect(patchPumpHomeDeviceChip(snapshot)?.label, '设备异常');
    });

    test('佩戴准备阶段也不在蓝牙卡下方出条', () {
      final alarm = PatchPumpAlarm(
        code: PatchPumpProtocolConstants.eventLowBatteryWarning,
        name: 'lowBatteryWarning',
        severity: PatchPumpAlarmSeverity.advisory,
        occurredAt: DateTime(2026, 8, 31, 17, 23),
      );

      final primed = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.primed,
        sn: 'HS260412345',
        activeAlarms: [alarm],
      );
      expect(patchPumpHomeEventBanners(primed), isEmpty);
      expect(patchPumpShowsHomeSetup(primed), isTrue);
      expect(resolvePatchPumpHomeAction(primed).kind,
          PatchPumpHomeActionKind.hidden);

      final inserted = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.inserted,
        sn: 'HS260412345',
        activeAlarms: [alarm],
      );
      expect(patchPumpHomeEventBanners(inserted), isEmpty);
      expect(resolvePatchPumpHomeAction(inserted).kind,
          PatchPumpHomeActionKind.hidden);
      expect(patchPumpShowsHomeChartCard(inserted), isTrue);
    });
  });

  group('0x08 首页电量/药量与报警胶囊', () {
    PatchPumpAlarm alarm(
        int code, String name, PatchPumpAlarmSeverity severity) {
      return PatchPumpAlarm(
        code: code,
        name: name,
        severity: severity,
        occurredAt: DateTime(2026, 8, 31, 17, 23),
      );
    }

    test('输注中展示 0x08 的电量 100% 与药量 0.0U', () {
      const snapshot = PatchPumpSnapshot(
        lifecycleStage: PatchPumpLifecycleStage.infusing,
        filled: true,
        batteryPercent: 100,
        reservoirX100: 0,
      );
      expect(patchPumpHomeReservoirText(snapshot), '0.0');
      expect(snapshot.batteryPercent, 100);
    });

    test('已停止仍展示 0x08 读到的电量与药量，不回退为 --', () {
      const snapshot = PatchPumpSnapshot(
        lifecycleStage: PatchPumpLifecycleStage.stopped,
        filled: true,
        batteryPercent: 100,
        reservoirX100: 0,
      );
      expect(patchPumpHomeReservoirText(snapshot), '0.0');
      expect(snapshot.batteryPercent, 100);
    });

    test('储药量未知标志显示 >50，不把哨兵当数字', () {
      const snapshot = PatchPumpSnapshot(
        lifecycleStage: PatchPumpLifecycleStage.infusing,
        filled: true,
        reservoirUnknown: true,
      );
      expect(patchPumpHomeReservoirText(snapshot), '>50');
    });

    test('≤50U 显示确定数字', () {
      const snapshot = PatchPumpSnapshot(
        lifecycleStage: PatchPumpLifecycleStage.infusing,
        filled: true,
        reservoirX100: 5000,
      );
      expect(patchPumpHomeReservoirText(snapshot), '50.0');
    });

    test('药量不足显示在设备卡胶囊', () {
      final snapshot = PatchPumpSnapshot(
        lifecycleStage: PatchPumpLifecycleStage.infusing,
        filled: true,
        batteryPercent: 100,
        reservoirX100: 2000,
        activeAlarms: [
          alarm(
            PatchPumpProtocolConstants.eventReservoirLowWarning,
            'reservoirLowWarning',
            PatchPumpAlarmSeverity.advisory,
          ),
        ],
      );
      final badge = patchPumpHomeAlarmBadge(snapshot);
      expect(badge?.label, '药量不足');
      expect(badge?.tone, PatchPumpHomeAlarmTone.warn);
    });

    test('药量耗尽显示在设备卡胶囊', () {
      final snapshot = PatchPumpSnapshot(
        lifecycleStage: PatchPumpLifecycleStage.infusing,
        filled: true,
        batteryPercent: 100,
        reservoirX100: 0,
        activeAlarms: [
          alarm(
            PatchPumpProtocolConstants.eventReservoirEmpty,
            'reservoirEmpty',
            PatchPumpAlarmSeverity.critical,
          ),
        ],
      );
      final badge = patchPumpHomeAlarmBadge(snapshot);
      expect(badge?.label, '药量耗尽');
      expect(badge?.tone, PatchPumpHomeAlarmTone.danger);
    });

    test('电量耗尽显示在设备卡胶囊', () {
      final snapshot = PatchPumpSnapshot(
        lifecycleStage: PatchPumpLifecycleStage.stopped,
        filled: true,
        batteryPercent: 3,
        reservoirX100: 2000,
        activeAlarms: [
          alarm(
            PatchPumpProtocolConstants.eventBatteryDepleted,
            'batteryDepleted',
            PatchPumpAlarmSeverity.critical,
          ),
        ],
      );
      final badge = patchPumpHomeAlarmBadge(snapshot);
      expect(badge?.label, '电量耗尽');
      expect(badge?.tone, PatchPumpHomeAlarmTone.danger);
    });

    test('设备异常显示在设备卡胶囊', () {
      final snapshot = PatchPumpSnapshot(
        lifecycleStage: PatchPumpLifecycleStage.stopped,
        filled: true,
        batteryPercent: 100,
        reservoirX100: 2000,
        activeAlarms: [
          alarm(
            PatchPumpProtocolConstants.eventDeviceChipAbnormal,
            'deviceChipAbnormal',
            PatchPumpAlarmSeverity.critical,
          ),
        ],
      );
      final badge = patchPumpHomeAlarmBadge(snapshot);
      expect(badge?.label, '设备异常');
      expect(badge?.tone, PatchPumpHomeAlarmTone.danger);
    });
  });

  group('PatchPumpLifecycleStage insertedAt', () {
    test('植入成功后才捕获佩戴起点，已停止只展示不重新记账', () {
      expect(PatchPumpLifecycleStage.primed.capturesInsertedAt, isFalse);
      expect(PatchPumpLifecycleStage.inserted.capturesInsertedAt, isTrue);
      expect(PatchPumpLifecycleStage.infusing.capturesInsertedAt, isTrue);
      expect(PatchPumpLifecycleStage.paused.capturesInsertedAt, isTrue);
      expect(PatchPumpLifecycleStage.stopped.capturesInsertedAt, isFalse);
      expect(PatchPumpLifecycleStage.stopped.showsWearDuration, isTrue);
    });
  });

  group('PatchPumpPersistedState insertedAt', () {
    test('json 往返保留植入成功时刻', () {
      final insertedAt = DateTime.fromMillisecondsSinceEpoch(1725000000000);
      final state = PatchPumpPersistedState(
        stage: PatchPumpLifecycleStage.inserted,
        insertedAt: insertedAt,
      );
      final restored = PatchPumpPersistedState.fromJson(state.toJson());
      expect(restored.insertedAt, insertedAt);
    });
  });

  group('首页基础率展示阶段', () {
    final profile = PatchPumpBasalProfile(
      const [
        PatchPumpBasalSegment(
          sequence: 1,
          startSecond: 0,
          endSecond: 86400,
          rateX100: 100,
        ),
      ],
    );

    test('蓝牙已连接时 01/02/03 阶段不展示泵端默认基础率', () {
      const hiddenStages = [
        PatchPumpLifecycleStage.initializing,
        PatchPumpLifecycleStage.awaitingFill,
        PatchPumpLifecycleStage.filled,
        PatchPumpLifecycleStage.priming,
        PatchPumpLifecycleStage.primed,
        PatchPumpLifecycleStage.inserting,
      ];

      for (final stage in hiddenStages) {
        final snapshot = PatchPumpSnapshot(
          connectionState: PatchPumpConnectionState.ready,
          lifecycleStage: stage,
          appliedBasalProfile: profile,
        );
        expect(
          patchPumpDisplayBasalRate(snapshot),
          isNull,
          reason: '$stage 不应在首页展示基础率',
        );
      }
    });

    test('04/05/06 阶段可展示已读取或已下发的基础率', () {
      const visibleStages = [
        PatchPumpLifecycleStage.inserted,
        PatchPumpLifecycleStage.infusing,
        PatchPumpLifecycleStage.paused,
      ];

      for (final stage in visibleStages) {
        final snapshot = PatchPumpSnapshot(
          connectionState: PatchPumpConnectionState.ready,
          lifecycleStage: stage,
          appliedBasalProfile: profile,
        );
        expect(
          patchPumpDisplayBasalRate(snapshot),
          1.0,
          reason: '$stage 应允许首页读取基础率',
        );
      }
    });
  });

  group('mergePatchPumpAlertHistory', () {
    PumpAlertData alert({
      required String time,
      int type = 1,
      int? id,
    }) {
      return PumpAlertData(
        id: id,
        pumpSN: 'SN1',
        alertTime: time,
        alertType: type,
        alarmStatus: 1,
        needUpload: false,
      );
    }

    test('泵端新记录与本地去重合并', () {
      final local = [
        alert(time: '2026-08-20 18:26:00', type: 1, id: 1),
        alert(time: '2026-08-18 09:12:00', type: 2, id: 2),
      ];
      final remote = [
        alert(time: '2026-08-22 15:48:00', type: 4, id: 3),
        alert(time: '2026-08-20 18:26:00', type: 1, id: 8),
      ];
      final merged = mergePatchPumpAlertHistory(local: local, remote: remote);
      expect(merged.length, 3);
      expect(merged.first.alertTime, '2026-08-22 15:48:00');
      expect(
        merged.firstWhere((row) => row.alertTime == '2026-08-20 18:26:00').id,
        8,
      );
    });
  });

  group('首页抽屉与佩戴准备', () {
    test('未绑定 01 也展示佩戴准备，底部主按钮隐藏', () {
      const snapshot = PatchPumpSnapshot(
        lifecycleStage: PatchPumpLifecycleStage.disconnected,
      );
      expect(patchPumpShowsHomeSetup(snapshot), isTrue);
      expect(patchPumpHomeSetupFillDone(snapshot), isFalse);
      expect(
        resolvePatchPumpHomeAction(snapshot).kind,
        PatchPumpHomeActionKind.hidden,
      );
    });

    test('连接中仍展示佩戴准备', () {
      const snapshot = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.connecting,
        lifecycleStage: PatchPumpLifecycleStage.initializing,
      );
      expect(patchPumpShowsHomeSetup(snapshot), isTrue);
      expect(
        resolvePatchPumpHomeAction(snapshot).kind,
        PatchPumpHomeActionKind.hidden,
      );
    });

    test('已灌药后下一步才可用', () {
      const awaiting = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.awaitingFill,
        sn: 'HS260412345',
      );
      const primed = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.primed,
        sn: 'HS260412345',
      );
      expect(patchPumpHomeSetupFillDone(awaiting), isFalse);
      expect(patchPumpHomeSetupFillDone(primed), isTrue);
    });

    test('01/02 展示佩戴准备，04 展示空图谱卡片', () {
      const awaiting = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.awaitingFill,
        sn: 'HS260412345',
      );
      const primed = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.primed,
        sn: 'HS260412345',
      );
      const inserted = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.inserted,
        sn: 'HS260412345',
      );
      expect(patchPumpShowsHomeSetup(awaiting), isTrue);
      expect(patchPumpShowsHomeSetup(primed), isTrue);
      expect(patchPumpShowsHomeSetup(inserted), isFalse);
      expect(patchPumpShowsHomeChartCard(inserted), isTrue);
    });

    test('附近超过 1 台泵时提示移开其他泵', () {
      expect(patchPumpHasMultipleNearbyPumps(2), isTrue);
      expect(patchPumpHasMultipleNearbyPumps(1), isFalse);
      expect(
        patchPumpMultiplePumpsFoundMessage(),
        '发现多台HesiPod 100型号胰岛素泵，请移开其他泵并重试',
      );
    });

    test('蓝牙卡左右内边距随屏宽收紧', () {
      expect(patchPumpHomeDeviceCardHPadding(414), 14);
      expect(patchPumpHomeDeviceCardHPadding(375), 14);
      expect(patchPumpHomeDeviceCardHPadding(320), 8);
      expect(
        patchPumpHomeDeviceCardHPadding(348),
        closeTo(11.0545, 0.01),
      );
    });

    test('设备卡胶囊对照原型 04/05/06/07', () {
      const inserted = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.inserted,
        sn: 'HS260412345',
      );
      const infusing = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.infusing,
        sn: 'HS260412345',
      );
      const paused = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.paused,
        sn: 'HS260412345',
      );
      const stopped = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.stopped,
        sn: 'HS260412345',
      );
      expect(patchPumpHomeDeviceChip(inserted)?.label, '未启动输注');
      expect(
        patchPumpHomeDeviceChip(inserted)?.kind,
        PatchPumpHomeDeviceChipKind.idle,
      );
      final idlePalette = patchPumpHomeDeviceChipPalette(
        PatchPumpHomeDeviceChipKind.idle,
      );
      expect(idlePalette.foreground, patchPumpHomeOrange);
      expect(idlePalette.background, patchPumpHomeOrangeLight);
      expect(patchPumpHomeDeviceChip(infusing)?.label, '正常');
      expect(patchPumpHomeDeviceChip(paused)?.label, '输注暂停');
      expect(patchPumpHomeDeviceChip(stopped), isNull);
      final occlusion = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.infusing,
        sn: 'HS260412345',
        activeAlarms: [
          PatchPumpAlarm(
            code: PatchPumpProtocolConstants.eventDriveCumulativeAbnormal,
            name: 'driveCumulativeAbnormal',
            severity: PatchPumpAlarmSeverity.critical,
            occurredAt: DateTime(2026, 8, 31, 17, 23),
          ),
        ],
      );
      expect(patchPumpHomeDeviceChip(occlusion)?.label, '管路堵塞');
      expect(
        patchPumpHomeDeviceChip(occlusion)?.kind,
        PatchPumpHomeDeviceChipKind.danger,
      );
      expect(patchPumpHomeDeviceChipClickable(occlusion), isFalse);
      expect(patchPumpShouldOpenStoppedAlert(occlusion), isFalse);
      final occlusionStopped = occlusion.copyWith(
        lifecycleStage: PatchPumpLifecycleStage.stopped,
      );
      expect(
        patchPumpHomeDeviceChip(occlusionStopped)?.label,
        '管路堵塞，已停止输注',
      );
      expect(patchPumpHomeDeviceChipClickable(occlusionStopped), isTrue);
      expect(patchPumpShouldOpenStoppedAlert(occlusionStopped), isTrue);
      final lowMedStopped = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.stopped,
        sn: 'HS260412345',
        activeAlarms: [
          PatchPumpAlarm(
            code: PatchPumpProtocolConstants.eventReservoirLowWarning,
            name: 'reservoirLowWarning',
            severity: PatchPumpAlarmSeverity.advisory,
            occurredAt: DateTime(2026, 8, 31, 17, 23),
          ),
        ],
      );
      expect(patchPumpHomeDeviceChip(lowMedStopped)?.label, '已结束 药量不足');
      expect(patchPumpHomeDeviceChipClickable(lowMedStopped), isFalse);
      final lowBat = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.infusing,
        sn: 'HS260412345',
        activeAlarms: [
          PatchPumpAlarm(
            code: PatchPumpProtocolConstants.eventLowBatteryWarning,
            name: 'lowBatteryWarning',
            severity: PatchPumpAlarmSeverity.advisory,
            occurredAt: DateTime(2026, 8, 31, 17, 23),
          ),
        ],
      );
      expect(patchPumpHomeDeviceChip(lowBat)?.label, '电量不足');
      expect(
        patchPumpHomeDeviceChip(lowBat)?.kind,
        PatchPumpHomeDeviceChipKind.warn,
      );
      expect(
        patchPumpHomeDeviceChip(
          lowBat.copyWith(lifecycleStage: PatchPumpLifecycleStage.stopped),
        )?.label,
        '已结束 电量不足',
      );
      expect(patchPumpShowsHomeStopErrorBanner(occlusionStopped), isFalse);
      expect(patchPumpShowsHomeStopErrorBanner(lowMedStopped), isFalse);
    });

    test('抽屉新佩戴始终可点，结束佩戴仅 07 或未绑定时禁用', () {
      const running = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.infusing,
        sn: 'HS260412345',
      );
      const stopped = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.stopped,
        sn: 'HS260412345',
      );
      const awaiting = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.awaitingFill,
        sn: 'HS260412345',
      );
      const unbound = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.disconnected,
        lifecycleStage: PatchPumpLifecycleStage.disconnected,
      );
      expect(patchPumpDrawerNewWearEnabled(running), isTrue);
      expect(patchPumpDrawerNewWearEnabled(stopped), isTrue);
      expect(patchPumpDrawerNewWearEnabled(awaiting), isTrue);
      expect(patchPumpDrawerNewWearEnabled(unbound), isTrue);
      expect(patchPumpDrawerEndWearEnabled(running), isTrue);
      expect(patchPumpDrawerEndWearEnabled(awaiting), isTrue);
      expect(patchPumpDrawerEndWearEnabled(stopped), isFalse);
      expect(patchPumpDrawerEndWearEnabled(unbound), isFalse);
      expect(patchPumpDrawerStatusText(running), '运行中');
      expect(patchPumpDrawerStatusText(stopped), '已结束');
    });

    test('数据页蓝牙区暂时不跳转设备详情，跳转入口仍保留', () {
      var detail = 0;
      var bind = 0;
      expect(patchPumpHomeOpensDeviceDetail, isFalse);
      expect(patchPumpHomeShowsDeviceDetailChevron(true), isFalse);
      expect(patchPumpHomeShowsDeviceDetailChevron(false), isFalse);
      expect(
        patchPumpHomeDeviceHeaderOnTap(
          isBound: true,
          openDetail: () => detail++,
          openBind: () => bind++,
        ),
        isNull,
      );
      patchPumpHomeDeviceHeaderOnTap(
        isBound: false,
        openDetail: () => detail++,
        openBind: () => bind++,
      )?.call();
      expect(detail, 0);
      expect(bind, 1);
    });

    test('数据页大剂量：常规显示正在输注，方波显示进度并可进入设置页', () {
      final now = DateTime(2026, 9, 4, 12, 0, 0);
      final regular = PatchPumpSnapshot(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: PatchPumpLifecycleStage.infusing,
        sn: 'HS260412345',
        activeBolus: PatchPumpActiveBolus(
          mode: PatchPumpBolusMode.regular,
          doseX100: 500,
          durationMin: 0,
          startedAt: now.subtract(const Duration(seconds: 10)),
        ),
      );
      final square = regular.copyWith(
        activeBolus: PatchPumpActiveBolus(
          mode: PatchPumpBolusMode.square,
          doseX100: 800,
          durationMin: 30,
          startedAt: now.subtract(const Duration(minutes: 5)),
        ),
      );
      expect(patchPumpShowsHomeBolusInfusingBadge(regular, now), isTrue);
      expect(patchPumpShowsHomeBolusRunProgress(regular, now), isFalse);
      expect(patchPumpHomeBolusStatTappable(regular, now), isTrue);
      expect(patchPumpShowsHomeBolusInfusingBadge(square, now), isFalse);
      expect(patchPumpShowsHomeBolusRunProgress(square, now), isTrue);
      expect(patchPumpHomeBolusStatTappable(square, now), isTrue);
      expect(
        patchPumpShowsHomeTempBasalRunProgress(regular, now),
        isFalse,
      );
    });
  });

  test('输注中基础率分段会生成图谱面积，而不是空坐标轴', () {
    final chart = PatchPumpHomeChart(
      chartHours: 24,
      segments: const [
        PatchPumpBasalSegment(
          sequence: 1,
          startSecond: 0,
          endSecond: 86400,
          rateX100: 90,
        ),
      ],
    );
    expect(chart.basalChart().lineBarsData, isNotEmpty);
    expect(chart.basalChart().lineBarsData.first.spots.length, greaterThan(1));
  });

  test('暂停与恢复弹窗文案对照原型', () {
    expect(
      patchPumpPauseDialogDescription,
      '暂停后泵将停止所有基础率与大剂量输注。请选择暂停时长。',
    );
    expect(
      patchPumpResumeConfirmDescription,
      '恢复后泵将按标准基础率继续输注。是否确认恢复？',
    );
  });
}
