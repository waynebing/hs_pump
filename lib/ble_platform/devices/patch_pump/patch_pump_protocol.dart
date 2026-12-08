import 'dart:typed_data';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_frame_codec.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_payload_cipher.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';

/// IP01 V1.6 帧语义解析：在 [PatchPumpFrameCodec] 解码 seq/cmd/payload 之后，
/// 按命令码填充 frameType 及业务字段，供 Transport 事件流消费。
class PatchPumpProtocol {
  const PatchPumpProtocol();

  Map<String, dynamic> parseFrame({
    required Uint8List frame,
    String mac = '',
    String sn = '',
    PatchPumpPayloadCipher cipher = const PatchPumpPlaintextPayloadCipher(),
  }) {
    const codec = PatchPumpFrameCodec();
    final event = <String, dynamic>{
      'type': 'frame',
      'protocolVersion': PatchPumpProtocolConstants.protocolVersion,
      'mac': mac,
      'sn': sn,
      'frameHex': PatchPumpFrameCodec.bytesToHex(frame),
    };
    if (!codec.isValid(frame)) {
      event['frameType'] = 'invalid';
      return event;
    }
    final decoded = codec.decode(frame, cipher);
    final payload = decoded.data;
    final payloadHex = PatchPumpFrameCodec.bytesToHex(payload);
    final deviceInitiated = decoded.seq == PatchPumpProtocolConstants.deviceInitiatedSeq;
    event
      ..['seq'] = decoded.seq
      ..['cmd'] = decoded.cmd
      ..['cmdHex'] = '0x${decoded.cmd.toRadixString(16).padLeft(2, '0')}'
      ..['cmdName'] = PatchPumpProtocolConstants.commandName(decoded.cmd)
      ..['payloadHex'] = payloadHex
      ..['encrypted'] = decoded.encrypted
      ..['fcb'] = decoded.fcb
      ..['deviceInitiated'] = deviceInitiated;
    _enrich(event, decoded.cmd, payload);
    if (decoded.cmd == PatchPumpProtocolConstants.cmdQuerySn && payload.isNotEmpty) {
      final returnedSn = PatchPumpFrameCodec.decodeAsciiPayload(payloadHex);
      if (returnedSn.isNotEmpty) {
        event['sn'] = returnedSn;
      }
    }
    return event;
  }

