import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_live_alarm_dialog.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter_test/flutter_test.dart';

PatchPumpAlarm _alarm(int code, String name) => PatchPumpAlarm(
      code: code,
      name: name,
      severity: PatchPumpAlarmSeverity.critical,
      occurredAt: DateTime(2026, 8, 31, 16),
    );

void main() {
  group('patchPumpAlarmTitle / detail', () {
    test('0x0002 温度高于设定阈值', () {
      final copy = patchPumpAlarmCopyForCode(
        PatchPumpProtocolConstants.eventTemperatureHigh,
      );
      expect(copy.title, '温度过高');
      expect(copy.message, '温度高于设定阈值');
      final content = PatchPumpLiveAlarmContent.fromAlarm(
        _alarm(
            PatchPumpProtocolConstants.eventTemperatureHigh, 'batteryDepleted'),
      );
      expect(content.message, '温度高于设定阈值');
    });

    test('0x8005 驱动误差过大，不与 0x8004 共用堵塞旧文案', () {
      final copy = patchPumpAlarmCopyForCode(
        PatchPumpProtocolConstants.eventDriveDoseOutOfRange,
        name: 'driveCumulativeAbnormal',
      );
      expect(copy.title, '管路堵塞');
      expect(
        copy.message,
        '驱动误差过大告警，低剂量或大剂量误差超过允许范围',
      );
      expect(copy.message.contains('检测到管路堵塞'), isFalse);
      final content = PatchPumpLiveAlarmContent.fromAlarm(
        _alarm(
          PatchPumpProtocolConstants.eventDriveDoseOutOfRange,
          'driveCumulativeAbnormal',
        ),
      );
      expect(
        content.message,
        '泵设备异常，请摘除或更换新泵',
      );
    });

    test('0x8003 设备异常，摆片无反馈', () {
      expect(patchPumpAlarmTitle('deviceChipAbnormal'), '设备异常');
      expect(patchPumpAlarmDetail('deviceChipAbnormal'), '摆片无反馈');
    });

    test('0x8004 管路堵塞，驱动次数、累计剂量异常', () {
      expect(patchPumpAlarmTitle('driveCumulativeAbnormal'), '管路堵塞');
      expect(patchPumpAlarmDetail('driveCumulativeAbnormal'), '驱动次数、累计剂量异常');
    });

    test('0x8005 管路堵塞，驱动误差过大告警', () {
      expect(patchPumpAlarmTitle('driveDoseOutOfRange'), '管路堵塞');
      expect(
        patchPumpAlarmDetail('driveDoseOutOfRange'),
        '驱动误差过大告警，低剂量或大剂量误差超过允许范围',
      );
    });

    test('0x8001 电量耗尽，低于5%', () {
      expect(
        PatchPumpProtocolConstants.eventName(
          PatchPumpProtocolConstants.eventBatteryDepleted,
        ),
        'batteryDepleted',
      );
      expect(patchPumpAlarmTitle('batteryDepleted'), '电量耗尽');
      expect(patchPumpAlarmDetail('batteryDepleted'), '电池电量不足，失去驱动能力，低于5%');
    });

    test('0x8001 实时弹窗正文按事件码提示电量耗尽详情', () {
      final alarm = _alarm(
        PatchPumpProtocolConstants.eventBatteryDepleted,
        'unknown',
      );
      final content = PatchPumpLiveAlarmContent.fromAlarm(alarm);
      expect(content.title, '电量耗尽');
      expect(content.message, '电量耗尽，请摘除或更换新泵');
    });

    test('0x8002 药量耗尽，药量为0U', () {
      expect(patchPumpAlarmTitle('reservoirEmpty'), '药量耗尽');
      expect(patchPumpAlarmDetail('reservoirEmpty'), '药量为0U');
    });
  });

  group('patchPumpStoppedAlertCopy', () {
    test('仅 0x8000 段错误触发首页换泵报警条', () {
      expect(
        patchPumpHasReplacementAlarm([
          _alarm(PatchPumpProtocolConstants.eventLowBatteryWarning,
              'lowBatteryWarning'),
        ]),
        isFalse,
      );
      expect(
        patchPumpHasReplacementAlarm([
          _alarm(PatchPumpProtocolConstants.eventDriveDoseOutOfRange,
              'driveDoseOutOfRange'),
        ]),
        isTrue,
      );
    });

    test('换泵报警按事件码给出产品文案', () {
      final cases = <(int, String, String, String)>[
        (
          PatchPumpProtocolConstants.eventDeviceChipAbnormal,
          'deviceChipAbnormal',
          '设备异常',
          '泵已失效，请摘除或更换新泵',
        ),
        (
          PatchPumpProtocolConstants.eventDriveCumulativeAbnormal,
          'driveCumulativeAbnormal',
          '设备异常',
          '泵设备异常，请摘除或更换新泵',
        ),
        (
          PatchPumpProtocolConstants.eventDriveDoseOutOfRange,
          'driveDoseOutOfRange',
          '设备异常',
          '泵设备异常，请摘除或更换新泵',
        ),
        (
          PatchPumpProtocolConstants.eventBatteryDepleted,
          'batteryDepleted',
          '电量耗尽',
          '电量耗尽，请摘除或更换新泵',
        ),
        (
          PatchPumpProtocolConstants.eventReservoirEmpty,
          'reservoirEmpty',
          '药量耗尽',
          '药量已耗尽，请摘除或更换新泵',
        ),
      ];

      for (final item in cases) {
        final copy = patchPumpStoppedAlertCopy([_alarm(item.$1, item.$2)]);
        expect(copy.title, item.$3, reason: item.$2);
        expect(copy.message, item.$4, reason: item.$2);
      }
    });
  });
}
