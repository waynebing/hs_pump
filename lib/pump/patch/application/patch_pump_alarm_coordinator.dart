import 'dart:async';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_alarm_popup.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';

class PatchPumpAlarmCoordinator {
  final StreamController<PatchPumpAlarmSignal> _signals =
      StreamController<PatchPumpAlarmSignal>.broadcast(sync: true);
  final List<PatchPumpAlarm> _active = <PatchPumpAlarm>[];

  Stream<PatchPumpAlarmSignal> get signals => _signals.stream;

  Stream<PatchPumpAlarm> get alarms => _signals.stream
      .where((signal) => signal.raised && signal.alarm != null)
      .map((signal) => signal.alarm!);

  List<PatchPumpAlarm> get activeAlarms => List.unmodifiable(_active);

  PatchPumpAlarm? handleEvent({
    required int code,
    required String name,
    DateTime? occurredAt,
    bool raised = true,
  }) {
    if (!raised) {
      final existed = _active.any((item) => item.code == code);
      if (!existed) return null;
      _active.removeWhere((item) => item.code == code);
      _signals.add(
        PatchPumpAlarmSignal(
          code: code,
          raised: false,
          activeAlarms: List<PatchPumpAlarm>.unmodifiable(_active),
        ),
      );
      return null;
    }
    final existingIndex = _active.indexWhere((item) => item.code == code);
    if (existingIndex >= 0) {
      return _active[existingIndex];
    }
    final alarm = PatchPumpAlarm(
      code: code,
      name: name,
      severity: severityFor(code),
      occurredAt: occurredAt ?? DateTime.now(),
    );
    // 0x20 置位全部进入活动列表，供首页设备卡下方警告/报警条使用；
    // 弹窗仍由 severity.showsLivePopup 过滤。
    _active.add(alarm);
    _signals.add(
      PatchPumpAlarmSignal(
        code: code,
        raised: true,
        alarm: alarm,
        activeAlarms: List<PatchPumpAlarm>.unmodifiable(_active),
      ),
    );
    return alarm;
  }

  /// 按 0x08 当前指示同步电量/药量类告警：新出现的置位，已恢复的清除。
  void syncTelemetryAlarms({
    required Set<int> indicatedCodes,
    required Set<int> managedCodes,
    required DateTime occurredAt,
  }) {
    for (final code in indicatedCodes) {
      handleEvent(
        code: code,
        name: PatchPumpProtocolConstants.eventName(code),
        occurredAt: occurredAt,
      );
    }
    for (final code in managedCodes) {
      if (indicatedCodes.contains(code)) continue;
      handleEvent(
        code: code,
        name: PatchPumpProtocolConstants.eventName(code),
        raised: false,
      );
    }
  }

  PatchPumpAlarmSeverity severityFor(int code) {
    if (PatchPumpProtocolConstants.isEmergencyEvent(code)) {
      return PatchPumpAlarmSeverity.critical;
    }
    return switch (code) {
      PatchPumpProtocolConstants.eventLowBatteryWarning ||
      PatchPumpProtocolConstants.eventTemperatureHigh ||
      PatchPumpProtocolConstants.eventTemperatureLow ||
      PatchPumpProtocolConstants.eventReservoirLowWarning =>
        PatchPumpAlarmSeverity.advisory,
      _ => PatchPumpAlarmSeverity.info,
    };
  }

  void clear() => _active.clear();

  Future<void> dispose() => _signals.close();
}
