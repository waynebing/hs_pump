import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';

/// 0x08 周期上报可自行推导、并允许被后续上报清除的告警码。
///
/// 设备异常 / 管路堵塞等只在 0x08 携带事件码或 0x20 上报时置位，不因电量/药量恢复而清除。
const Set<int> patchPumpTelemetryManagedAlarmCodes = {
  PatchPumpProtocolConstants.eventLowBatteryWarning,
  PatchPumpProtocolConstants.eventReservoirLowWarning,
  PatchPumpProtocolConstants.eventBatteryDepleted,
  PatchPumpProtocolConstants.eventReservoirEmpty,
};

/// 由 0x08 电量、储药量与可选事件码推导当前应展示的告警。
///
/// 电量耗尽优先于电量不足；药量耗尽优先于药量不足。
Set<int> patchPumpTelemetryAlarmCodes({
  int? batteryPercent,
  int? reservoirX100,
  bool reservoirUnknown = false,
  int? reportedEventCode,
}) {
  final codes = <int>{};
  if (batteryPercent != null) {
    if (batteryPercent <
        PatchPumpProtocolConstants.batteryDepletedPercentThreshold) {
      codes.add(PatchPumpProtocolConstants.eventBatteryDepleted);
    } else if (batteryPercent <
        PatchPumpProtocolConstants.batteryLowPercentThreshold) {
      codes.add(PatchPumpProtocolConstants.eventLowBatteryWarning);
    }
  }
  if (!reservoirUnknown && reservoirX100 != null) {
    if (reservoirX100 <= 0) {
      codes.add(PatchPumpProtocolConstants.eventReservoirEmpty);
    } else if (reservoirX100 <
        PatchPumpProtocolConstants.reservoirLowX100Threshold) {
      codes.add(PatchPumpProtocolConstants.eventReservoirLowWarning);
    }
  }
  if (reportedEventCode != null && reportedEventCode != 0) {
    codes.add(reportedEventCode);
  }
  return codes;
}
