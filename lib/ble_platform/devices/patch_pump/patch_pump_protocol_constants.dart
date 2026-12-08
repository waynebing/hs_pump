/// Patch pump IP01 protocol constants (V1.6, 2026-09-21).
///
/// GATT:
/// - FFF1 Notify: Device → App（应答、主动上报）
/// - FFF2 Write Without Response: App → Device（命令、数据）
///
/// Seq 规则（V1.4 起）:
/// - App 发送从 0x0001 递增，重试复用同一 Seq
/// - 设备主动上报固定 Seq=0x0000（0x08 / 0x20 等）
/// - 充盈/植入/临时基础率/大剂量进度上报回显请求 Seq
/// - 设备应答应回显请求 Seq（调试阶段可通过 [enforceResponseSeqMatch] 暂时跳过校验）
class PatchPumpProtocolConstants {
  PatchPumpProtocolConstants._();

  static const String protocolVersion = 'V1.6';

  static const String serviceUuid = '0000fff0-0000-1000-8000-00805f9b34fb';
  static const String notifyCharacteristic =
      '0000fff1-0000-1000-8000-00805f9b34fb';
  static const String writeCharacteristic =
      '0000fff2-0000-1000-8000-00805f9b34fb';

  static const int sync0 = 0x5A;
  static const int sync1 = 0xA5;
  static const int requestMtu = 247;

  /// 设备主动上报帧 Seq 固定为 0x0000（0x08 周期上报、0x20 事件等）。
  static const int deviceInitiatedSeq = 0x0000;

  /// 协议要求：设备命令应答的 Seq 必须与 App 发送指令的 Seq 相等。
  ///
  /// 调试阶段固件可能未严格遵循，可暂时设为 [false] 跳过校验；
  /// 正式发布 / 联调通过后应恢复为 [true]。
  static const bool enforceResponseSeqMatch = false;

  /// 储药量精确计量上限（U）。超过该值设备上报 [reservoirUnknownSentinel]。
  static const int reservoirPreciseMaxUnits = 50;

  /// 储药量 >50U 时设备上报 0xFFFFFFFF，表示未知/未精确计量。
  /// 解码后不得把该值当作确定药量使用，应改用 [reservoirUnknown] 标志。
  static const int reservoirUnknownSentinel = 0xFFFFFFFF;

  /// 0x08 / 首页：剩余药量低于该阈值（x100）视为药量不足；>50U 走未知标志。
  static const int reservoirLowX100Threshold = 5000;

  /// 0x08 / 首页：电量低于该百分比视为电量不足（0x0001 亦可在 10% 再报一次）。
  static const int batteryLowPercentThreshold = 20;

  /// 0x0001 第二次低电量提醒阈值。
  static const int batteryLowPercentSecondaryThreshold = 10;

  /// 0x08 / 首页：电量低于该百分比视为电量耗尽（失去驱动能力）。
  static const int batteryDepletedPercentThreshold = 5;

  // --- 查询 / 上报类（0x01–0x09） ---

  /// 0x01 查询设备 SN（ASCII，如 HS26080000729）。
  static const int cmdQuerySn = 0x01;

  /// 0x02 查询设备电量（应答 1 字节，0–100%）。
  static const int cmdQueryBattery = 0x02;

  /// 0x03 查询/同步设备时间（UTC 秒，uint32 LE）。
  static const int cmdSyncDeviceTime = 0x03;

  /// 0x04 查询固件版本（ASCII，如 v1.0.0_260101/A1）。
  static const int cmdQueryFirmware = 0x04;

  /// 0x05 查询/主动上报设备状态（3 字节：状态码 + 停止原因事件码）。
  static const int cmdQueryDeviceStatus = 0x05;

  /// V1.4 起灌药状态已合并进 0x05，保留别名便于业务层阅读。
  static const int cmdQueryFillStatus = cmdQueryDeviceStatus;

  /// 0x06 查询累计输注药量（uint32 x100）。
  static const int cmdQueryTotalInfused = 0x06;

