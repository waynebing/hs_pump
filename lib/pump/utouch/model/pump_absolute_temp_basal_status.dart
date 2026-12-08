/// 当前绝对值临时基础率状态（协议 5.7，指令 0x0D02）。
class PumpAbsoluteTempBasalStatus {
  const PumpAbsoluteTempBasalStatus({
    required this.running,
    required this.rateUnitsPerHour,
    required this.durationHalfHours,
    required this.elapsedSeconds,
  });

  final bool running;
  final double rateUnitsPerHour;
  final int durationHalfHours;
  final int elapsedSeconds;

  @override
  String toString() {
    return 'AbsoluteTempBasal{running=$running, '
        'rate=${rateUnitsPerHour.toStringAsFixed(3)} U/h, '
        'duration=${durationHalfHours}x30min, elapsed=${elapsedSeconds}s}';
  }
}
