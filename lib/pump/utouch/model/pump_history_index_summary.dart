/// 历史记录索引（协议 4.4.1 / 0x0283）。
class PumpHistoryIndexSummary {
  const PumpHistoryIndexSummary({
    required this.tempBasalCount,
    required this.bolusCount,
    required this.alarmCount,
    required this.dailyTotalCount,
    required this.resetFillCount,
    this.settingsModCount = 0,
    this.basalProfileModCount = 0,
    this.basalSegmentCount = 0,
    this.hostOrderCount = 0,
  });

  final int tempBasalCount;
  final int bolusCount;
  final int alarmCount;
  final int dailyTotalCount;
  final int resetFillCount;
  final int settingsModCount;
  final int basalProfileModCount;
  final int basalSegmentCount;
  final int hostOrderCount;

  @override
  String toString() {
    return 'HistoryIndex{tempBasal=$tempBasalCount, bolus=$bolusCount, '
        'alarm=$alarmCount, dailyTotal=$dailyTotalCount, '
        'resetFill=$resetFillCount, settingsMod=$settingsModCount, '
        'basalProfileMod=$basalProfileModCount, basalSegment=$basalSegmentCount, '
        'hostOrder=$hostOrderCount}';
  }
}
