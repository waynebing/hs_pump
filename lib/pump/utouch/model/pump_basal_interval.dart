/// 合成后的基础率时间区间（标准或临时）。
class PumpBasalInterval {
  const PumpBasalInterval({
    required this.startMs,
    required this.endMs,
    required this.rateUnitsPerHour,
    required this.type,
  });

  static const String typeStandard = 'standard';
  static const String typeTemp = 'temp';

  final int startMs;
  final int endMs;
  final double rateUnitsPerHour;
  final String type;

  bool get isTemp => type == typeTemp;

  int get durationMs => endMs > startMs ? endMs - startMs : 0;
}