  void _enrich(Map<String, dynamic> event, int cmd, List<int> payload) {
    switch (cmd) {
      case PatchPumpProtocolConstants.cmdError:
        event['frameType'] = 'error';
        if (payload.length >= 2) {
          final errorCode = _readUint16Le(payload, 0);
          event
            ..['errorCode'] = errorCode
            ..['errorCodeHex'] = '0x${errorCode.toRadixString(16).padLeft(4, '0')}'
            ..['errorName'] = PatchPumpProtocolConstants.errorName(errorCode);
        }
      case PatchPumpProtocolConstants.cmdFragmentAck:
        event['frameType'] = 'fragmentAck';
      case PatchPumpProtocolConstants.cmdDeviceEventReport:
        event['frameType'] = 'deviceEvent';
        if (payload.isNotEmpty) {
          final eventCode = payload.length >= 2 ? _readUint16Le(payload, 0) : payload[0];
          final flag = payload.length >= 3 ? payload[2] : PatchPumpProtocolConstants.eventFlagRaised;
          event
            ..['eventCode'] = eventCode
            ..['eventCodeHex'] = '0x${eventCode.toRadixString(16).padLeft(4, '0')}'
            ..['eventName'] = PatchPumpProtocolConstants.eventName(eventCode)
            ..['eventFlag'] = flag
            ..['eventRaised'] = flag == PatchPumpProtocolConstants.eventFlagRaised
            ..['emergency'] = PatchPumpProtocolConstants.isEmergencyEvent(eventCode);
        }
      case PatchPumpProtocolConstants.cmdPrimeStatusReport:
        _enrichProcessStatus(event, payload, 'primeStatus');
      case PatchPumpProtocolConstants.cmdInsertStatusReport:
        _enrichProcessStatus(event, payload, 'insertStatus');
      case PatchPumpProtocolConstants.cmdTempBasalStatusReport:
        _enrichInfusionProgress(event, payload, 'tempBasalStatus');
      case PatchPumpProtocolConstants.cmdBolusStatusReport:
        _enrichInfusionProgress(event, payload, 'bolusStatus');
      case PatchPumpProtocolConstants.cmdCancelBolus:
        event['frameType'] = 'cancelBolus';
      case PatchPumpProtocolConstants.cmdCancelTempBasal:
        event['frameType'] = 'cancelTempBasal';
      case PatchPumpProtocolConstants.cmdRegularBolusRateLimit:
        event['frameType'] = 'regularBolusRateLimit';
        if (payload.length >= 2) {
          event['regularBolusRateX100'] = _readUint16Le(payload, 0);
        }
      case PatchPumpProtocolConstants.cmdReservoirLowLimit:
        event['frameType'] = 'reservoirLowLimit';
        if (payload.length >= 2) {
          final limitX100 = _readUint16Le(payload, 0);
          event
            ..['reservoirLowX100'] = limitX100
            ..['reservoirLowValue'] = limitX100 / 100.0;
        }
      case PatchPumpProtocolConstants.cmdQueryDeviceStatus:
        event['frameType'] = 'deviceStatus';
        _enrichDeviceStatusPayload(event, payload);
      case PatchPumpProtocolConstants.cmdQuerySn:
        event['frameType'] = 'querySn';
      case PatchPumpProtocolConstants.cmdQueryFirmware:
        event['frameType'] = 'firmware';
      case PatchPumpProtocolConstants.cmdDeviceInfoReport:
        event['frameType'] = 'deviceInfo';
        _enrichDeviceInfo(event, payload);
      case PatchPumpProtocolConstants.cmdQueryBattery:
        event['frameType'] = 'battery';
        if (payload.isNotEmpty) event['batteryPercent'] = payload[0];
      case PatchPumpProtocolConstants.cmdSyncDeviceTime:
        event['frameType'] = 'deviceTime';
        if (payload.length >= 4) {
          event['deviceTimestamp'] = _readUint32Le(payload, 0);
        }
      case PatchPumpProtocolConstants.cmdQueryTotalInfused:
        event['frameType'] = 'totalInfused';
        _enrichX100(event, payload, 'totalInfused');
      case PatchPumpProtocolConstants.cmdQueryReservoir:
        event['frameType'] = 'reservoir';
        _enrichReservoir(event, payload);
      case PatchPumpProtocolConstants.cmdControlInfusion:
        event['frameType'] = 'infusionControl';
        if (payload.isNotEmpty) {
          event
            ..['infusionControl'] = payload[0]
            ..['infusionRunning'] = payload[0] == 0x01;
        }
      case PatchPumpProtocolConstants.cmdBasalProfile:
        event['frameType'] = 'basalProfile';
      case PatchPumpProtocolConstants.cmdBolusParam:
        event['frameType'] = 'bolusParam';
        _enrichBolusParam(event, payload);
      case PatchPumpProtocolConstants.cmdTempBasalParam:
        event['frameType'] = 'tempBasalParam';
        _enrichTempBasalParam(event, payload);
      case PatchPumpProtocolConstants.cmdMaxBasalRateLimit:
        event['frameType'] = 'maxBasalRateLimit';
        if (payload.length >= 2) {
          event['maxBasalRateX100'] = _readUint16Le(payload, 0);
        }
      case PatchPumpProtocolConstants.cmdMaxBolusLimit:
        event['frameType'] = 'maxBolusLimit';
        if (payload.length >= 2) {
          event['maxBolusX100'] = _readUint16Le(payload, 0);
        }
      case PatchPumpProtocolConstants.cmdDebugReport:
        event['frameType'] = 'debugReport';
        _enrichDebugReport(event, payload);
      case PatchPumpProtocolConstants.cmdQueryDeviceEventHistory:
        event['frameType'] = 'deviceEventHistory';
        event['records'] = _parseDeviceEventRecords(payload);
      case PatchPumpProtocolConstants.cmdQueryInfusionHistory:
        event['frameType'] = 'infusionHistory';
        event['records'] = _parseInfusionRecords(payload);
      case PatchPumpProtocolConstants.cmdQueryBasalSettingHistory:
        event['frameType'] = 'basalSettingHistory';
        event['records'] = _parseBasalSettingRecords(payload);
      case PatchPumpProtocolConstants.cmdQueryTempBasalSettingHistory:
        event['frameType'] = 'tempBasalSettingHistory';
        event['records'] = _parseTempBasalSettingRecords(payload);
      case PatchPumpProtocolConstants.cmdQueryBolusSettingHistory:
        event['frameType'] = 'bolusSettingHistory';
        event['records'] = _parseBolusSettingRecords(payload);
      default:
        event['frameType'] = 'response';
    }
  }

