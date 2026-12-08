import '../protocol/pump_protocol_util.dart';

/// 单帧泵业务数据解析结果。
class PumpBusinessData {
  PumpBusinessData({
    required this.cmd,
    required this.kind,
    required this.payload,
  });

  final int cmd;
  final PumpBusinessKind kind;
  final Object? payload;

  @override
  String toString() {
    final body = payload is List
        ? '[${(payload as List).join('; ')}]'
        : '$payload';
    return '{cmd=0x${PumpProtocolUtil.formatCmdHex(cmd)}, kind=$kind, data=$body}';
  }
}

enum PumpBusinessKind {
  pairingResult,
  bolusHistory,
  tempBasalHistory,
  changeMedHistory,
  dailyTotalHistory,
  alarmHistory,
  historyBatchDone,
  historyIndex,
  historyStreamAck,
  historyUploadComplete,
  deliveryStatus,
  basicStatus,
  currentBasalRate,
  alarmStatus,
  squareWaveBolusStatus,
  percentTempBasalStatus,
  absoluteTempBasalStatus,
  maxLimits,
  basalProfile,
  basalMode,
  basalSegmentStatus,
  setBasalProfileResult,
  presetBolus,
  infusionControlResult,
  pumpClock,
  unknown,
}