  /// 0x07 查询储药量（uint32 x100；>50U 时为 [reservoirUnknownSentinel]，只作未知标志）。
  static const int cmdQueryReservoir = 0x07;

  /// 0x08 设备信息周期上报（Seq=0，20 字节；默认约 5 分钟，低药量时约 1 分钟）。
  static const int cmdDeviceInfoReport = 0x08;

  /// 0x09 停止蜂鸣器。
  static const int cmdStopBuzzer = 0x09;

  // --- 治疗控制类（0x10–0x1E） ---

  /// 0x10 充盈（uint16 电机驱动次数）；进度见 0x15，失败见 0xF1。
  static const int cmdPrime = 0x10;

  /// 0x11 植入（uint16 电机驱动次数）；进度见 0x16，失败见 0xF1。
  static const int cmdInsert = 0x11;

  /// 0x12 输注控制：0x00 停止/暂停，0x01 启动/恢复。
  static const int cmdControlInfusion = 0x12;

  /// 0x13 基础率参数查询/设置（固定 48 段 × 2 字节，共 96 字节）。
  static const int cmdBasalProfile = 0x13;

  /// 0x14 大剂量参数设置（7 字节）。
  static const int cmdBolusParam = 0x14;

  /// 0x15 充盈进度上报（0x00 开始，0x01 完成；错误改由 0xF1 返回）。
  static const int cmdPrimeStatusReport = 0x15;

  /// 0x16 植入进度上报（0x00 开始，0x01 完成；错误改由 0xF1 返回）。
  static const int cmdInsertStatusReport = 0x16;

  /// 0x17 结束设备运行。停机成功与否以随后 0x05 的 status=stopped 为准。
  static const int cmdStopDevice = 0x17;

  /// 0x18 临时基础率参数设置（10 字节：起止时间 + 速率 x100）。
  static const int cmdTempBasalParam = 0x18;

  /// 0x19 临时基础率输注进度上报（0–100%，约 2 秒一次，100 表示结束）。
  static const int cmdTempBasalStatusReport = 0x19;

  /// 0x1A 大剂量输注进度上报（0–100%，约 2 秒一次，100 表示结束）。
  static const int cmdBolusStatusReport = 0x1A;

  /// 0x1B 取消大剂量输注。
  static const int cmdCancelBolus = 0x1B;

  /// 0x1C 取消临时基础率输注。
  static const int cmdCancelTempBasal = 0x1C;

  /// 0x1D 常规大剂量输注速率阈值查询/设置（uint16，U/分钟 x100）。
  static const int cmdRegularBolusRateLimit = 0x1D;

  /// 0x1E 低药量报警阈值查询/设置（uint16，U x100；默认 50U = 5000）。
  static const int cmdReservoirLowLimit = 0x1E;

  // --- 事件 / 历史（0x20–0x25） ---

  /// 0x20 设备事件上报（Seq=0；2 字节事件码 + 1 字节置位/清除标志）。
  static const int cmdDeviceEventReport = 0x20;

  /// 0x21 读取指定区间设备事件历史（分包，包间 0xF0 ACK）。
  static const int cmdQueryDeviceEventHistory = 0x21;

  /// 0x22 读取指定区间输注历史（分包，包间 0xF0 ACK）。
  static const int cmdQueryInfusionHistory = 0x22;

  /// 0x23 读取全部基础率设置记录（分包，包间 0xF0 ACK）。
  static const int cmdQueryBasalSettingHistory = 0x23;

  /// 0x24 读取全部临时基础率设置记录（分包，包间 0xF0 ACK）。
  static const int cmdQueryTempBasalSettingHistory = 0x24;

  /// 0x25 读取全部大剂量设置记录（分包，包间 0xF0 ACK）。
  static const int cmdQueryBolusSettingHistory = 0x25;

  /// 0x21 单条 8 字节；受 MTU 限制一帧最多 29 条（满帧后面还有续包）。
  static const int deviceEventHistoryRecordBytes = 8;
  static const int deviceEventHistoryMaxRecordsPerFrame = 29;

