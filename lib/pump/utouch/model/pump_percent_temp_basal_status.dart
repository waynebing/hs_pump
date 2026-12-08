/// 当前百分比临时基础率状态（协议 5.6，指令 0x0502）。
class PumpPercentTempBasalStatus {
  const PumpPercentTempBasalStatus({
    required this.running,
    required this.percent,
    required this.durationHalfHours,
    required this.elapsedSeconds,
  });

  final bool running;
  final int percent;
  final int durationHalfHours;
  final int elapsedSeconds;

  @override
  String toString() {
    return 'PercentTempBasal{running=$running, percent=$percent%, '
        'duration=${durationHalfHours}x30min, elapsed=${elapsedSeconds}s}';
  }
}
