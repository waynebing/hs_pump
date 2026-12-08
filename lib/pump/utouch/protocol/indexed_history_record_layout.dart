/// 协议 4.4.3 各类按索引上传的历史记录固定长度与字段偏移（0x0293 应答 data 区，小端序）。
abstract final class IndexedHistoryRecordLayout {
  /// 0x0293 从机应答 data 前固定 2 字节：[flag][type]（§4.4.2 / §4.4.4）。
  static const int streamHeaderLen = 2;

  static const int alarmRecordLen = 12;
  static const int alarmRecordMinLen = 12;
  static const int alarmTimeOff = 0;
  static const int alarmCodeOff = 7;
  static const int alarmIndexOff = 10;

  static const int basalProfileModRecordLen = 106;
  static const int basalProfileModTimeOff = 0;
  static const int basalProfileModModeOff = 7;
  static const int basalProfileModRatesOff = 8;
  static const int basalProfileModIndexOff = 104;

  static const int settingsModRecordLen = 16;
  static const int settingsModTimeOff = 0;
  static const int settingsModFlagOff = 6;
  static const int settingsModControlOff = 7;
  static const int settingsModValueOff = 8;
  static const int settingsModIndexOff = 12;

  static const int basalRecordLen = 36;
  static const int basalEndTimeOff = 0;
  static const int basalStartTimeOff = 7;
  static const int basalRecordTypeOff = 13;
  static const int basalTempMethodOff = 14;
  static const int basalRateFloatOff = 24;
  static const int basalDurationOff = 28;
  static const int basalIndexOff = 32;

  static const int bolusRecordLen = 36;
  static const int bolusEndTimeOff = 0;
  static const int bolusStartTimeOff = 7;
  static const int bolusRecordTypeOff = 13;
  static const int bolusTargetFloatOff = 16;
  static const int bolusActualFloatOff = 20;
  static const int bolusIndexOff = 32;

  static const int dailyTotalRecordLen = 32;
  static const int dailyDateTimeOff = 0;
  static const int dailyTotalFloatOff = 8;
  static const int dailyNormalBolusFloatOff = 12;
  static const int dailySquareBolusFloatOff = 16;
  static const int dailyDualBolusFloatOff = 20;
  static const int dailyBasalFloatOff = 24;
  static const int dailyIndexOff = 28;

  /// §4.4.3.8 基础率分段历史（32 字节）
  static const int basalSegmentRecordLen = 32;
  static const int basalSegmentStartTimeOff = 0;
  static const int basalSegmentRecordTypeOff = 7;
  static const int basalSegmentRateOff = 8;
  static const int basalSegmentPercentOff = 10;
  static const int basalSegmentRunStatusOff = 12;
  static const int basalSegmentEndTimeOff = 13;
  static const int basalSegmentIndexOff = 28;

  /// §5.10 基础率分段状态（28 字节）
  static const int basalSegmentStatusLen = 28;
}
