/// 用户对设备执行的关键操作日志。
class OperationLogRecord {
  const OperationLogRecord({
    required this.id,
    required this.action,
    required this.result,
    required this.operatedAt,
    this.deviceSn,
    this.deviceType,
    this.detail,
  });

  final int id;
  final String action;
  final String? deviceSn;
  final String? deviceType;
  final String result;
  final String? detail;
  final DateTime operatedAt;
}

abstract final class OperationLogAction {
  static const pauseInfusion = 'pause_infusion';
  static const resumeInfusion = 'resume_infusion';
  static const saveBasalProfile = 'save_basal_profile';
  static const dispatchBasalProfile = 'dispatch_basal_profile';
  static const dispatchBolus = 'dispatch_bolus';
  static const bindDevice = 'bind_device';
  static const unbindDevice = 'unbind_device';
  static const setSafetyParameters = 'set_safety_parameters';
}