  void _enrichProcessStatus(
    Map<String, dynamic> event,
    List<int> payload,
    String frameType,
  ) {
    event['frameType'] = frameType;
    if (payload.isEmpty) return;
    final statusCode = payload[0];
    event
      ..['statusCode'] = statusCode
      ..['statusCodeHex'] = '0x${statusCode.toRadixString(16).padLeft(2, '0')}'
      ..['statusName'] = PatchPumpProtocolConstants.processStatusName(statusCode);
  }

  /// 0x19 / 0x1A：payload[0] 为输注进度 0–100%，到达 100 时结束。
  void _enrichInfusionProgress(
    Map<String, dynamic> event,
    List<int> payload,
    String frameType,
  ) {
    event['frameType'] = frameType;
    if (payload.isEmpty) return;
    final percent = payload[0];
    event
      ..['progressPercent'] = percent
      ..['progressComplete'] =
          PatchPumpProtocolConstants.isInfusionProgressComplete(percent)
      ..['statusCode'] = percent
      ..['statusCodeHex'] = '0x${percent.toRadixString(16).padLeft(2, '0')}'
      ..['statusName'] = PatchPumpProtocolConstants.infusionProgressName(percent);
  }

  /// 0x05 设备状态 payload（3 字节）：
  /// - [0] 状态码 0x01–0x07
  /// - [1–2] 停止原因事件码（状态为 0x01–0x06 时为 0x0000；0x07 时为实际事件码）
  void _enrichDeviceStatusPayload(
    Map<String, dynamic> event,
    List<int> payload,
  ) {
    if (payload.isEmpty) return;
    final statusCode = payload[0];
    event
      ..['deviceStatusCode'] = statusCode
      ..['deviceStatusName'] = PatchPumpProtocolConstants.deviceStatusName(statusCode)
      ..['filled'] = PatchPumpProtocolConstants.isFilledStatus(statusCode)
      ..['infusionRunning'] = PatchPumpProtocolConstants.isInfusionRunningStatus(statusCode);
    if (payload.length >= 3) {
      final stopReason = _readUint16Le(payload, 1);
      event['stopReasonEventCode'] = stopReason;
      if (statusCode == PatchPumpProtocolConstants.deviceStatusStopped && stopReason != 0) {
        event
          ..['stopReasonEventName'] = PatchPumpProtocolConstants.eventName(stopReason)
          ..['stopReasonEmergency'] = PatchPumpProtocolConstants.isEmergencyEvent(stopReason);
      }
    }
  }

