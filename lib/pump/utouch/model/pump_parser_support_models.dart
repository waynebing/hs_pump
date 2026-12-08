export 'package:ecare_health_flutter/pump/common/model/pump_preset_bolus_config.dart';

import '../protocol/pump_protocol_util.dart';

import 'pump_wall_time.dart';

class PumpPairingResult {
  const PumpPairingResult(this.resultCode);

  final int resultCode;

  @override
  String toString() => 'PairingResult{code=0x${PumpProtocolUtil.formatByteHex(resultCode)}}';
}

class PumpLegacyHistoryBatchDone {
  @override
  String toString() => 'HistoryBatchDone{}';
}

class PumpBasalMode {
  const PumpBasalMode(this.modeIndex);

  final int modeIndex;

  @override
  String toString() => 'BasalMode{index=$modeIndex}';
}

class PumpAlarmStatus {
  const PumpAlarmStatus({
    required this.batteryAlarm,
    required this.insulinAlarm,
    required this.tubeAlarm,
    required this.motorAlarm,
    required this.instantAlarmCode,
  });

  final int batteryAlarm;
  final int insulinAlarm;
  final int tubeAlarm;
  final int motorAlarm;
  final int instantAlarmCode;

  @override
  String toString() {
    if (instantAlarmCode >= 0) {
      return 'AlarmStatus{instant=${PumpProtocolUtil.alarmCodeLabel(instantAlarmCode)}}';
    }
    return 'AlarmStatus{battery=$batteryAlarm, insulin=$insulinAlarm, '
        'tube=$tubeAlarm, motor=$motorAlarm}';
  }
}

class PumpSquareWaveBolusStatus {
  const PumpSquareWaveBolusStatus({
    required this.running,
    required this.durationHalfHours,
    required this.doseUnits,
    required this.elapsedSeconds,
  });

  final bool running;
  final int durationHalfHours;
  final double doseUnits;
  final int elapsedSeconds;

  @override
  String toString() {
    return 'SquareWaveBolus{running=$running, dose=$doseUnits U, '
        'duration=${durationHalfHours}x30min, elapsed=${elapsedSeconds}s}';
  }
}

class PumpMaxLimits {
  const PumpMaxLimits({
    required this.maxBolusUnits,
    required this.maxBasalUnitsPerHour,
  });

  final double maxBolusUnits;
  final double maxBasalUnitsPerHour;

  @override
  String toString() {
    return 'MaxLimits{bolus=$maxBolusUnits U, basal=$maxBasalUnitsPerHour U/h}';
  }
}

class PumpAlarmHistoryRecord {
  const PumpAlarmHistoryRecord({
    required this.code,
    required this.time,
    required this.alarmCode,
  });

  final int code;
  final PumpWallTime time;
  final int alarmCode;

  @override
  String toString() {
    return 'AlarmHistory{code=0x${PumpProtocolUtil.formatByteHex(code)}, '
        'time=$time, alarm=${PumpProtocolUtil.alarmCodeLabel(alarmCode)}}';
  }
}

class PumpChangeMedHistoryRecord {
  const PumpChangeMedHistoryRecord({
    required this.code,
    required this.time,
    required this.doseUnits,
    required this.type,
  });

  final int code;
  final PumpWallTime time;
  final double doseUnits;
  final int type;

  @override
  String toString() {
    return 'ChangeMedHistory{code=0x${PumpProtocolUtil.formatByteHex(code)}, '
        'time=$time, dose=$doseUnits U, type=$type}';
  }
}

class PumpTempBasalHistoryRecord {
  const PumpTempBasalHistoryRecord({
    required this.code,
    required this.startTime,
    required this.type,
    required this.displayValue,
    required this.durationMinutes,
    required this.recent5hLayout,
  });

  final int code;
  final PumpWallTime startTime;
  final int type;
  final double displayValue;
  final int durationMinutes;
  final bool recent5hLayout;

  bool get hasChartRate => displayValue >= 0;

  double chartRateUnitsPerHour() => displayValue;

  @override
  String toString() {
    return 'TempBasalHistory{code=0x${PumpProtocolUtil.formatByteHex(code)}, '
        'start=$startTime, type=$type, value=$displayValue, '
        'durMin=$durationMinutes, recent5h=$recent5hLayout}';
  }
}

class PumpAlarmIndexedHistoryRecord {
  const PumpAlarmIndexedHistoryRecord({
    required this.time,
    required this.alarmCode,
    required this.historyIndex,
  });

  final PumpWallTime time;
  final int alarmCode;
  final int historyIndex;

  @override
  String toString() {
    return 'AlarmIndexed{time=$time, '
        'alarm=${PumpProtocolUtil.alarmCodeLabel(alarmCode)}, index=$historyIndex}';
  }
}

class PumpDailyTotalIndexedHistoryRecord {
  const PumpDailyTotalIndexedHistoryRecord({
    required this.date,
    required this.totalUnits,
    required this.normalBolusUnits,
    required this.squareBolusUnits,
    required this.dualBolusUnits,
    required this.basalUnits,
    required this.historyIndex,
  });

  final PumpWallTime date;
  final double totalUnits;
  final double normalBolusUnits;
  final double squareBolusUnits;
  final double dualBolusUnits;
  final double basalUnits;
  final int historyIndex;

  @override
  String toString() {
    return 'DailyTotalIndexed{date=$date, total=$totalUnits U, '
        'normal=$normalBolusUnits, square=$squareBolusUnits, '
        'dual=$dualBolusUnits, basal=$basalUnits, index=$historyIndex}';
  }
}

class PumpHistoryUploadComplete {
  const PumpHistoryUploadComplete({
    required this.reserved,
    required this.flag,
    required this.historyType,
  });

  final int reserved;
  final int flag;
  final int historyType;

  bool get uploadComplete => flag == 0;

  @override
  String toString() {
    return 'HistoryUploadComplete{flag=$flag, '
        'type=${PumpProtocolUtil.indexedHistoryTypeLabel(historyType)}}';
  }
}