  /// 0x22 常规/方波 24 字节；一帧最多 9 条。
  static const int infusionHistoryRecordBytes = 24;
  static const int infusionHistoryMaxRecordsPerFrame = 9;

  /// 0x23 单条 100 字节（4 字节时间戳 + 96 字节基础率）；一帧最多 2 条。
  static const int basalSettingHistoryRecordBytes = 100;
  static const int basalSettingHistoryMaxRecordsPerFrame = 2;

  /// 0x24 单条 16 字节；受 MTU 限制一帧最多 14 条。
  static const int tempBasalSettingHistoryRecordBytes = 16;
  static const int tempBasalSettingHistoryMaxRecordsPerFrame = 14;

  /// 0x25 单条 12 字节；受 MTU 限制一帧最多 19 条。
  static const int bolusSettingHistoryRecordBytes = 12;
  static const int bolusSettingHistoryMaxRecordsPerFrame = 19;

  /// 满帧表示设备后面通常还有续包，收集侧不能按短空闲立刻结束。
  static bool isFullHistoryFragment({
    required int cmd,
    required int recordCount,
  }) {
    if (cmd == cmdQueryDeviceEventHistory) {
      return recordCount >= deviceEventHistoryMaxRecordsPerFrame;
    }
    if (cmd == cmdQueryInfusionHistory) {
      return recordCount >= infusionHistoryMaxRecordsPerFrame;
    }
    if (cmd == cmdQueryBasalSettingHistory) {
      return recordCount >= basalSettingHistoryMaxRecordsPerFrame;
    }
    if (cmd == cmdQueryTempBasalSettingHistory) {
      return recordCount >= tempBasalSettingHistoryMaxRecordsPerFrame;
    }
    if (cmd == cmdQueryBolusSettingHistory) {
      return recordCount >= bolusSettingHistoryMaxRecordsPerFrame;
    }
    return false;
  }

  // --- 工程 / 维护（0x80–0x84） ---

  /// 0x80 恢复出厂设置。
  static const int cmdFactoryReset = 0x80;

  /// 0x81 重启设备（生产/工程用途，公共版 App 不应使用）。
  static const int cmdReboot = 0x81;

  /// 0x82 单段最大基础率阈值查询/设置（uint16 x100）。
  static const int cmdMaxBasalRateLimit = 0x82;

  /// 0x83 单次最大大剂量阈值查询/设置（uint16 x100）。
  static const int cmdMaxBolusLimit = 0x83;

  /// 0x84 调试数据上报（Seq=0，约 5 秒一次；正式生产版不提供）。
  ///
  /// Data 16 字节：时间戳 / 累计驱动次数 / 累计输注 x100 / 电池电压 mV。
  static const int cmdDebugReport = 0x84;
  static const int debugReportPayloadBytes = 16;

  // --- 传输控制 ---

  /// 0xF0 分包接收 ACK（Seq 与请求帧相同）。
  static const int cmdFragmentAck = 0xF0;

  /// 0xF1 命令执行错误返回（2 字节错误码；充盈/植入失败亦走此命令）。
  static const int cmdError = 0xF1;

  // --- 进程状态（0x15 / 0x16 上报 payload[0]） ---

  /// 进程开始（充盈/植入）。
  static const int processStatusStarted = 0x00;

  /// 进程正常完成。
  static const int processStatusFinished = 0x01;

  /// 0x19 / 0x1A 输注进度完成百分比。
  static const int infusionProgressComplete = 100;

  static bool isInfusionProgressComplete(int percent) =>
      percent >= infusionProgressComplete;

  // --- 设备状态码（0x05 应答 / 0x08 上报 payload 中的状态字段） ---

  /// 0x01 未启用，已自检成功。
  static const int deviceStatusSelfChecked = 0x01;

  /// 0x02 已灌药，未充盈。
  static const int deviceStatusFilledNotPrimed = 0x02;

  /// 0x03 已充盈，未植入。
  static const int deviceStatusPrimedNotInserted = 0x03;

