/// 某一档段法（1/2/3/6/24）独立保存的配置快照。
class PumpBasalModeSnapshot {
  PumpBasalModeSnapshot({
    required this.logicalEndMinutes,
    required this.logicalRates,
    this.selectedSegmentIndex = 0,
    this.chartPageIndex = 0,
  });

  final List<int> logicalEndMinutes;
  final List<double> logicalRates;
  final int selectedSegmentIndex;
  final int chartPageIndex;

  PumpBasalModeSnapshot copy() {
    return PumpBasalModeSnapshot(
      logicalEndMinutes: List<int>.from(logicalEndMinutes),
      logicalRates: List<double>.from(logicalRates),
      selectedSegmentIndex: selectedSegmentIndex,
      chartPageIndex: chartPageIndex,
    );
  }
}
