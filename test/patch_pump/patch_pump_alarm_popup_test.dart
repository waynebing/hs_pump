import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/pump/patch/application/patch_pump_alarm_coordinator.dart';
import 'package:ecare_health_flutter/pump/patch/application/patch_pump_live_alarm_presenter.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_alarm_popup.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:flutter_test/flutter_test.dart';

PatchPumpAlarm _alarm({
  required int code,
  required PatchPumpAlarmSeverity severity,
  String name = 'alarm',
}) {
  return PatchPumpAlarm(
    code: code,
    name: name,
    severity: severity,
    occurredAt: DateTime(2026, 8, 31, 16),
  );
}

void main() {
  final advisory = _alarm(
    code: PatchPumpProtocolConstants.eventLowBatteryWarning,
    severity: PatchPumpAlarmSeverity.advisory,
    name: 'lowBatteryWarning',
  );
  final advisory2 = _alarm(
    code: PatchPumpProtocolConstants.eventReservoirLowWarning,
    severity: PatchPumpAlarmSeverity.advisory,
    name: 'reservoirLowWarning',
  );
  final critical = _alarm(
    code: PatchPumpProtocolConstants.eventBatteryDepleted,
    severity: PatchPumpAlarmSeverity.critical,
    name: 'batteryDepleted',
  );
  final critical2 = _alarm(
    code: PatchPumpProtocolConstants.eventReservoirEmpty,
    severity: PatchPumpAlarmSeverity.critical,
    name: 'reservoirEmpty',
  );
  final info = _alarm(
    code: 0x0010,
    severity: PatchPumpAlarmSeverity.info,
    name: 'fillCompleted',
  );

  group('resolvePatchPumpLiveAlarmPopup', () {
    test('普通告警单独到来时展示', () {
      expect(
        resolvePatchPumpLiveAlarmPopup(showing: null, incoming: advisory),
        advisory,
      );
    });

    test('紧急告警单独到来时展示', () {
      expect(
        resolvePatchPumpLiveAlarmPopup(showing: null, incoming: critical),
        critical,
      );
    });

    test('普通弹窗未关时来紧急，打断为紧急', () {
      expect(
        resolvePatchPumpLiveAlarmPopup(showing: advisory, incoming: critical),
        critical,
      );
    });

    test('紧急弹窗未关时来普通，保持紧急', () {
      expect(
        resolvePatchPumpLiveAlarmPopup(showing: critical, incoming: advisory),
        critical,
      );
    });

    test('多个普通告警后来者覆盖前者', () {
      expect(
        resolvePatchPumpLiveAlarmPopup(showing: advisory, incoming: advisory2),
        advisory2,
      );
    });

    test('多个紧急告警后来者覆盖前者', () {
      expect(
        resolvePatchPumpLiveAlarmPopup(showing: critical, incoming: critical2),
        critical2,
      );
    });

    test('同一告警重复上报刷新为最新一条', () {
      final later = _alarm(
        code: advisory.code,
        severity: advisory.severity,
        name: advisory.name,
      );
      expect(
        resolvePatchPumpLiveAlarmPopup(showing: advisory, incoming: later),
        later,
      );
    });

    test('info 不弹窗', () {
      expect(
        resolvePatchPumpLiveAlarmPopup(showing: null, incoming: info),
        isNull,
      );
      expect(
        resolvePatchPumpLiveAlarmPopup(showing: advisory, incoming: info),
        advisory,
      );
    });

    test('告警恢复后若正在展示该条，改展示剩余紧急', () {
      expect(
        resolvePatchPumpLiveAlarmPopup(
          showing: advisory,
          raised: false,
          clearedCode: advisory.code,
          activeAlarms: [critical],
        ),
        critical,
      );
    });

    test('告警恢复后若没有剩余告警则关闭弹窗', () {
      expect(
        resolvePatchPumpLiveAlarmPopup(
          showing: advisory,
          raised: false,
          clearedCode: advisory.code,
        ),
        isNull,
      );
    });

    test('恢复的不是当前弹窗时保持当前展示', () {
      expect(
        resolvePatchPumpLiveAlarmPopup(
          showing: critical,
          raised: false,
          clearedCode: advisory.code,
          activeAlarms: [critical],
        ),
        critical,
      );
    });
  });

  group('PatchPumpLiveAlarmPresenter', () {
    test('新事件覆盖当前展示', () {
      final presenter = PatchPumpLiveAlarmPresenter();
      presenter.apply(
        PatchPumpAlarmSignal(
          code: advisory.code,
          raised: true,
          alarm: advisory,
          activeAlarms: [advisory],
        ),
      );
      final next = presenter.apply(
        PatchPumpAlarmSignal(
          code: advisory2.code,
          raised: true,
          alarm: advisory2,
          activeAlarms: [advisory, advisory2],
        ),
      );
      expect(next, advisory2);
    });

    test('用户关闭后不再记住旧弹窗', () {
      final presenter = PatchPumpLiveAlarmPresenter();
      presenter.apply(
        PatchPumpAlarmSignal(
          code: advisory.code,
          raised: true,
          alarm: advisory,
          activeAlarms: [advisory],
        ),
      );
      presenter.acknowledge();
      expect(presenter.showing, isNull);
    });
  });

  group('PatchPumpAlarmCoordinator', () {
    test('raised=false 发出清除信号并更新活动列表', () {
      final coordinator = PatchPumpAlarmCoordinator();
      final signals = <PatchPumpAlarmSignal>[];
      coordinator.signals.listen(signals.add);

      coordinator.handleEvent(
        code: PatchPumpProtocolConstants.eventLowBatteryWarning,
        name: 'lowBatteryWarning',
      );
      coordinator.handleEvent(
        code: PatchPumpProtocolConstants.eventLowBatteryWarning,
        name: 'lowBatteryWarning',
        raised: false,
      );

      expect(signals, hasLength(2));
      expect(signals.last.raised, isFalse);
      expect(signals.last.activeAlarms, isEmpty);
      expect(coordinator.activeAlarms, isEmpty);
    });

    test('同一告警再次置位不重复发信号', () {
      final coordinator = PatchPumpAlarmCoordinator();
      final signals = <PatchPumpAlarmSignal>[];
      coordinator.signals.listen(signals.add);

      coordinator.handleEvent(
        code: PatchPumpProtocolConstants.eventReservoirEmpty,
        name: 'reservoirEmpty',
      );
      coordinator.handleEvent(
        code: PatchPumpProtocolConstants.eventReservoirEmpty,
        name: 'reservoirEmpty',
      );

      expect(signals, hasLength(1));
      expect(coordinator.activeAlarms, hasLength(1));
    });

    test('紧急事件优先留在活动列表', () {
      final coordinator = PatchPumpAlarmCoordinator();
      coordinator.handleEvent(
        code: PatchPumpProtocolConstants.eventLowBatteryWarning,
        name: 'lowBatteryWarning',
      );
      coordinator.handleEvent(
        code: PatchPumpProtocolConstants.eventBatteryDepleted,
        name: 'batteryDepleted',
      );
      expect(patchPumpPrimaryAlarm(coordinator.activeAlarms)?.code,
          PatchPumpProtocolConstants.eventBatteryDepleted);
    });

    test('任意 0x20 置位都进入活动列表，info 也不丢', () {
      final coordinator = PatchPumpAlarmCoordinator();
      coordinator.handleEvent(code: 0x0010, name: 'fillCompleted');
      expect(coordinator.activeAlarms, hasLength(1));
      expect(coordinator.activeAlarms.single.severity, PatchPumpAlarmSeverity.info);
      expect(patchPumpPrimaryAlarm(coordinator.activeAlarms), isNull);
    });
  });
}
