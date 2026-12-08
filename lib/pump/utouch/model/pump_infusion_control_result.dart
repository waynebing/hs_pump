import '../protocol/pump_protocol_util.dart';

/// 0x02E3 暂停/恢复输注应答。
class PumpInfusionControlResult {
  const PumpInfusionControlResult({
    required this.paused,
    required this.errorCode,
    required this.received,
    required this.executionStatus,
  });

  /// 泵当前注射状态：1 暂停，0 恢复/输注中。
  final bool paused;

  /// 0 表示可受理；非 0 见协议 err_code。
  final int errorCode;

  /// 泵是否已收到本条医嘱。
  final bool received;

  /// 0 已收到待执行；1 已执行；2 拒绝；3 超时未执行。
  final int executionStatus;

  bool get accepted => errorCode == 0;

  bool get isExecuted => executionStatus == 1;

  bool get isRejected => executionStatus == 2;

  bool get isTimedOut => executionStatus == 3;

  bool get isAwaitingPumpConfirm =>
      accepted && received && executionStatus == 0;

  String get errorMessage =>
      PumpProtocolUtil.infusionControlErrorMessage(errorCode);

  String get executionMessage =>
      PumpProtocolUtil.infusionControlExecutionMessage(executionStatus);

  static PumpInfusionControlResult? fromPayload(List<int>? payload) {
    if (payload == null || payload.isEmpty) {
      return null;
    }
    return PumpInfusionControlResult(
      paused: (payload[0] & 0xff) == 1,
      errorCode: payload.length > 1 ? (payload[1] & 0xff) : 0,
      received: payload.length > 2 ? (payload[2] & 0xff) == 1 : false,
      executionStatus: payload.length > 3 ? (payload[3] & 0xff) : 0,
    );
  }

  @override
  String toString() {
    return 'InfusionControl{paused=$paused, err=0x'
        '${PumpProtocolUtil.formatByteHex(errorCode)}, received=$received, '
        'exec=$executionStatus}';
  }
}
