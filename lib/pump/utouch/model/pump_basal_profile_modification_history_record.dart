import 'pump_wall_time.dart';

/// 基础率修改历史（协议 4.9.3.6，106 字节，4.9.2 type=6）。
class PumpBasalProfileModificationHistoryRecord {
  const PumpBasalProfileModificationHistoryRecord({
    required this.time,
    required this.basalModeIndex,
    required this.segmentRatesUnitsPerHour,
    required this.historyIndex,
  });

  final PumpWallTime time;
  final int basalModeIndex;
  final List<double> segmentRatesUnitsPerHour;
  final int historyIndex;

  @override
  String toString() {
    return 'BasalProfileModIndexed{time=$time, mode=${basalModeIndex + 1}, '
        'segments=${segmentRatesUnitsPerHour.length}, index=$historyIndex}';
  }
}
