import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_security_context.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_command_runner.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_protocol_mapper.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_record_mapper.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/common/persistence/pump_record_repository.dart';

/// 连接后开机同步（bootstrap）返回的设备快照数据。
class PatchPumpBootstrapData {
  const PatchPumpBootstrapData({
    required this.sn,
    required this.firmwareVersion,
    required this.batteryPercent,
    required this.deviceStatusCode,
    required this.filled,
    required this.totalInfusedX100,
    required this.infusionRunning,
    this.reservoirX100,
    this.reservoirUnknown = false,
    this.basalRead,
    this.deviceTimestamp,
    this.personalEdition,
  });

  final String sn;
  final String firmwareVersion;
  final int batteryPercent;
  final int deviceStatusCode;
  final bool filled;
  final int totalInfusedX100;
  final int? reservoirX100;
  final bool reservoirUnknown;
  final bool infusionRunning;
  final PatchPumpBasalDecodeResult? basalRead;
  final int? deviceTimestamp;
  final bool? personalEdition;
}

/// 设备状态查询结果（0x05）。
class PatchPumpDeviceStatus {
  const PatchPumpDeviceStatus({
    required this.deviceStatusCode,
    required this.filled,
    required this.infusionRunning,
  });

  final int deviceStatusCode;
  final bool filled;
  final bool infusionRunning;
}

/// 0x84 调试数据上报（调测阶段设备主动上报，正式生产版不提供）。
class PatchPumpDebugReport {
  const PatchPumpDebugReport({
    required this.deviceTimestamp,
    required this.totalDriveCount,
    required this.totalInfusedX100,
    this.batteryVoltageMv,
  });

  final int deviceTimestamp;
  final int totalDriveCount;
  final int totalInfusedX100;
  final int? batteryVoltageMv;

  factory PatchPumpDebugReport.fromEvent(Map<String, dynamic> event) {
    final timestamp = event['deviceTimestamp'];
    final driveCount = event['totalDriveCount'];
    final infused = event['totalInfusedX100'];
    if (timestamp is! int || driveCount is! int || infused is! int) {
      throw const FormatException('debug report fields missing');
    }
    final voltage = event['batteryVoltageMv'];
    return PatchPumpDebugReport(
      deviceTimestamp: timestamp,
      totalDriveCount: driveCount,
      totalInfusedX100: infused,
      batteryVoltageMv: voltage is int ? voltage : null,
    );
  }
}

/// 贴敷泵 IP01 协议命令封装层（V1.6）。
///
/// 对外提供按业务语义组织的 BLE 指令接口；每条命令经 [PatchPumpCommandRunner]
/// 串行下发并等待应答。调用方需保证蓝牙会话已就绪。
///
/// [PatchPumpFrameMode.plain] 为默认明文帧；[PatchPumpFrameMode.encrypted] 需已配置加密密钥。
class PatchPumpRepository {
  const PatchPumpRepository({
    required PatchPumpCommandRunner runner,
    required PatchPumpProtocolMapper mapper,
  })  : _runner = runner,
        _mapper = mapper;

  final PatchPumpCommandRunner _runner;
  final PatchPumpProtocolMapper _mapper;