  /// 0x08 设备信息 payload（20 字节，设备主动上报 Seq=0）：
  /// - [0–3] 设备 UTC 时间戳
  /// - [4] 电量 0–100
  /// - [5] 设备状态码（同 0x05）
  /// - [6–9] 累计输注 x100
  /// - [10–13] 储药量 x100（>50U 时为 0xFFFFFFFF）
  /// - [14] 版本标志（0x00 院内 / 0x01 个人）
  /// - [15–19] V1.5 保留；若非 0 仍按 V1.4 事件码兼容解析
  void _enrichDeviceInfo(Map<String, dynamic> event, List<int> payload) {
    if (payload.length < 15) return;
    final statusCode = payload[5];
    final reservoirRaw = _readUint32Le(payload, 10);
    event
      ..['deviceTimestamp'] = _readUint32Le(payload, 0)
      ..['batteryPercent'] = payload[4]
      ..['deviceStatusCode'] = statusCode
      ..['deviceStatusName'] = PatchPumpProtocolConstants.deviceStatusName(statusCode)
      ..['totalInfusedX100'] = _readUint32Le(payload, 6)
      ..['totalInfusedValue'] = _readUint32Le(payload, 6) / 100.0
      ..['editionFlag'] = payload[14]
      ..['personalEdition'] = payload[14] == PatchPumpProtocolConstants.editionPersonal
      ..['filled'] = PatchPumpProtocolConstants.isFilledStatus(statusCode)
      ..['infusionRunning'] = PatchPumpProtocolConstants.isInfusionRunningStatus(statusCode);
    _applyReservoirFields(event, reservoirRaw);
    if (payload.length >= 17) {
      final eventCode = _readUint16Le(payload, 15);
      event['stopReasonEventCode'] = eventCode;
      if (eventCode != 0) {
        event
          ..['eventCode'] = eventCode
          ..['eventCodeHex'] = '0x${eventCode.toRadixString(16).padLeft(4, '0')}'
          ..['eventName'] = PatchPumpProtocolConstants.eventName(eventCode)
          ..['emergency'] = PatchPumpProtocolConstants.isEmergencyEvent(eventCode);
        if (statusCode == PatchPumpProtocolConstants.deviceStatusStopped) {
          event
            ..['stopReasonEventName'] = PatchPumpProtocolConstants.eventName(eventCode)
            ..['stopReasonEmergency'] = PatchPumpProtocolConstants.isEmergencyEvent(eventCode);
        }
        if (payload.length >= 18) {
          final flag = payload[17];
          event
            ..['eventFlag'] = flag
            ..['eventRaised'] = flag == PatchPumpProtocolConstants.eventFlagRaised;
        } else {
          event['eventRaised'] = true;
        }
      }
    }
    if (payload.length >= 20) {
      event['reservedHex'] = PatchPumpFrameCodec.bytesToHex(
        Uint8List.fromList(payload.sublist(15, 20)),
      );
    } else if (payload.length > 15) {
      event['reservedHex'] = PatchPumpFrameCodec.bytesToHex(
        Uint8List.fromList(payload.sublist(15)),
      );
    }
  }

  void _enrichReservoir(Map<String, dynamic> event, List<int> payload) {
    if (payload.length < 4) return;
    _applyReservoirFields(event, _readUint32Le(payload, 0));
  }

  /// >50U 的 0xFFFFFFFF 只置 [reservoirUnknown]，不写入确定数字。
  void _applyReservoirFields(Map<String, dynamic> event, int raw) {
    final unknown = PatchPumpProtocolConstants.isReservoirUnknown(raw);
    event['reservoirUnknown'] = unknown;
    if (unknown) {
      event['reservoirX100'] = null;
      event['reservoirValue'] = null;
      return;
    }
    event
      ..['reservoirX100'] = raw
      ..['reservoirValue'] = raw / 100.0;
  }

  void _enrichBolusParam(Map<String, dynamic> event, List<int> payload) {
    if (payload.isEmpty) return;
    event['bolusMode'] = payload[0];
    if (payload.length >= 3) {
      event['doseX100'] = _readUint16Le(payload, 1);
    }
    if (payload.length >= 7) {
      event
        ..['squareDoseX100'] = _readUint16Le(payload, 3)
        ..['squareDurationSec'] = _readUint16Le(payload, 5);
    }
  }

  void _enrichTempBasalParam(Map<String, dynamic> event, List<int> payload) {
    if (payload.length < 10) return;
    event
      ..['startTimestamp'] = _readUint32Le(payload, 0)
      ..['endTimestamp'] = _readUint32Le(payload, 4)
      ..['rateX100'] = _readUint16Le(payload, 8);
  }

