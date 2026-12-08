import 'package:ecare_health_flutter/pump/common/model/pump_basal_mode_snapshot.dart';

/// n 段法模板时段（结束时间为开区间右边界，最后一段到 24:00）。
class _BasalModeSlot {
  const _BasalModeSlot({
    required this.endMinutes,
    required this.referenceRate,
  });

  final int endMinutes;
  final double referenceRate;
}

/// 按协议规则生成 1/2/3/6/24 段法配置。
abstract final class PumpBasalModeCalculator {
  static const double referenceDailyUnits = 24.0;
  static const int _dayMinutes = 24 * 60;

  static PumpBasalModeSnapshot buildEmptyFallbackSnapshot() {
    return PumpBasalModeSnapshot(
      logicalEndMinutes: [8 * 60, 16 * 60],
      logicalRates: [1.0, 1.0, 1.0],
    );
  }

  static PumpBasalModeSnapshot buildSnapshot(
    int modeCount,
    double dailyTotalUnits,
  ) {
    final slots = _templateSlots(modeCount);
    final safeDaily = dailyTotalUnits <= 0 ? referenceDailyUnits : dailyTotalUnits;

    final rates = switch (modeCount) {
      1 => const [1.0],
      2 || 3 || 6 || 24 => _ratesFixedFromReference(slots),
      _ => _ratesScaledFromReference(slots, safeDaily),
    };

    return PumpBasalModeSnapshot(
      logicalEndMinutes: slots
          .sublist(0, slots.length - 1)
          .map((slot) => slot.endMinutes)
          .toList(),
      logicalRates: rates.map((v) => v.clamp(0.0, 15.0)).toList(),
    );
  }

  static List<_BasalModeSlot> _templateSlots(int modeCount) {
    switch (modeCount) {
      case 1:
        return const [
          _BasalModeSlot(endMinutes: _dayMinutes, referenceRate: 1.0),
        ];
      case 2:
        return const [
          _BasalModeSlot(endMinutes: 360, referenceRate: 1.0),
          _BasalModeSlot(endMinutes: _dayMinutes, referenceRate: 1.2),
        ];
      case 3:
        return const [
          _BasalModeSlot(endMinutes: 180, referenceRate: 0.6),
          _BasalModeSlot(endMinutes: 540, referenceRate: 1.2),
          _BasalModeSlot(endMinutes: _dayMinutes, referenceRate: 1.0),
        ];
      case 6:
        return const [
          _BasalModeSlot(endMinutes: 180, referenceRate: 0.6),
          _BasalModeSlot(endMinutes: 540, referenceRate: 1.2),
          _BasalModeSlot(endMinutes: 720, referenceRate: 1.0),
          _BasalModeSlot(endMinutes: 960, referenceRate: 0.9),
          _BasalModeSlot(endMinutes: 1200, referenceRate: 1.1),
          _BasalModeSlot(endMinutes: _dayMinutes, referenceRate: 0.8),
        ];
      case 24:
        return List<_BasalModeSlot>.generate(24, (index) {
          return _BasalModeSlot(
            endMinutes: (index + 1) * 60,
            referenceRate: _hourlyMultipliers[index],
          );
        });
      default:
        final slotMinutes = _dayMinutes ~/ modeCount;
        return List<_BasalModeSlot>.generate(modeCount, (index) {
          return _BasalModeSlot(
            endMinutes:
                index == modeCount - 1 ? _dayMinutes : (index + 1) * slotMinutes,
            referenceRate: 1.0,
          );
        });
    }
  }

  static const List<double> _hourlyMultipliers = [
    0.5, 0.7, 0.8, 1.1, 1.7, 2.0, 1.6, 1.2, 0.9, 0.8, 0.8, 0.8,
    0.8, 0.8, 1.0, 1.2, 1.3, 1.3, 1.0, 0.9, 0.8, 0.8, 0.7, 0.5,
  ];

  static List<double> _ratesFixedFromReference(List<_BasalModeSlot> slots) {
    return slots.map((slot) => slot.referenceRate).toList();
  }

  static List<double> _ratesScaledFromReference(
    List<_BasalModeSlot> slots,
    double dailyTotalUnits,
  ) {
    final refTotal = _totalUnitsAtRates(slots, slots.map((e) => e.referenceRate));
    final scale = refTotal <= 0 ? 1.0 : dailyTotalUnits / refTotal;
    return slots.map((slot) => _rate(slot.referenceRate * scale)).toList();
  }

  static double _totalUnitsAtRates(
    List<_BasalModeSlot> slots,
    Iterable<double> rates,
  ) {
    var start = 0;
    var total = 0.0;
    final rateList = rates.toList();
    for (var i = 0; i < slots.length; i++) {
      final hours = (slots[i].endMinutes - start) / 60.0;
      total += rateList[i] * hours;
      start = slots[i].endMinutes;
    }
    return total;
  }

  static double _rate(double value) => (value * 40).round() / 40.0;
}
