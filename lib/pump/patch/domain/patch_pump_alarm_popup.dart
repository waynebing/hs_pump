import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';

/// 0x20 实时事件弹窗决策。同时只展示一条：
/// - 新紧急打断普通
/// - 同优先级后来者覆盖前者
/// - 紧急展示中不降级为普通
/// - 告警恢复时，若正在展示该条则改展示剩余最高优先级
/// - info 不弹窗
class PatchPumpAlarmSignal {
  const PatchPumpAlarmSignal({
    required this.code,
    required this.raised,
    this.alarm,
    this.activeAlarms = const <PatchPumpAlarm>[],
  });

  final int code;
  final bool raised;
  final PatchPumpAlarm? alarm;
  final List<PatchPumpAlarm> activeAlarms;
}

PatchPumpAlarm? patchPumpPrimaryAlarm(Iterable<PatchPumpAlarm> alarms) {
  PatchPumpAlarm? firstPopup;
  for (final alarm in alarms) {
    if (!alarm.severity.showsLivePopup) continue;
    if (alarm.severity == PatchPumpAlarmSeverity.critical) return alarm;
    firstPopup ??= alarm;
  }
  return firstPopup;
}

PatchPumpAlarm? resolvePatchPumpLiveAlarmPopup({
  required PatchPumpAlarm? showing,
  PatchPumpAlarm? incoming,
  bool raised = true,
  int? clearedCode,
  List<PatchPumpAlarm> activeAlarms = const <PatchPumpAlarm>[],
}) {
  if (!raised) {
    final code = clearedCode ?? incoming?.code;
    if (showing == null) return null;
    if (code != null && showing.code != code) return showing;
    return patchPumpPrimaryAlarm(activeAlarms);
  }

  final alarm = incoming;
  if (alarm == null || !alarm.severity.showsLivePopup) return showing;
  if (showing == null) return alarm;
  if (showing.code == alarm.code) return alarm;
  if (alarm.severity == PatchPumpAlarmSeverity.critical) return alarm;
  if (showing.severity == PatchPumpAlarmSeverity.critical) return showing;
  return alarm;
}
