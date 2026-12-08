import 'pump_wall_time.dart';

/// §5.10 基础率分段状态（28 字节）。
class PumpBasalSegmentStatus {
  const PumpBasalSegmentStatus({
    required this.startTime,
    required this.recordType,
    required this.rateUnitsPerHour,
    required this.percent,
    required this.runStatus,
    required this.endTime,
  });

  final PumpWallTime startTime;
  /// §5.10 类型：0 暂停 / 1 标准基础率 / 2 速率临时 / 3 百分比临时。
  final int recordType;
  final double rateUnitsPerHour;
  final int percent;
  /// §5.10 运行状态：0 已结束 / 1 运行中。
  final int runStatus;
  final PumpWallTime endTime;

  bool get isRunning => runStatus == 1;

  PumpBasalSegmentStatus copyWith({double? rateUnitsPerHour}) {
    return PumpBasalSegmentStatus(
      startTime: startTime,
      recordType: recordType,
      rateUnitsPerHour: rateUnitsPerHour ?? this.rateUnitsPerHour,
      percent: percent,
      runStatus: runStatus,
      endTime: endTime,
    );
  }

  @override
  String toString() {
    return 'BasalSegmentStatus{start=$startTime, type=$recordType, '
        'rate=$rateUnitsPerHour U/h, run=$runStatus, end=$endTime}';
  }
}