  /// 0x04 已植入。
  static const int deviceStatusInserted = 0x04;

  /// 0x05 输注中。
  static const int deviceStatusInfusing = 0x05;

  /// 0x06 输注暂停。
  static const int deviceStatusInfusionPaused = 0x06;

  /// 0x07 已停止；0x05 应答 bytes[1–2] 携带停止原因事件码（0x07 时有效）。
  static const int deviceStatusStopped = 0x07;

  /// 0x00 院内版；0x01 个人版（0x08 上报 payload[14]）。
  static const int editionHospital = 0x00;
  static const int editionPersonal = 0x01;

  /// 0x20 事件标志：事件清除（可消除事件）。
  static const int eventFlagCleared = 0x00;

  /// 0x20 事件标志：事件发生/置位。
  static const int eventFlagRaised = 0x01;

  // --- 设备事件码（2 字节，V1.5） ---

  /// 0x0001 电池电量低提醒（低于 20% / 10% 上报）。
  static const int eventLowBatteryWarning = 0x0001;

  /// 0x0002 温度过高，温度高于设定阈值。
  static const int eventTemperatureHigh = 0x0002;

  /// 0x0003 温度过低，温度低于设定阈值。
  static const int eventTemperatureLow = 0x0003;

  /// 0x0004 储药量低提醒（低于 [cmdReservoirLowLimit] 预设阈值，默认 50U）。
  static const int eventReservoirLowWarning = 0x0004;

  /// 0x0005 结束设备运行（APP 发起，设备进入停止状态）。
  static const int eventStopDevice = 0x0005;

  /// 0x8001 电量耗尽，电池电量不足，失去驱动能力，低于 5%。
  static const int eventBatteryDepleted = 0x8001;

  /// 0x8002 药量耗尽，药量为 0U。
  static const int eventReservoirEmpty = 0x8002;

  /// 0x8003 设备异常，摆片无反馈。
  static const int eventDeviceChipAbnormal = 0x8003;

  /// 0x8004 管路堵塞，驱动次数、累计剂量异常。
  static const int eventDriveCumulativeAbnormal = 0x8004;

  /// 0x8005 管路堵塞，驱动误差过大告警，低剂量或大剂量误差超过允许范围。
  static const int eventDriveDoseOutOfRange = 0x8005;

  // --- 仅 0x21 历史事件（设置类指令见 0x23/0x24/0x25） ---

  /// 0x1001 时间同步指令。参数：0x00 成功 / 0x01 失败。
  static const int historyEventTimeSync = 0x1001;

  /// 0x1002 APP 下发充盈指令。参数：uint16 充盈次数。
  static const int historyEventPrimeCommand = 0x1002;

  /// 0x1003 执行充盈。参数：0x00 开始 / 0x01 结束 / 0x02 失败。
  static const int historyEventPrimeExecute = 0x1003;

  /// 0x1004 APP 下发植入指令。参数：uint16 植入次数。
  static const int historyEventInsertCommand = 0x1004;

  /// 0x1005 执行植入。参数：0x00 开始 / 0x01 结束 / 0x02 失败。
  static const int historyEventInsertExecute = 0x1005;

  /// 0x1006 结束设备运行。参数：0x00 使用周期到主动结束 / 0x01 APP 发起结束。
  static const int historyEventStopDevice = 0x1006;

  /// 0x1007 输注状态控制。参数：0x00 暂停 / 0x01 启动。
  static const int historyEventInfusionControl = 0x1007;

  /// 0x1008 大剂量输注。参数：0x00 开始 / 0x01 完成 / 0x02 APP 取消 / 0x03 失败。
  static const int historyEventBolusInfusion = 0x1008;

  /// 0x1009 临时基础率输注。参数：0x00 开始 / 0x01 完成 / 0x02 APP 取消 / 0x03 失败。
  static const int historyEventTempBasalInfusion = 0x1009;

  /// 0x100A APP 下发常规大剂量输注速率阈值。参数：uint16 阈值 x100。
  static const int historyEventRegularBolusRateLimit = 0x100A;

