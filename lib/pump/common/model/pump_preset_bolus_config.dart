class PumpPresetBolusMeal {
  const PumpPresetBolusMeal({
    required this.name,
    required this.totalUnits,
    required this.squareUnits,
    required this.durationMinutes,
    required this.type,
  });

  final String name;
  final double totalUnits;
  final double squareUnits;

  /// 方波/双波持续时间（分钟，30 分钟整数倍）。
  final int durationMinutes;
  final int type;

  @override
  String toString() {
    return '$name{total=$totalUnits U, square=$squareUnits U, '
        'dur=${durationMinutes}min, type=$type}';
  }
}

class PumpPresetBolusConfig {
  PumpPresetBolusConfig({
    required this.setOptionsFlag,
    required this.setResultFlag,
    required List<PumpPresetBolusMeal> meals,
  }) : meals = List<PumpPresetBolusMeal>.unmodifiable(meals);

  static const mealNames = ['早餐', '中餐', '晚餐', '临时'];

  final int setOptionsFlag;
  final int setResultFlag;
  final List<PumpPresetBolusMeal> meals;

  static const int optionBreakfast = 0x01;
  static const int optionLunch = 0x02;
  static const int optionDinner = 0x04;
  static const int optionSnack = 0x08;

  bool get isSetSuccess => setResultFlag == 0;

  @override
  String toString() {
    return 'PresetBolus{options=0x${setOptionsFlag.toRadixString(16)}, '
        'result=0x${setResultFlag.toRadixString(16)}, meals=$meals}';
  }
}
