import 'pump_wall_time.dart';

/// 基础率分段历史（协议 §4.4.3.8，32 字节）。
class PumpBasalSegmentHistoryRecord {
  const PumpBasalSegmentHistoryRecord({
    required this.startTime,
    required this.recordType,
    required this.rateUnitsPerHour,
    required this.percent,
    required this.runStatus,
    required this.endTime,
    required this.historyIndex,
  });

  static const int recordTypePause = 0;
  static const int recordTypeStandard = 1;
  static const int recordTypeRateTemp = 2;
  static const int recordTypePercentTemp = 3;

  /// §5.10 类型字段：0 暂停注射；1 标准基础率；2 速率临时基础率；3 百分比临时基础率。
  static bool isPauseInfusionType(int recordType) => recordType == recordTypePause;

  /// §5.10 运行状态：0 已结束；1 运行中。
  static bool isRunEnded(int runStatus) => runStatus == 0;

  final PumpWallTime startTime;
  final int recordType;
  final double rateUnitsPerHour;
  final int percent;
  final int runStatus;
  final PumpWallTime endTime;
  final int historyIndex;

  bool get isRunning => runStatus == 1;

  @override
  String toString() {
    return 'BasalSegment{start=$startTime, type=$recordType, '
        'rate=$rateUnitsPerHour U/h, percent=$percent%, run=$runStatus, '
        'end=$endTime, index=$historyIndex}';
  }
}