  /// 0x84 调试数据（调测阶段 Seq=0 主动上报，约 5 秒一次）：
  /// - [0–3] 设备 UTC 时间戳
  /// - [4–7] 累计驱动次数
  /// - [8–11] 累计输注 x100
  /// - [12–15] 电池电压 mV
  void _enrichDebugReport(Map<String, dynamic> event, List<int> payload) {
    if (payload.length < 12) return;
    final totalInfusedX100 = _readUint32Le(payload, 8);
    event
      ..['deviceTimestamp'] = _readUint32Le(payload, 0)
      ..['totalDriveCount'] = _readUint32Le(payload, 4)
      ..['totalInfusedX100'] = totalInfusedX100
      ..['totalInfusedValue'] = totalInfusedX100 / 100.0;
    if (payload.length >= 16) {
      event['batteryVoltageMv'] = _readUint32Le(payload, 12);
    }
  }

  void _enrichX100(
    Map<String, dynamic> event,
    List<int> payload,
    String prefix,
  ) {
    if (payload.length < 4) return;
    final value = _readUint32Le(payload, 0);
    event
      ..['${prefix}X100'] = value
      ..['${prefix}Value'] = value / 100.0;
  }

  List<Map<String, dynamic>> _parseDeviceEventRecords(List<int> payload) {
    final records = <Map<String, dynamic>>[];
    for (var offset = 0; offset + 8 <= payload.length; offset += 8) {
      final eventCode = _readUint16Le(payload, offset + 4);
      final eventParam = _readUint16Le(payload, offset + 6);
      records.add({
        'timestamp': _readUint32Le(payload, offset),
        'eventCode': eventCode,
        'eventCodeHex': '0x${eventCode.toRadixString(16).padLeft(4, '0')}',
        'eventName': PatchPumpProtocolConstants.eventName(eventCode),
        'emergency': PatchPumpProtocolConstants.isEmergencyEvent(eventCode),
        'historyOnly': PatchPumpProtocolConstants.isHistoryOnlyEvent(eventCode),
        'eventParam': eventParam,
        'eventParamName': PatchPumpProtocolConstants.historyEventParamName(
          eventCode,
          eventParam,
        ),
        'reserved': eventParam,
      });
    }
    return records;
  }

  /// 0x22 输注历史记录，每条 24 字节。
  ///
  /// Byte[0] 输注标志；Byte[9–10] 基础率为速率 x100，大剂量为剂量 x100。
  /// 双波（0x04）可能是完整记录，也可能是「方波部分」记录（Byte[1–11] 占位为 0）。
  List<Map<String, dynamic>> _parseInfusionRecords(List<int> payload) {
    final records = <Map<String, dynamic>>[];
    for (var offset = 0; offset + 24 <= payload.length; offset += 24) {
      final flag = payload[offset];
      final startTimestamp = _readUint32Le(payload, offset + 1);
      final finishTimestamp = _readUint32Le(payload, offset + 5);
      final doseX100 = _readUint16Le(payload, offset + 9);
      final result = payload[offset + 11];
      final record = <String, dynamic>{
        'infusionFlag': flag,
        'infusionFlagName': PatchPumpProtocolConstants.infusionFlagName(flag),
        'startTimestamp': startTimestamp,
        'finishTimestamp': finishTimestamp,
        'doseX100': doseX100,
        'doseValue': doseX100 / 100.0,
        'result': result,
        'resultName': PatchPumpProtocolConstants.infusionResultName(result),
        'ongoing': finishTimestamp == 0,
      };
      if (flag == PatchPumpProtocolConstants.infusionFlagBolusDual) {
        final squareStart = _readUint32Le(payload, offset + 12);
        final squareFinish = _readUint32Le(payload, offset + 16);
        final squareDoseX100 = _readUint16Le(payload, offset + 20);
        final squareResult = payload[offset + 22];
        final regularPartPresent = startTimestamp != 0 || doseX100 != 0;
        final squarePartPresent = squareStart != 0 || squareDoseX100 != 0;
        record
          ..['squareStartTimestamp'] = squareStart
          ..['squareFinishTimestamp'] = squareFinish
          ..['squareDoseX100'] = squareDoseX100
          ..['squareDoseValue'] = squareDoseX100 / 100.0
          ..['squareResult'] = squareResult
          ..['squarePartOnly'] = !regularPartPresent && squarePartPresent
          ..['ongoing'] = regularPartPresent
              ? finishTimestamp == 0
              : squarePartPresent && squareFinish == 0;
      }
      records.add(record);
    }
    return records;
  }