  static const int historyParamSuccess = 0x00;
  static const int historyParamFailed = 0x01;
  static const int historyParamStarted = 0x00;
  static const int historyParamFinished = 0x01;
  static const int historyParamExecuteFailed = 0x02;
  static const int historyParamStopByLifecycle = 0x00;
  static const int historyParamStopByApp = 0x01;
  static const int historyParamInfusionPaused = 0x00;
  static const int historyParamInfusionStarted = 0x01;
  static const int historyParamCancelledByApp = 0x02;
  static const int historyParamInfusionFailed = 0x03;

  // --- 输注历史标志（0x22 记录 Byte[0]） ---

  static const int infusionFlagBasal = 0x00;
  static const int infusionFlagTempBasal = 0x01;
  static const int infusionFlagBolusRegular = 0x02;
  static const int infusionFlagBolusSquare = 0x03;
  static const int infusionFlagBolusDual = 0x04;

  // --- 输注结果（0x22 记录 Byte[11] / 双波 Byte[22]） ---

  static const int infusionResultCompleted = 0x00;
  static const int infusionResultInsufficientReservoir = 0x01;
  static const int infusionResultError = 0x02;

  /// 基础率固定 48 个半小时段，每段 uint16 速率 x100，共 96 字节。
  static const int basalFixedSegmentCount = 48;
  static const int basalSegmentDurationSeconds = 1800;
  static const int basalFixedPayloadBytes = basalFixedSegmentCount * 2;

  /// 设备主动上报的命令（Seq=0 或进度回显请求 Seq，不应与 App 等待中的命令应答混淆）。
  static bool isDeviceInitiatedReport(int cmd) =>
      cmd == cmdDeviceInfoReport ||
      cmd == cmdQueryDeviceStatus ||
      cmd == cmdQueryTotalInfused ||
      cmd == cmdQueryReservoir ||
      cmd == cmdPrimeStatusReport ||
      cmd == cmdInsertStatusReport ||
      cmd == cmdTempBasalStatusReport ||
      cmd == cmdBolusStatusReport ||
      cmd == cmdDeviceEventReport ||
      cmd == cmdDebugReport;

  /// 事件码 >= 0x8000 为紧急事件。
  static bool isEmergencyEvent(int eventCode) => eventCode >= 0x8000;

  /// 0x1000 段仅出现在 0x21 历史事件中。
  static bool isHistoryOnlyEvent(int eventCode) =>
      eventCode >= 0x1000 && eventCode < 0x8000;

  static bool isInfusionRunningStatus(int statusCode) =>
      statusCode == deviceStatusInfusing;

  /// 0x02–0x07 均视为已完成灌药（0x01 自检成功除外）。
  static bool isFilledStatus(int statusCode) =>
      statusCode >= deviceStatusFilledNotPrimed &&
      statusCode != deviceStatusSelfChecked;

  /// 线上报原始 uint32 是否为 >50U 哨兵。仅用于解码，业务判断请用未知标志。
  static bool isReservoirUnknown(int reservoirX100) =>
      reservoirX100 == reservoirUnknownSentinel;

