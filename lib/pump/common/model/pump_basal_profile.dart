import 'package:ecare_health_flutter/pump/common/util/pump_byte_util.dart';

/// 48 段基础率中超出泵上限的连续时段（每段 30 分钟）。
class BasalProfileExceedingRange {
  const BasalProfileExceedingRange({
    required this.startMinutes,
    required this.endMinutes,
    required this.peakRateUph,
  });

  final int startMinutes;
  final int endMinutes;
  final double peakRateUph;
}

/// 48 段基础率（协议 7.1 / 7.3，每段 uint16 LE，值/1000 = U/h）。
class PumpBasalProfile {
  PumpBasalProfile(this.segmentsUnitsPerHour);

  static const int segmentCount = 48;
  static const int slotMinutes = 30;

  final List<double> segmentsUnitsPerHour;

  /// 按泵钟/本地时间取当前 30 分钟槽对应的基础率（U/h）。
  double rateAtEpochMs(int epochMs) {
    if (segmentsUnitsPerHour.length < segmentCount) {
      return 0;
    }
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    final minutesOfDay = dt.hour * 60 + dt.minute;
    final slot = (minutesOfDay ~/ slotMinutes).clamp(0, segmentCount - 1);
    return segmentsUnitsPerHour[slot];
  }

  static PumpBasalProfile? fromPayload(List<int>? p) {
    if (p == null || p.length < segmentCount * 2) {
      return null;
    }
    final seg = List<double>.generate(segmentCount, (i) {
      final enc = PumpByteUtil.readUint16Le(p, i * 2);
      return enc / 1000.0;
    });
    return PumpBasalProfile(seg);
  }

  @override
  String toString() {
    if (segmentsUnitsPerHour.isEmpty) {
      return 'BasalProfile{empty}';
    }
    var min = double.infinity;
    var max = double.negativeInfinity;
    for (final v in segmentsUnitsPerHour) {
      if (v < min) min = v;
      if (v > max) max = v;
    }
    return 'BasalProfile{segments=48, min=$min U/h, max=$max U/h, '
        'all=$segmentsUnitsPerHour}';
  }
}