  /// 0x23 基础率设置记录，每条 100 字节：4 字节设置时间 + 96 字节 48 段速率。
  List<Map<String, dynamic>> _parseBasalSettingRecords(List<int> payload) {
    const recordBytes = PatchPumpProtocolConstants.basalSettingHistoryRecordBytes;
    const segmentCount = PatchPumpProtocolConstants.basalFixedSegmentCount;
    final records = <Map<String, dynamic>>[];
    for (var offset = 0; offset + recordBytes <= payload.length; offset += recordBytes) {
      final rates = <int>[];
      for (var index = 0; index < segmentCount; index++) {
        rates.add(_readUint16Le(payload, offset + 4 + index * 2));
      }
      records.add({
        'setTimestamp': _readUint32Le(payload, offset),
        'ratesX100': rates,
      });
    }
    return records;
  }

  /// 0x24 临时基础率设置记录，每条 16 字节。
  List<Map<String, dynamic>> _parseTempBasalSettingRecords(List<int> payload) {
    const recordBytes =
        PatchPumpProtocolConstants.tempBasalSettingHistoryRecordBytes;
    final records = <Map<String, dynamic>>[];
    for (var offset = 0; offset + recordBytes <= payload.length; offset += recordBytes) {
      records.add({
        'setTimestamp': _readUint32Le(payload, offset),
        'startTimestamp': _readUint32Le(payload, offset + 4),
        'endTimestamp': _readUint32Le(payload, offset + 8),
        'rateX100': _readUint16Le(payload, offset + 12),
        'rateValue': _readUint16Le(payload, offset + 12) / 100.0,
        'reserved': _readUint16Le(payload, offset + 14),
      });
    }
    return records;
  }

  /// 0x25 大剂量设置记录，每条 12 字节：4 字节设置时间 + 8 字节参数（Byte[7] 不使用）。
  List<Map<String, dynamic>> _parseBolusSettingRecords(List<int> payload) {
    const recordBytes = PatchPumpProtocolConstants.bolusSettingHistoryRecordBytes;
    final records = <Map<String, dynamic>>[];
    for (var offset = 0; offset + recordBytes <= payload.length; offset += recordBytes) {
      final mode = payload[offset + 4];
      final doseX100 = _readUint16Le(payload, offset + 5);
      final field3 = _readUint16Le(payload, offset + 7);
      final field5 = _readUint16Le(payload, offset + 9);
      final record = <String, dynamic>{
        'setTimestamp': _readUint32Le(payload, offset),
        'bolusMode': mode,
        'doseX100': doseX100,
        'doseValue': doseX100 / 100.0,
        'reserved': payload[offset + 11],
      };
      switch (mode) {
        case 0x01: // 方波：Byte[3–4] 时长秒
          record['squareDurationSec'] = field3;
        case 0x02: // 双波：Byte[3–4] 方波剂量，Byte[5–6] 时长秒
          record
            ..['squareDoseX100'] = field3
            ..['squareDoseValue'] = field3 / 100.0
            ..['squareDurationSec'] = field5;
        default:
          record
            ..['squareDoseX100'] = field3
            ..['squareDurationSec'] = field5;
      }
      records.add(record);
    }
    return records;
  }

  int _readUint16Le(List<int> payload, int offset) => payload[offset] | (payload[offset + 1] << 8);

  int _readUint32Le(List<int> payload, int offset) =>
      payload[offset] | (payload[offset + 1] << 8) | (payload[offset + 2] << 16) | (payload[offset + 3] << 24);
}
