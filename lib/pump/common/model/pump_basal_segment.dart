/// 基础率分段（1/2/3/6/24 段法中的一段）。
class PumpBasalSegment {
  PumpBasalSegment({
    required this.startMinutes,
    required this.endMinutes,
    required this.rateUph,
  });

  /// 当日 00:00 起的分钟数，[0, 1440]。
  int startMinutes;
  int endMinutes;
  double rateUph;

  String get startLabel => formatMinutes(startMinutes);
  String get endLabel => formatMinutes(endMinutes);

  double get durationHours => (endMinutes - startMinutes) / 60.0;

  double get doseUnits => rateUph * durationHours;

  int get flexMinutes => endMinutes - startMinutes;

  PumpBasalSegment copy() {
    return PumpBasalSegment(
      startMinutes: startMinutes,
      endMinutes: endMinutes,
      rateUph: rateUph,
    );
  }

  static String formatMinutes(int minutes) {
    final h = (minutes ~/ 60).toString().padLeft(2, '0');
    final m = (minutes % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  static int parseMinutes(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return 0;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    return h * 60 + m;
  }
}
