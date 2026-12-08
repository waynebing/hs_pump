import '../protocol/pump_protocol_util.dart';

/// 0x0243 设置 48 段基础率应答。
class PumpBasalProfileSetResult {
  const PumpBasalProfileSetResult({required this.resultCode});

  final int resultCode;

  bool get isSuccess => resultCode == 0;

  String get message => PumpProtocolUtil.basalProfileSetResultMessage(resultCode);

  static PumpBasalProfileSetResult? fromPayload(List<int>? payload) {
    if (payload == null || payload.isEmpty) {
      return null;
    }
    return PumpBasalProfileSetResult(resultCode: payload[0] & 0xff);
  }

  @override
  String toString() {
    return 'BasalProfileSet{result=0x${PumpProtocolUtil.formatByteHex(resultCode)}}';
  }
}
