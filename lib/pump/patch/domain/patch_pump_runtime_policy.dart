import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';

/// 贴敷泵紧急报警与植入门禁运行时策略。
///
/// 正式流程：[forceStopOnCriticalAlarm] 为 true，药量耗尽 / 电量耗尽 /
/// 设备异常 / 管路堵塞立即把本地生命周期收敛到 07，并禁止继续治疗控制；
/// [requireInsertHardwareComplete] 为 true，植入必须先到 primed 并等待设备
/// 0x16 完成才进入 04。
///
/// 当前分支把开关放在 `assets/patch_pump/runtime_policy.json`：紧急报警
/// 暂不进 07；植入已按正式流程下发 0x11 并等待 0x16。切回全部正式流程时
/// 把 JSON 两项都改为 true，并同步 [current]。
class PatchPumpRuntimePolicy {
  const PatchPumpRuntimePolicy({
    required this.forceStopOnCriticalAlarm,
    required this.requireInsertHardwareComplete,
  });

  static const assetPath = 'assets/patch_pump/runtime_policy.json';

  /// 正式流程：紧急报警立即进入 07，植入等设备完成。
  static const official = PatchPumpRuntimePolicy(
    forceStopOnCriticalAlarm: true,
    requireInsertHardwareComplete: true,
  );

  /// 当前生效策略，须与 [assetPath] 中的 JSON 保持一致。
  static const current = PatchPumpRuntimePolicy(
    forceStopOnCriticalAlarm: false,
    requireInsertHardwareComplete: true,
  );

  /// true：紧急报警强制进入 07，并拦截治疗指令。
  /// false：保持当前生命周期，仅展示报警。
  final bool forceStopOnCriticalAlarm;

  /// true：植入必须本地 primed，并等待设备 0x16 / 状态 0x04。
  /// false：二次确认后本地直接进入 04，不下发 0x11、不等 0x16。
  final bool requireInsertHardwareComplete;

  factory PatchPumpRuntimePolicy.fromJson(Map<String, dynamic> json) {
    return PatchPumpRuntimePolicy(
      forceStopOnCriticalAlarm: json['forceStopOnCriticalAlarm'] == true,
      requireInsertHardwareComplete:
          json['requireInsertHardwareComplete'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'forceStopOnCriticalAlarm': forceStopOnCriticalAlarm,
        'requireInsertHardwareComplete': requireInsertHardwareComplete,
      };

  /// 紧急报警是否把本地生命周期打到 07。
  bool shouldForceLifecycleStop({required bool hasCriticalAlarm}) =>
      forceStopOnCriticalAlarm && hasCriticalAlarm;

  /// 紧急报警是否拦截基础率 / 大剂量 / 暂停恢复等控制。
  bool shouldBlockControl({required bool hasCriticalAlarm}) =>
      forceStopOnCriticalAlarm && hasCriticalAlarm;

  /// 设备上报 07 时是否按已停止处理。
  ///
  /// 临时放开时：紧急报警 / 电量药量耗尽 / 原因不明的 07 都不进 APP 07，
  /// 只在蓝牙卡片展示报警。结束佩戴仍走正式 07。
  bool shouldApplyStoppedDeviceStatus({
    required int statusCode,
    int? stopReasonEventCode,
    int? batteryPercent,
    int? reservoirX100,
    bool reservoirUnknown = false,
    bool hasCriticalAlarm = false,
    bool endWearInProgress = false,
  }) {
    if (statusCode != PatchPumpProtocolConstants.deviceStatusStopped) {
      return true;
    }
    if (forceStopOnCriticalAlarm) return true;
    if (endWearInProgress) return true;
    if (hasCriticalAlarm) return false;
    final reason = stopReasonEventCode ??
        inferEmergencyStopReason(
          batteryPercent: batteryPercent,
          reservoirX100: reservoirUnknown ? null : reservoirX100,
        );
    if (reason != null && PatchPumpProtocolConstants.isEmergencyEvent(reason)) {
      return false;
    }
    if (reason == PatchPumpProtocolConstants.eventStopDevice) return true;
    return false;
  }

  /// 由电量/药量遥测推断紧急停止原因；无法判断时返回 null。
  int? inferEmergencyStopReason({
    int? batteryPercent,
    int? reservoirX100,
  }) {
    if (batteryPercent != null &&
        batteryPercent <
            PatchPumpProtocolConstants.batteryDepletedPercentThreshold) {
      return PatchPumpProtocolConstants.eventBatteryDepleted;
    }
    if (reservoirX100 != null && reservoirX100 <= 0) {
      return PatchPumpProtocolConstants.eventReservoirEmpty;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is PatchPumpRuntimePolicy &&
      other.forceStopOnCriticalAlarm == forceStopOnCriticalAlarm &&
      other.requireInsertHardwareComplete == requireInsertHardwareComplete;

  @override
  int get hashCode =>
      Object.hash(forceStopOnCriticalAlarm, requireInsertHardwareComplete);
}
