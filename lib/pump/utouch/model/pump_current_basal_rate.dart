import 'pump_basic_status.dart';
import '../protocol/pump_protocol_util.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_byte_util.dart';

/// §0x0264 泵实时状态（备用；当前 UI 权威为 §0x0A02 + §0x02B3）。
///
/// 载荷与 0x0A02 字段顺序相同；基础率为千分位（U/h×1000，高字节在前 uint16）；
/// 其余字段：电量 1B、剩余药量 3B LE、日总量 3B LE（750 编码）。
class PumpCurrentBasalRate {
  const PumpCurrentBasalRate({
    required this.rateUnitsPerHour,
    this.batteryPercent = -1,
    this.insulinRemainUnits = -1,
    this.dailyTotalUnits = -1,
  });

  final double rateUnitsPerHour;
  final int batteryPercent;
  final double insulinRemainUnits;
  final double dailyTotalUnits;

  bool get hasFullMetrics =>
      batteryPercent >= 0 &&
      insulinRemainUnits >= 0 &&
      dailyTotalUnits >= 0;

  PumpBasicStatus toBasicStatus() {
    return PumpBasicStatus(
      currentBasalUnitsPerHour: rateUnitsPerHour,
      batteryPercent: batteryPercent.clamp(0, 100),
      insulinRemainUnits: insulinRemainUnits < 0 ? 0 : insulinRemainUnits,
      dailyTotalUnits: dailyTotalUnits < 0 ? 0 : dailyTotalUnits,
    );
  }

  static PumpCurrentBasalRate? fromPayload(List<int>? p) {
    if (p == null || p.isEmpty) {
      return null;
    }
    if (p.length < 2) {
      return null;
    }
    final rateEnc = PumpByteUtil.readUint16Be(p, 0);
    final rate = PumpProtocolUtil.basalRateFromEnc1000Uint16(rateEnc);
    if (rate < 0) {
      return null;
    }
    if (p.length < 9) {
      return PumpCurrentBasalRate(rateUnitsPerHour: rate);
    }
    final battery = p[2] & 0xff;
    final dosageEnc = PumpByteUtil.readUint24Le(p, 3);
    final dailyEnc = PumpByteUtil.readUint24Le(p, 6);
    return PumpCurrentBasalRate(
      rateUnitsPerHour: rate,
      batteryPercent: battery,
      insulinRemainUnits: PumpProtocolUtil.unitsFromDosage750(dosageEnc),
      dailyTotalUnits: PumpProtocolUtil.unitsFromDosage750(dailyEnc),
    );
  }

  @override
  String toString() {
    if (!hasFullMetrics) {
      return 'LiveStatus0264{basal=$rateUnitsPerHour U/h}';
    }
    return 'LiveStatus0264{basal=$rateUnitsPerHour U/h, '
        'battery=$batteryPercent%, remain=$insulinRemainUnits U, '
        'daily=$dailyTotalUnits U}';
  }
}
