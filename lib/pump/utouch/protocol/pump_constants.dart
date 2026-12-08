/// uAP_550S 胰岛素泵 BLE 常量（见《uTouchpump_550S_SE通信协议》）。
abstract final class PumpConstants {
  /// 通信服务短 UUID 0x4D35
  static const String serviceUuid = '00004d35-0000-1000-8000-00805f9b34fb';

  /// 通信特征短 UUID 0xFFE8（Read & Write & Notify）
  static const String characteristicUuid =
      '0000ffe8-0000-1000-8000-00805f9b34fb';

  static const String descriptorUuid =
      '00002902-0000-1000-8000-00805f9b34fb';

  static const int header = 0x7e7e;
  static const int tail = 0x2e2e;
  static const int resHost = 0xf1;

  /// 泵侧应答预留字节（与主机 0xf1 区分）
  static const int resPump = 0xf2;

  static const int cmdPairRequest = 0x1010;
  static const int cmdPairCode = 0x1030;
  static const int cmdHostDisconnect = 0x0105;

  static const int cmdHistoryLargeBolus = 0x0131;
  static const int cmdHistoryTempBasal = 0x0a31;
  static const int cmdHistoryChangeMed = 0x0831;
  static const int cmdHistoryDailyTotal = 0x0231;
  static const int cmdHistoryAlarm = 0x0531;
  static const int cmdHistoryDone = 0xf131;
  static const int cmdHistoryRecentBolus2h = 0x0631;
  static const int cmdHistoryRecentTemp5h = 0x0133;

  /// §4.4.1 历史条数索引（含基础率&临时基础率条数）
  static const int cmdQueryHistoryIndex = 0x0283;

  /// §4.4.2 按索引导出；type=1 为 §4.4.3.2 标准/临时基础率历史（36 字节/条）
  static const int cmdQueryHistoryFromIndex = 0x0293;

  static const int cmdQueryDeliveryStatus = 0x0303;
  /// §5.2 查询基本状态（百分位基础率字段，用于电量/药量/日总量等）
  static const int cmdQueryBasicStatus = 0x0a02;
  /// 查询当前运行基础率（千分位，U/h×1000）
  static const int cmdQueryCurrentBasalRate = 0x0264;
  static const int cmdQueryAlarmStatus = 0x0206;

  /// 5.5 当前方波大剂量状态
  static const int cmdQuerySquareWaveBolusStatus = 0x0702;

  /// 5.6 当前百分比临时基础率状态
  static const int cmdQueryPercentTempBasalStatus = 0x0502;

  /// 5.7 当前绝对值临时基础率状态
  static const int cmdQueryAbsoluteTempBasalStatus = 0x0d02;

  static const int cmdQueryMaxLimits = 0x0532;
  static const int cmdQueryBasalProfile = 0x0273;
  static const int cmdQueryBasalMode = 0x0c32;
  /// §5.10 基础率分段状态
  static const int cmdQueryBasalSegmentStatus = 0x02b3;
  static const int cmdSetBasalProfile48 = 0x0243;
  static const int cmdSetPresetBolus = 0x0253;
  static const int cmdGetPresetBolus = 0x0263;

  /// 7.6 控制泵暂停/恢复输注
  static const int cmdControlInfusionPause = 0x02E3;

  static const int cmdGetPumpTime = 0x0a32;
  static const int cmdSetPumpTime = 0x0a33;

  /// 混淆密钥长度（读特征）
  static const int obfuscatedKeyLen = 64;

  /// AES-128 密钥长度
  static const int aesKeyLen = 16;
}
