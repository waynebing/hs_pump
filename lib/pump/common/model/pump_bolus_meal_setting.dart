/// 预设大剂量类型（协议 7.4 bolusType）。
enum PumpBolusPresetType {
  normal(0, '常规'),
  square(1, '方波'),
  dual(2, '双波');

  const PumpBolusPresetType(this.protocolValue, this.label);

  final int protocolValue;
  final String label;

  static PumpBolusPresetType fromProtocol(int value) {
    return PumpBolusPresetType.values.firstWhere(
      (e) => e.protocolValue == value,
      orElse: () => PumpBolusPresetType.normal,
    );
  }
}

/// 一餐预设大剂量。
class PumpBolusMealSetting {
  PumpBolusMealSetting({
    required this.name,
    required this.type,
    required this.totalUnits,
    required this.squareUnits,
    required this.durationHours,
  });

  final String name;
  PumpBolusPresetType type;
  double totalUnits;
  double squareUnits;
  double durationHours;

  double get normalUnits {
    final v = totalUnits - squareUnits;
    return v < 0 ? 0 : v;
  }

  /// 图表与汇总使用的有效剂量。
  double get chartUnits => totalUnits;

  PumpBolusMealSetting copy() {
    return PumpBolusMealSetting(
      name: name,
      type: type,
      totalUnits: totalUnits,
      squareUnits: squareUnits,
      durationHours: durationHours,
    );
  }
}