  static String commandName(int cmd) => switch (cmd) {
        cmdQuerySn => 'querySn',
        cmdQueryBattery => 'queryBattery',
        cmdSyncDeviceTime => 'syncDeviceTime',
        cmdQueryFirmware => 'queryFirmware',
        cmdQueryDeviceStatus => 'queryDeviceStatus',
        cmdQueryTotalInfused => 'queryTotalInfused',
        cmdQueryReservoir => 'queryReservoir',
        cmdDeviceInfoReport => 'deviceInfoReport',
        cmdStopBuzzer => 'stopBuzzer',
        cmdPrime => 'prime',
        cmdInsert => 'insert',
        cmdControlInfusion => 'controlInfusion',
        cmdBasalProfile => 'basalProfile',
        cmdBolusParam => 'bolusParam',
        cmdPrimeStatusReport => 'primeStatusReport',
        cmdInsertStatusReport => 'insertStatusReport',
        cmdStopDevice => 'stopDevice',
        cmdTempBasalParam => 'tempBasalParam',
        cmdTempBasalStatusReport => 'tempBasalStatusReport',
        cmdBolusStatusReport => 'bolusStatusReport',
        cmdCancelBolus => 'cancelBolus',
        cmdCancelTempBasal => 'cancelTempBasal',
        cmdRegularBolusRateLimit => 'regularBolusRateLimit',
        cmdReservoirLowLimit => 'reservoirLowLimit',
        cmdDeviceEventReport => 'deviceEvent',
        cmdQueryDeviceEventHistory => 'queryDeviceEventHistory',
        cmdQueryInfusionHistory => 'queryInfusionHistory',
        cmdQueryBasalSettingHistory => 'queryBasalSettingHistory',
        cmdQueryTempBasalSettingHistory => 'queryTempBasalSettingHistory',
        cmdQueryBolusSettingHistory => 'queryBolusSettingHistory',
        cmdFactoryReset => 'factoryReset',
        cmdReboot => 'reboot',
        cmdMaxBasalRateLimit => 'maxBasalRateLimit',
        cmdMaxBolusLimit => 'maxBolusLimit',
        cmdDebugReport => 'debugReport',
        cmdFragmentAck => 'fragmentAck',
        cmdError => 'commandError',
        _ => 'unknown',
      };

  static String deviceStatusName(int statusCode) => switch (statusCode) {
        deviceStatusSelfChecked => 'selfChecked',
        deviceStatusFilledNotPrimed => 'filledNotPrimed',
        deviceStatusPrimedNotInserted => 'primedNotInserted',
        deviceStatusInserted => 'inserted',
        deviceStatusInfusing => 'infusing',
        deviceStatusInfusionPaused => 'infusionPaused',
        deviceStatusStopped => 'stopped',
        _ => 'unknown',
      };

  static String eventName(int eventCode) => switch (eventCode) {
        eventLowBatteryWarning => 'lowBatteryWarning',
        eventTemperatureHigh => 'temperatureHigh',
        eventTemperatureLow => 'temperatureLow',
        eventReservoirLowWarning => 'reservoirLowWarning',
        eventStopDevice => 'stopDevice',
        eventBatteryDepleted => 'batteryDepleted',
        eventReservoirEmpty => 'reservoirEmpty',
        eventDeviceChipAbnormal => 'deviceChipAbnormal',
        eventDriveCumulativeAbnormal => 'driveCumulativeAbnormal',
        eventDriveDoseOutOfRange => 'driveDoseOutOfRange',
        historyEventTimeSync => 'timeSyncCommand',
        historyEventPrimeCommand => 'primeCommand',
        historyEventPrimeExecute => 'primeExecute',
        historyEventInsertCommand => 'insertCommand',
        historyEventInsertExecute => 'insertExecute',
        historyEventStopDevice => 'stopDeviceHistory',
        historyEventInfusionControl => 'infusionControl',
        historyEventBolusInfusion => 'bolusInfusion',
        historyEventTempBasalInfusion => 'tempBasalInfusion',
        historyEventRegularBolusRateLimit => 'regularBolusRateLimit',
        _ => 'unknown',
      };

  /// 0x21 历史事件参数语义；数值型参数（次数/阈值）返回 `value`。
  static String historyEventParamName(int eventCode, int param) {
    return switch (eventCode) {
      historyEventTimeSync => switch (param) {
          historyParamSuccess => 'success',
          historyParamFailed => 'failed',
          _ => 'unknown',
        },
      historyEventPrimeExecute || historyEventInsertExecute => switch (param) {
          historyParamStarted => 'started',
          historyParamFinished => 'finished',
          historyParamExecuteFailed => 'failed',
          _ => 'unknown',
        },
      historyEventStopDevice => switch (param) {
          historyParamStopByLifecycle => 'lifecycleExpired',
          historyParamStopByApp => 'cancelledByApp',
          _ => 'unknown',
        },
      historyEventInfusionControl => switch (param) {
          historyParamInfusionPaused => 'paused',
          historyParamInfusionStarted => 'started',
          _ => 'unknown',
        },
      historyEventBolusInfusion ||
      historyEventTempBasalInfusion =>
        switch (param) {
          historyParamStarted => 'started',
          historyParamFinished => 'finished',
          historyParamCancelledByApp => 'cancelledByApp',
          historyParamInfusionFailed => 'failed',
          _ => 'unknown',
        },
      historyEventPrimeCommand ||
      historyEventInsertCommand ||
      historyEventRegularBolusRateLimit =>
        'value',
      _ => 'none',
    };
  }

