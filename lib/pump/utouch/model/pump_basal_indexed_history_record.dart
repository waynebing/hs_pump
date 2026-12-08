import 'pump_wall_time.dart';

/// 基础率 & 临时基础率历史（协议 §4.4.3.2，36 字节）。
class PumpBasalIndexedHistoryRecord {
  PumpBasalIndexedHistoryRecord({
    required this.endTime,
    required this.startTime,
    required this.recordType,
    required this.tempBasalMethod,
    required this.rateUnitsPerHour,
    required this.durationMinutes,
    required this.historyIndex,
  });

  static const int recordTypeStandardBasal = 3;
  static const int recordTypeTempBasal = 4;
  static const int recordTypeBasalStop = 5;
  static const int recordTypeBasalResume = 6;

  static const int tempMethodPercent = 1;
  static const int tempMethodRate = 2;

  final PumpWallTime endTime;
  final PumpWallTime startTime;
  final int recordType;
  final int tempBasalMethod;
  final double rateUnitsPerHour;
  final int durationMinutes;
  final int historyIndex;

  bool get hasChartRate {
    if (recordType == recordTypeTempBasal &&
        tempBasalMethod == tempMethodPercent) {
      return false;
    }
    if (rateUnitsPerHour < 0) {
      return false;
    }
    return recordType == recordTypeStandardBasal ||
        recordType == recordTypeTempBasal ||
        recordType == recordTypeBasalResume;
  }

  int get chartEpochMillis {
    if (startTime.epochMillis > 0) {
      return startTime.epochMillis;
    }
    return endTime.epochMillis;
  }

  String get recordTypeLabel {
    switch (recordType) {
      case recordTypeStandardBasal:
        return '标准基础率';
      case recordTypeTempBasal:
        return '临时基础率';
      case recordTypeBasalStop:
        return '基础率停止';
      case recordTypeBasalResume:
        return '基础率恢复';
      default:
        return 'type=$recordType';
    }
  }

  @override
  String toString() {
    return 'BasalIndexed{start=$startTime, end=$endTime, $recordTypeLabel, '
        'tempMethod=${tempBasalMethod == tempMethodPercent ? '百分比' : '速率'}, '
        'rate=$rateUnitsPerHour U/h, durMin=$durationMinutes, '
        'index=$historyIndex}';
  }
}
