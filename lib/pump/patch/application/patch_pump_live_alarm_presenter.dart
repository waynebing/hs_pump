import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_alarm_popup.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';

/// 跟踪当前应展示的那一条 0x20 实时告警弹窗。
class PatchPumpLiveAlarmPresenter {
  PatchPumpAlarm? _showing;

  PatchPumpAlarm? get showing => _showing;

  PatchPumpAlarm? apply(PatchPumpAlarmSignal signal) {
    _showing = resolvePatchPumpLiveAlarmPopup(
      showing: _showing,
      incoming: signal.alarm,
      raised: signal.raised,
      clearedCode: signal.raised ? null : signal.code,
      activeAlarms: signal.activeAlarms,
    );
    return _showing;
  }

  PatchPumpAlarm? seed(List<PatchPumpAlarm> activeAlarms) {
    _showing ??= patchPumpPrimaryAlarm(activeAlarms);
    return _showing;
  }

  void acknowledge() => _showing = null;

  void reset() => _showing = null;
}
