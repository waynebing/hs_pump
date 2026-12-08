import '../protocol/pump_protocol_util.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_byte_util.dart';

/// 泵实时指标存储形态（电量/药量/日总量/当前基础率）。
///
/// 电量与剩余药量权威来源为 §0x0A02；当前基础率由 §0x02B3 分段状态解析。
/// §0x0264 保留备用，暂不作权威来源。
class PumpBasicStatus {
  const PumpBasicStatus({
    required this.currentBasalUnitsPerHour,
    required this.batteryPercent,
    required this.insulinRemainUnits,
    required this.dailyTotalUnits,
  });

  final double currentBasalUnitsPerHour;
  final int batteryPercent;
  final double insulinRemainUnits;
  final double dailyTotalUnits;

  static PumpBasicStatus? fromPayload(List<int>? p) {
    if (p == null || p.length < 9) {
      return null;
    }
    final rateEnc = PumpByteUtil.readUint16Be(p, 0);
    final battery = p[2] & 0xff;
    final dosageEnc = PumpByteUtil.readUint24Le(p, 3);
    final dailyEnc = PumpByteUtil.readUint24Le(p, 6);
    return PumpBasicStatus(
      currentBasalUnitsPerHour: rateEnc / 100.0,
      batteryPercent: battery,
      insulinRemainUnits: PumpProtocolUtil.unitsFromDosage750(dosageEnc),
      dailyTotalUnits: PumpProtocolUtil.unitsFromDosage750(dailyEnc),
    );
  }

  @override
  String toString() {
    return 'BasicStatus{basal=$currentBasalUnitsPerHour U/h, '
        'battery=$batteryPercent%, remain=$insulinRemainUnits U, '
        'dailyTotal=$dailyTotalUnits U}';
  }
}