  /// 0x0000 成功。
  static const int errorSuccess = 0x0000;

  /// 0x0001 XOR8 校验失败。
  static const int errorXor8CheckFailed = 0x0001;

  /// 0x0002 命令码无效或当前状态不允许。
  static const int errorInvalidCmdOrState = 0x0002;

  /// 0x0003 载荷长度 / 字段不合法。
  static const int errorInvalidPayloadOrField = 0x0003;

  /// 0x0004 FCB 位组合不合法。
  static const int errorInvalidFcb = 0x0004;

  /// 0x0005 设备繁忙，稍后重试。
  static const int errorDeviceBusy = 0x0005;

  /// 0x0006 参数错误。
  static const int errorInvalidParameter = 0x0006;

  /// 0x0007 未注药错误。
  static const int errorNotFilled = 0x0007;

  /// 0x0008 设备未充盈，不能执行植入命令。
  static const int errorNotPrimed = 0x0008;

  /// 0x0009 设备未植入，不能执行输注命令。
  static const int errorNotInserted = 0x0009;

  /// 0x000A 充盈失败。
  static const int errorPrimeFailed = 0x000A;

  /// 0x000B 植入失败。
  static const int errorInsertFailed = 0x000B;

  /// 0x000C 无可取消的输注命令（临时基础率、大剂量）。
  static const int errorNoCancellableInfusion = 0x000C;

  /// 0x000D 设备已停止运行，不能执行输注命令。
  static const int errorDeviceStopped = 0x000D;

  static String errorName(int errorCode) => switch (errorCode) {
        errorSuccess => 'success',
        errorXor8CheckFailed => 'xor8CheckFailed',
        errorInvalidCmdOrState => 'invalidCmdOrState',
        errorInvalidPayloadOrField => 'invalidPayloadOrField',
        errorInvalidFcb => 'invalidFcb',
        errorDeviceBusy => 'deviceBusy',
        errorInvalidParameter => 'invalidParameter',
        errorNotFilled => 'notFilled',
        errorNotPrimed => 'notPrimed',
        errorNotInserted => 'notInserted',
        errorPrimeFailed => 'primeFailed',
        errorInsertFailed => 'insertFailed',
        errorNoCancellableInfusion => 'noCancellableInfusion',
        errorDeviceStopped => 'deviceStopped',
        _ => 'unknown',
      };

  static String processStatusName(int statusCode) => switch (statusCode) {
        processStatusStarted => 'started',
        processStatusFinished => 'finished',
        _ => 'unknown',
      };

  static String infusionProgressName(int percent) {
    if (percent <= 0) return 'started';
    if (percent >= infusionProgressComplete) return 'finished';
    return 'inProgress';
  }

  static String infusionFlagName(int flag) => switch (flag) {
        infusionFlagBasal => 'basal',
        infusionFlagTempBasal => 'tempBasal',
        infusionFlagBolusRegular => 'bolusRegular',
        infusionFlagBolusSquare => 'bolusSquare',
        infusionFlagBolusDual => 'bolusDual',
        _ => 'unknown',
      };

  static String infusionResultName(int result) => switch (result) {
        infusionResultCompleted => 'completed',
        infusionResultInsufficientReservoir => 'insufficientReservoir',
        infusionResultError => 'error',
        _ => 'unknown',
      };
}
