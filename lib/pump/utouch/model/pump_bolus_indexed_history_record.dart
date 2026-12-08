import 'pump_wall_time.dart';

/// 大剂量历史（协议 4.9.3.3，36 字节）。
class PumpBolusIndexedHistoryRecord {
  PumpBolusIndexedHistoryRecord({
    required this.endTime,
    required this.startTime,
    required this.recordType,
    required this.targetUnits,
    required this.actualUnits,
    required this.historyIndex,
  });

  static const int recordTypeNormal = 0;
  static const int recordTypeSquare = 1;
  static const int recordTypeDual = 2;

  final PumpWallTime endTime;
  final PumpWallTime startTime;
  final int recordType;
  final double targetUnits;
  final double actualUnits;
  final int historyIndex;

  String get recordTypeLabel {
    switch (recordType) {
      case recordTypeNormal:
        return '常规大剂量';
      case recordTypeSquare:
        return '方波大剂量';
      case recordTypeDual:
        return '双波大剂量';
      default:
        return 'type=$recordType';
    }
  }

  double get effectiveDoseUnits {
    if (actualUnits > 0) {
      return actualUnits;
    }
    if (targetUnits > 0) {
      return targetUnits;
    }
    return 0;
  }

  int get chartEpochMillis {
    if (endTime.epochMillis > 0) {
      return endTime.epochMillis;
    }
    return startTime.epochMillis;
  }

  @override
  String toString() {
    return 'BolusIndexed{start=$startTime, end=$endTime, $recordTypeLabel, '
        'target=$targetUnits U, actual=$actualUnits U, index=$historyIndex}';
  }
}