  /// 开机同步：依次查询 SN、同步时间、固件、电量、设备状态、累计输注、储药量，
  /// 并尝试读取当前基础率方案（读取失败不影响整体结果）。
  ///
  /// [now] 用于写入设备的 UTC 时间（0x03）。
  /// [mode] 帧模式，默认明文。
  Future<PatchPumpBootstrapData> bootstrap(
    DateTime now, {
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final sn = await querySn(mode: mode);
    final deviceTimestamp = await syncDeviceTime(now, mode: mode);
    final firmwareVersion = await queryFirmware(mode: mode);
    final batteryPercent = await queryBatteryPercent(mode: mode);
    final status = await queryDeviceStatus(mode: mode);
    final totalInfusedX100 = await queryTotalInfusedX100(mode: mode);
    final reservoir = await queryReservoir(mode: mode);

    PatchPumpBasalDecodeResult? basalRead;
    try {
      basalRead = await queryBasalProfile(mode: mode);
    } on Object {
      // Optional read; bootstrap remains usable without complete basal data.
    }

    return PatchPumpBootstrapData(
      sn: sn,
      firmwareVersion: firmwareVersion,
      batteryPercent: batteryPercent,
      deviceStatusCode: status.deviceStatusCode,
      filled: status.filled,
      totalInfusedX100: totalInfusedX100,
      reservoirX100: reservoir.amountX100,
      reservoirUnknown: reservoir.unknown,
      infusionRunning: status.infusionRunning,
      basalRead: basalRead,
      deviceTimestamp: deviceTimestamp,
    );
  }

  /// 查询设备 SN（0x01）。
  ///
  /// [mode] 帧模式，默认明文。
  Future<String> querySn({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final response = await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdQuerySn,
    );
    final fromEvent = (response.event['sn'] as String?)?.trim();
    if (fromEvent != null && fromEvent.isNotEmpty) return fromEvent;
    return _mapper.decodeAscii(response.payloadHex);
  }

  /// 同步设备 UTC 时间（0x03 写入）。
  ///
  /// 返回设备应答中的 Unix 秒；应答未带时间戳时回退为写入值。
  /// [mode] 帧模式，默认明文。
  Future<int> syncDeviceTime(
    DateTime now, {
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final unix = now.millisecondsSinceEpoch ~/ Duration.millisecondsPerSecond;
    final response = await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdSyncDeviceTime,
      payloadHex: _mapper.encodeUint32(unix),
    );
    return response.event['deviceTimestamp'] as int? ?? unix;
  }

  /// 查询设备当前 UTC 时间戳（0x03，无 payload 时为查询）。
  ///
  /// 返回 Unix 秒（uint32）。
  /// [mode] 帧模式，默认明文。
  Future<int> queryDeviceTime({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final response = await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdSyncDeviceTime,
    );
    final ts = response.event['deviceTimestamp'];
    if (ts is int) return ts;
    return _decodeUint32(response.payloadHex);
  }

  /// 查询固件版本（0x04）。
  ///
  /// [mode] 帧模式，默认明文。
  Future<String> queryFirmware({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final response = await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdQueryFirmware,
    );
    return _mapper.decodeAscii(response.payloadHex);
  }

  /// 查询电量百分比（0x02）。
  ///
  /// [mode] 帧模式，默认明文。
  Future<int> queryBatteryPercent({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final response = await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdQueryBattery,
    );
    return _requiredInt(response.event, 'batteryPercent');
  }

  /// 查询累计输注量（0x06），返回 x100 整数。
  ///
  /// [mode] 帧模式，默认明文。
  Future<int> queryTotalInfusedX100({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final response = await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdQueryTotalInfused,
    );
    return _requiredInt(response.event, 'totalInfusedX100');
  }

  /// 查询设备状态（0x05）：状态码、是否已灌药、是否正在输注。
  ///
  /// [mode] 帧模式，默认明文。
  Future<PatchPumpDeviceStatus> queryDeviceStatus({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final response = await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdQueryDeviceStatus,
    );
    return PatchPumpDeviceStatus(
      deviceStatusCode: _requiredInt(response.event, 'deviceStatusCode'),
      filled: _requiredBool(response.event, 'filled'),
      infusionRunning: _requiredBool(response.event, 'infusionRunning'),
    );
  }

  /// 查询设备状态码（0x05）。
  ///
  /// 返回 0x01–0x07，见 [PatchPumpProtocolConstants.deviceStatusName]。
  /// [mode] 帧模式，默认明文。
  Future<int> queryDeviceStatusCode({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    return (await queryDeviceStatus(mode: mode)).deviceStatusCode;
  }

  /// 刷新设备运行数据：电量、状态、累计输注、储药量（0x02 / 0x05 / 0x06 / 0x07）。
  ///
  /// [mode] 帧模式，默认明文。
  Future<PatchPumpDeviceRefreshData> refreshDeviceStatus({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final batteryPercent = await queryBatteryPercent(mode: mode);
    final status = await queryDeviceStatus(mode: mode);
    final totalInfusedX100 = await queryTotalInfusedX100(mode: mode);
    final reservoir = await queryReservoir(mode: mode);
    return PatchPumpDeviceRefreshData(
      batteryPercent: batteryPercent,
      deviceStatusCode: status.deviceStatusCode,
      filled: status.filled,
      totalInfusedX100: totalInfusedX100,
      reservoirX100: reservoir.amountX100,
      reservoirUnknown: reservoir.unknown,
      infusionRunning: status.infusionRunning,
    );
  }

  /// 读取设备当前基础率方案（0x13 查询）。
  ///
  /// V1.5 固定 48 个半小时段，每段 uint16 速率 x100（共 96 字节）。
  /// [mode] 帧模式，默认明文。
  Future<PatchPumpBasalDecodeResult> queryBasalProfile({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final response = await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdBasalProfile,
    );
    if (response.payloadHex.isEmpty) {
      throw const FormatException('basal profile response empty');
    }
    return _mapper.decodeBasalPayload(response.payloadHex);
  }

  /// 下发基础率方案到设备（0x13 设置）。
  ///
  /// [profile] 48 段基础率配置，经 [PatchPumpProtocolMapper] 编码为 96 字节 payload。
  /// [mode] 帧模式，默认明文。
  Future<void> applyBasalProfile(
    PatchPumpBasalProfile profile, {
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdBasalProfile,
      payloadHex: _mapper.encodeBasalPayload(profile),
    );
  }

  /// 设置临时基础率参数（0x18）。
  ///
  /// [start] / [end] 临时基础率起止 UTC 时间。
  /// [rateX100] 临时速率，保留两位小数（整数 x100，如 150 表示 1.50 U/h）。
  /// [mode] 帧模式，默认明文。
  Future<void> sendTempBasalParam({
    required DateTime start,
    required DateTime end,
    required int rateX100,
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdTempBasalParam,
      payloadHex: _mapper.encodeTempBasal(
        start: start,
        end: end,
        rateX100: rateX100,
      ),
    );
  }

  /// 下发充盈指令（0x10）。
  ///
  /// [motorSteps] 充盈电机驱动次数（uint16）。进度由设备 0x15 上报，失败走 0xF1。
  /// [mode] 帧模式，默认明文。
  Future<void> startPrime(
    int motorSteps, {
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdPrime,
      payloadHex: _mapper.encodeUint16(motorSteps),
    );
  }

  /// 下发植入指令（0x11）。
  ///
  /// [motorSteps] 植入电机驱动次数（uint16）。进度由设备 0x16 上报，失败走 0xF1。
  /// [mode] 帧模式，默认明文。
  Future<void> startInsert(
    int motorSteps, {
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdInsert,
      payloadHex: _mapper.encodeUint16(motorSteps),
    );
  }

  /// 输注控制（0x12）：启动/恢复或停止/暂停输注。
  ///
  /// [enabled] true=启动(0x01)，false=停止/暂停(0x00)。
  /// [mode] 帧模式，默认明文。
  Future<void> setInfusionEnabled(
    bool enabled, {
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdControlInfusion,
      payloadHex: enabled ? '01' : '00',
    );
  }

  /// 结束设备运行（0x17）。是否停机成功看后续 0x05 的 status=stopped，不看本指令应答。
  ///
  /// [mode] 帧模式，默认明文。
  Future<void> stopDevice({PatchPumpFrameMode mode = PatchPumpFrameMode.plain}) async {
    await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdStopDevice,
    );
  }

  /// 下发大剂量参数（0x14）：常规 / 方波 / 双波。
  ///
  /// [request] 含输注方式、剂量 x100、方波剂量与时长等，见 [PatchPumpBolusRequest]。
  /// [mode] 帧模式，默认明文。
  Future<void> sendBolusParameter(
    PatchPumpBolusRequest request, {
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdBolusParam,
      payloadHex: _mapper.encodeBolus(request),
    );
  }

  /// 取消当前大剂量输注（0x1B）。无可取消输注时设备返回 0xF1 / 0x000C。
  ///
  /// [mode] 帧模式，默认明文。
  Future<void> cancelBolus({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    await _execute(mode: mode, cmd: PatchPumpProtocolConstants.cmdCancelBolus);
  }

  /// 取消当前临时基础率输注（0x1C）。无可取消输注时设备返回 0xF1 / 0x000C。
  ///
  /// [mode] 帧模式，默认明文。
  Future<void> cancelTempBasal({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdCancelTempBasal,
    );
  }

  /// 查询常规大剂量输注速率阈值（0x1D），单位 U/分钟 x100。
  ///
  /// [mode] 帧模式，默认明文。
  Future<int> queryRegularBolusRateX100({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final response = await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdRegularBolusRateLimit,
    );
    return response.event['regularBolusRateX100'] as int? ??
        _decodeUint16(response.payloadHex);
  }

  /// 设置常规大剂量输注速率阈值（0x1D），单位 U/分钟 x100。
  ///
  /// [rateX100] uint16，例如 200 表示 2.00 U/分钟。
  /// [mode] 帧模式，默认明文。
  Future<void> setRegularBolusRateLimit(
    int rateX100, {
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdRegularBolusRateLimit,
      payloadHex: _mapper.encodeUint16(rateX100),
    );
  }

  /// 查询低药量报警阈值（0x1E），单位 U x100。
  ///
  /// 无 payload 为查询；默认 50U（5000）。
  /// [mode] 帧模式，默认明文。
  Future<int> queryReservoirLowLimitX100({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final response = await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdReservoirLowLimit,
    );
    return response.event['reservoirLowX100'] as int? ??
        _decodeUint16(response.payloadHex);
  }

  /// 设置低药量报警阈值（0x1E），单位 U x100。
  ///
  /// [limitX100] uint16，例如 5000 表示 50.00 U。
  /// [mode] 帧模式，默认明文。
  Future<void> setReservoirLowLimit(
    int limitX100, {
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdReservoirLowLimit,
      payloadHex: _mapper.encodeUint16(limitX100),
    );
  }

  /// 停止蜂鸣器（0x09）。
  ///
  /// [mode] 帧模式，默认明文。
  Future<void> stopBuzzer({PatchPumpFrameMode mode = PatchPumpFrameMode.plain}) async {
    await _execute(mode: mode, cmd: PatchPumpProtocolConstants.cmdStopBuzzer);
  }

  /// 读取指定时间区间的设备事件历史（0x21）并落本地 SQLite。
  ///
  /// 返回设备应答映射后的记录（不按绑定时间裁剪）。无应答时为空列表。
  Future<List<Map<String, dynamic>>> syncDeviceEventHistory({
    required String pumpSn,
    required DateTime start,
    required DateTime end,
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
    bool needUpload = false,
  }) async {
    if (pumpSn.isEmpty) return const [];
    final protocolRecords = await _fetchDeviceEventHistoryProtocol(
      start: start,
      end: end,
      mode: mode,
    );
    if (protocolRecords.isEmpty) return const [];
    final alerts = PatchPumpRecordMapper.alertsFromDeviceEventRecords(
      protocolRecords,
    );
    if (alerts.isEmpty) return const [];
    await PumpRecordRepository.instance.saveAlertRecords(
      pumpSn: pumpSn,
      records: alerts,
      needUpload: needUpload,
    );
    return alerts;
  }

  /// 读取指定时间区间的输注历史（0x22）并落本地 SQLite（与联影泵基础率/大剂量表一致）。
  Future<void> syncInfusionHistory({
    required String pumpSn,
    required DateTime start,
    required DateTime end,
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
    bool needUpload = false,
  }) async {
    if (pumpSn.isEmpty) return;
    final protocolRecords = await _fetchInfusionHistoryProtocol(
      start: start,
      end: end,
      mode: mode,
    );
    if (protocolRecords.isEmpty) return;
    final basalMaps = <Map<String, dynamic>>[];
    final bolusMaps = <Map<String, dynamic>>[];
    for (final record in protocolRecords) {
      final basal = PatchPumpRecordMapper.basalFromInfusion(record);
      if (basal != null) {
        basalMaps.add(basal);
        continue;
      }
      final bolus = PatchPumpRecordMapper.bolusFromInfusion(record);
      if (bolus != null) {
        bolusMaps.add(bolus);
      }
    }
    if (basalMaps.isNotEmpty) {
      await PumpRecordRepository.instance.saveBasalRecords(
        {'pumpSN': pumpSn, 'records': basalMaps},
        needUpload: needUpload,
      );
    }
    if (bolusMaps.isNotEmpty) {
      await PumpRecordRepository.instance.saveBolusRecords(
        {'pumpSN': pumpSn, 'records': bolusMaps},
        needUpload: needUpload,
      );
    }
  }

  /// 读取全部基础率设置记录（0x23）。
  ///
  /// 分包收集，返回解析后的设置记录（含设置时间戳与 48 段速率）。无记录时为空列表。
  Future<List<Map<String, dynamic>>> queryBasalSettingHistory({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final responses = await _executeCollecting(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdQueryBasalSettingHistory,
    );
    return _collectProtocolRecords(responses);
  }

  /// 读取全部临时基础率设置记录（0x24）。
  Future<List<Map<String, dynamic>>> queryTempBasalSettingHistory({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final responses = await _executeCollecting(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdQueryTempBasalSettingHistory,
    );
    return _collectProtocolRecords(responses);
  }

  /// 读取全部大剂量设置记录（0x25）。
  Future<List<Map<String, dynamic>>> queryBolusSettingHistory({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final responses = await _executeCollecting(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdQueryBolusSettingHistory,
    );
    return _collectProtocolRecords(responses);
  }

  Future<List<Map<String, dynamic>>> _fetchDeviceEventHistoryProtocol({
    required DateTime start,
    required DateTime end,
    required PatchPumpFrameMode mode,
  }) async {
    final responses = await _executeCollecting(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdQueryDeviceEventHistory,
      payloadHex: _mapper.encodeTimeRange(start, end),
    );
    return _collectProtocolRecords(responses);
  }

  Future<List<Map<String, dynamic>>> _fetchInfusionHistoryProtocol({
    required DateTime start,
    required DateTime end,
    required PatchPumpFrameMode mode,
  }) async {
    final responses = await _executeCollecting(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdQueryInfusionHistory,
      payloadHex: _mapper.encodeTimeRange(start, end),
    );
    return _collectProtocolRecords(responses);
  }

  List<Map<String, dynamic>> _collectProtocolRecords(
    List<PatchPumpCommandResponse> responses,
  ) {
    final records = <Map<String, dynamic>>[];
    for (final response in responses) {
      final raw = response.event['records'];
      if (raw is! List) continue;
      for (final item in raw) {
        if (item is Map) {
          records.add(Map<String, dynamic>.from(item));
        }
      }
    }
    return records;
  }

  /// 查询是否已灌药（0x05 别名，读 [filled] 字段）。
  ///
  /// 返回 true 表示设备状态 >= 已灌药未充盈。
  /// [mode] 帧模式，默认明文。
  Future<bool> queryFillStatus({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    return (await queryDeviceStatus(mode: mode)).filled;
  }

  /// 查询当前储药量（0x07）。
  ///
  /// ≤50U 返回确定的 x100 整数；>50U 仅置 [PatchPumpReservoirReading.unknown]。
  /// [mode] 帧模式，默认明文。
  Future<PatchPumpReservoirReading> queryReservoir({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final reservoir = await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdQueryReservoir,
    );
    return PatchPumpReservoirReading.fromEvent(reservoir.event);
  }

  /// 查询单段最大基础率阈值（0x82）。
  ///
  /// 返回 uint16 速率 x100。
  /// [mode] 帧模式，默认明文。
  Future<int> queryMaxBasalRateX100({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final response = await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdMaxBasalRateLimit,
    );
    return response.event['maxBasalRateX100'] as int? ??
        _decodeUint16(response.payloadHex);
  }

  /// 查询单次最大大剂量阈值（0x83）。
  ///
  /// 返回 uint16 剂量 x100。
  /// [mode] 帧模式，默认明文。
  Future<int> queryMaxBolusX100({
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final response = await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdMaxBolusLimit,
    );
    return response.event['maxBolusX100'] as int? ??
        _decodeUint16(response.payloadHex);
  }

  /// 设置单段最大基础率阈值（0x82）。
  ///
  /// [maxRateX100] uint16 速率 x100。
  /// [mode] 帧模式，默认明文。
  Future<void> setMaxBasalRateLimit(
    int maxRateX100, {
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdMaxBasalRateLimit,
      payloadHex: _mapper.encodeUint16(maxRateX100),
    );
  }

  /// 设置单次最大大剂量阈值（0x83）。
  ///
  /// [maxBolusX100] uint16 剂量 x100。
  /// [mode] 帧模式，默认明文。
  Future<void> setMaxBolusLimit(
    int maxBolusX100, {
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    await _execute(
      mode: mode,
      cmd: PatchPumpProtocolConstants.cmdMaxBolusLimit,
      payloadHex: _mapper.encodeUint16(maxBolusX100),
    );
  }

  /// 恢复出厂设置（0x80）。
  ///
  /// [mode] 帧模式，默认明文。
  Future<void> factoryReset({PatchPumpFrameMode mode = PatchPumpFrameMode.plain}) async {
    await _execute(mode: mode, cmd: PatchPumpProtocolConstants.cmdFactoryReset);
  }

  Future<PatchPumpCommandResponse> _execute({
    required int cmd,
    String? payloadHex,
    required PatchPumpFrameMode mode,
  }) {
    switch (mode) {
      case PatchPumpFrameMode.plain:
        return _runner.executePlain(cmd: cmd, payloadHex: payloadHex);
      case PatchPumpFrameMode.encrypted:
        return _runner.executeEncrypted(cmd: cmd, payloadHex: payloadHex);
    }
  }

  Future<List<PatchPumpCommandResponse>> _executeCollecting({
    required int cmd,
    String? payloadHex,
    required PatchPumpFrameMode mode,
  }) {
    switch (mode) {
      case PatchPumpFrameMode.plain:
        return _runner.executePlainCollecting(cmd: cmd, payloadHex: payloadHex);
      case PatchPumpFrameMode.encrypted:
        return _runner.executeEncryptedCollecting(
          cmd: cmd,
          payloadHex: payloadHex,
        );
    }
  }

  int _decodeStatusFromPayload(String payloadHex) {
    final bytes = PatchPumpProtocolMapper.hexToBytes(payloadHex);
    if (bytes.isEmpty) {
      throw const FormatException('device status payload missing');
    }
    return bytes[0];
  }

  String _encodeUint16(int value) {
    if (value < 0 || value > 0xffff) {
      throw RangeError.range(value, 0, 0xffff, 'value');
    }
    final low = value & 0xff;
    final high = (value >> 8) & 0xff;
    return '${low.toRadixString(16).padLeft(2, '0')}'
        '${high.toRadixString(16).padLeft(2, '0')}';
  }

  int _decodeUint16(String payloadHex) {
    final bytes = PatchPumpProtocolMapper.hexToBytes(payloadHex);
    if (bytes.length < 2) throw const FormatException('uint16 payload missing');
    return bytes[0] | (bytes[1] << 8);
  }

  int _decodeUint32(String payloadHex) {
    final bytes = PatchPumpProtocolMapper.hexToBytes(payloadHex);
    if (bytes.length < 4) throw const FormatException('uint32 payload missing');
    return bytes[0] | (bytes[1] << 8) | (bytes[2] << 16) | (bytes[3] << 24);
  }

  static int _requiredInt(Map<String, dynamic> event, String key) {
    final value = event[key];
    if (value is int) return value;
    throw FormatException('response field $key missing');
  }

  static bool _requiredBool(Map<String, dynamic> event, String key) {
    final value = event[key];
    if (value is bool) return value;
    throw FormatException('response field $key missing');
  }
}
