import 'dart:typed_data';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_frame_codec.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_protocol_mapper.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = PatchPumpFrameCodec();
  const protocol = PatchPumpProtocol();
  const mapper = PatchPumpProtocolMapper();

  group('V1.6 命令码与常量', () {
    test('协议版本与新增低药量报警阈值', () {
      expect(PatchPumpProtocolConstants.protocolVersion, 'V1.6');
      expect(PatchPumpProtocolConstants.cmdReservoirLowLimit, 0x1E);
      expect(
        PatchPumpProtocolConstants.commandName(
          PatchPumpProtocolConstants.cmdReservoirLowLimit,
        ),
        'reservoirLowLimit',
      );
      expect(PatchPumpProtocolConstants.errorInsertFailed, 0x000B);
      expect(PatchPumpProtocolConstants.errorDeviceStopped, 0x000D);
    });
  });

  group('V1.5 命令码与常量', () {
    test('协议版本与新增命令', () {
      expect(PatchPumpProtocolConstants.protocolVersion, 'V1.6');
      expect(PatchPumpProtocolConstants.cmdCancelBolus, 0x1B);
      expect(PatchPumpProtocolConstants.cmdCancelTempBasal, 0x1C);
      expect(PatchPumpProtocolConstants.cmdRegularBolusRateLimit, 0x1D);
      expect(PatchPumpProtocolConstants.cmdQueryBasalSettingHistory, 0x23);
      expect(PatchPumpProtocolConstants.cmdQueryTempBasalSettingHistory, 0x24);
      expect(PatchPumpProtocolConstants.cmdQueryBolusSettingHistory, 0x25);
      expect(PatchPumpProtocolConstants.cmdDebugReport, 0x84);
      expect(PatchPumpProtocolConstants.eventStopDevice, 0x0005);
      expect(
        PatchPumpProtocolConstants.errorName(
          PatchPumpProtocolConstants.errorNoCancellableInfusion,
        ),
        'noCancellableInfusion',
      );
      expect(
        PatchPumpProtocolConstants.errorName(
          PatchPumpProtocolConstants.errorNotPrimed,
        ),
        'notPrimed',
      );
      expect(
        PatchPumpProtocolConstants.errorName(
          PatchPumpProtocolConstants.errorDeviceStopped,
        ),
        'deviceStopped',
      );
    });

    test('新历史指令满帧判定', () {
      expect(
        PatchPumpProtocolConstants.isFullHistoryFragment(
          cmd: PatchPumpProtocolConstants.cmdQueryBasalSettingHistory,
          recordCount: 2,
        ),
        isTrue,
      );
      expect(
        PatchPumpProtocolConstants.isFullHistoryFragment(
          cmd: PatchPumpProtocolConstants.cmdQueryTempBasalSettingHistory,
          recordCount: 14,
        ),
        isTrue,
      );
      expect(
        PatchPumpProtocolConstants.isFullHistoryFragment(
          cmd: PatchPumpProtocolConstants.cmdQueryBolusSettingHistory,
          recordCount: 19,
        ),
        isTrue,
      );
    });
  });

  group('充盈/植入 uint16 载荷', () {
    test('0x10 驱动次数按 uint16 编码', () {
      expect(mapper.encodeUint16(0x100), '0001');
      final frame = codec.buildPlain(
        1,
        PatchPumpProtocolConstants.cmdPrime,
        PatchPumpProtocolMapper.hexToBytes(mapper.encodeUint16(0x100)),
      );
      expect(frame[3], 0x05); // PayloadLen = Seq2 + Cmd1 + Data2
      final parsed = protocol.parseFrame(frame: frame);
      expect(parsed['cmd'], PatchPumpProtocolConstants.cmdPrime);
      expect(parsed['payloadHex'], '0001');
    });
  });

  group('0x19 / 0x1A 输注进度百分比', () {
    test('大剂量进度 0/45/100', () {
      Map<String, dynamic> parse(int percent) {
        return protocol.parseFrame(
          frame: codec.buildPlain(
            1,
            PatchPumpProtocolConstants.cmdBolusStatusReport,
            Uint8List.fromList([percent]),
          ),
        );
      }

      final started = parse(0);
      expect(started['frameType'], 'bolusStatus');
      expect(started['progressPercent'], 0);
      expect(started['progressComplete'], isFalse);
      expect(started['statusName'], 'started');

      final mid = parse(45);
      expect(mid['progressPercent'], 45);
      expect(mid['progressComplete'], isFalse);
      expect(mid['statusName'], 'inProgress');

      final done = parse(100);
      expect(done['progressPercent'], 100);
      expect(done['progressComplete'], isTrue);
      expect(done['statusName'], 'finished');
    });

    test('临时基础率进度到达 100 视为完成', () {
      final parsed = protocol.parseFrame(
        frame: codec.buildPlain(
          1,
          PatchPumpProtocolConstants.cmdTempBasalStatusReport,
          Uint8List.fromList([100]),
        ),
      );
      expect(parsed['frameType'], 'tempBasalStatus');
      expect(parsed['progressComplete'], isTrue);
    });
  });

  group('0x1B / 0x1C / 0x1D', () {
    test('取消大剂量/临时基础率应答帧类型', () {
      final bolus = protocol.parseFrame(
        frame: codec.buildPlain(
          1,
          PatchPumpProtocolConstants.cmdCancelBolus,
          Uint8List(0),
        ),
      );
      expect(bolus['frameType'], 'cancelBolus');
      expect(bolus['cmdName'], 'cancelBolus');

      final temp = protocol.parseFrame(
        frame: codec.buildPlain(
          1,
          PatchPumpProtocolConstants.cmdCancelTempBasal,
          Uint8List(0),
        ),
      );
      expect(temp['frameType'], 'cancelTempBasal');
    });

    test('常规大剂量速率阈值 uint16 x100', () {
      final parsed = protocol.parseFrame(
        frame: codec.buildPlain(
          1,
          PatchPumpProtocolConstants.cmdRegularBolusRateLimit,
          PatchPumpProtocolMapper.hexToBytes(mapper.encodeUint16(0x200)),
        ),
      );
      expect(parsed['frameType'], 'regularBolusRateLimit');
      expect(parsed['regularBolusRateX100'], 0x200);
    });

    test('低药量报警阈值 uint16 x100', () {
      final parsed = protocol.parseFrame(
        frame: codec.buildPlain(
          1,
          PatchPumpProtocolConstants.cmdReservoirLowLimit,
          PatchPumpProtocolMapper.hexToBytes(mapper.encodeUint16(5000)),
        ),
      );
      expect(parsed['frameType'], 'reservoirLowLimit');
      expect(parsed['reservoirLowX100'], 5000);
      expect(parsed['reservoirLowValue'], 50.0);
    });
  });

  group('0x23 / 0x24 / 0x25 设置记录解析', () {
    test('0x23 一条 100 字节基础率设置记录', () {
      final payload = Uint8List(100);
      payload[0] = 0x11;
      payload[1] = 0x22;
      payload[2] = 0x33;
      payload[3] = 0x44;
      payload[4] = 0x64; // 1.00 U/h
      payload[5] = 0x00;
      final parsed = protocol.parseFrame(
        frame: codec.buildPlain(
          1,
          PatchPumpProtocolConstants.cmdQueryBasalSettingHistory,
          payload,
        ),
      );
      expect(parsed['frameType'], 'basalSettingHistory');
      final records = parsed['records'] as List;
      expect(records, hasLength(1));
      final record = records.first as Map;
      expect(record['setTimestamp'], 0x44332211);
      final rates = record['ratesX100'] as List<int>;
      expect(rates, hasLength(48));
      expect(rates.first, 100);
      expect(rates[1], 0);
    });

    test('0x24 一条 16 字节临时基础率设置记录', () {
      final payload = Uint8List(16);
      void writeUint32(int offset, int value) {
        payload[offset] = value & 0xff;
        payload[offset + 1] = (value >> 8) & 0xff;
        payload[offset + 2] = (value >> 16) & 0xff;
        payload[offset + 3] = (value >> 24) & 0xff;
      }

      writeUint32(0, 1000);
      writeUint32(4, 2000);
      writeUint32(8, 3000);
      payload[12] = 0x88;
      payload[13] = 0x13; // 0x1388 = 5000 -> 50.00 U/h
      final parsed = protocol.parseFrame(
        frame: codec.buildPlain(
          1,
          PatchPumpProtocolConstants.cmdQueryTempBasalSettingHistory,
          payload,
        ),
      );
      expect(parsed['frameType'], 'tempBasalSettingHistory');
      final record = (parsed['records'] as List).first as Map;
      expect(record['setTimestamp'], 1000);
      expect(record['startTimestamp'], 2000);
      expect(record['endTimestamp'], 3000);
      expect(record['rateX100'], 0x1388);
      expect(record['rateValue'], closeTo(50.0, 0.001));
    });

    test('0x25 常规/方波/双波设置记录', () {
      final payload = Uint8List(36);
      void writeRecord(int offset, List<int> bytes) {
        payload.setRange(offset, offset + bytes.length, bytes);
      }

      writeRecord(0, [
        0x01, 0x00, 0x00, 0x00, // set ts
        0x00, 0x23, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, // regular 0.35U
      ]);
      writeRecord(12, [
        0x02, 0x00, 0x00, 0x00,
        0x01, 0x64, 0x00, 0x2C, 0x01, 0x00, 0x00, 0x00, // square 1.00U / 300s
      ]);
      writeRecord(24, [
        0x03, 0x00, 0x00, 0x00,
        0x02, 0x32, 0x00, 0x1E, 0x00, 0x58, 0x02, 0x00, // dual 0.50U + 0.30U / 600s
      ]);

      final parsed = protocol.parseFrame(
        frame: codec.buildPlain(
          1,
          PatchPumpProtocolConstants.cmdQueryBolusSettingHistory,
          payload,
        ),
      );
      expect(parsed['frameType'], 'bolusSettingHistory');
      final records = parsed['records'] as List;
      expect(records, hasLength(3));

      final regular = records[0] as Map;
      expect(regular['bolusMode'], 0x00);
      expect(regular['doseX100'], 0x0023);

      final square = records[1] as Map;
      expect(square['bolusMode'], 0x01);
      expect(square['doseX100'], 100);
      expect(square['squareDurationSec'], 300);

      final dual = records[2] as Map;
      expect(dual['bolusMode'], 0x02);
      expect(dual['doseX100'], 50);
      expect(dual['squareDoseX100'], 30);
      expect(dual['squareDurationSec'], 600);
    });
  });

  group('0xF1 错误码', () {
    test('0x0008 未充盈不能植入，0x000C 无可取消输注，0x000D 已停止', () {
      Map<String, dynamic> parseError(int code) {
        return protocol.parseFrame(
          frame: codec.buildPlain(
            1,
            PatchPumpProtocolConstants.cmdError,
            Uint8List.fromList([code & 0xff, (code >> 8) & 0xff]),
          ),
        );
      }

      expect(parseError(0x0008)['errorName'], 'notPrimed');
      expect(parseError(0x0009)['errorName'], 'notInserted');
      expect(parseError(0x000A)['errorName'], 'primeFailed');
      expect(parseError(0x000B)['errorName'], 'insertFailed');
      expect(parseError(0x000C)['errorName'], 'noCancellableInfusion');
      expect(parseError(0x000D)['errorName'], 'deviceStopped');
    });
  });

  group('0x84 调试数据上报', () {
    test('解析 16 字节调测数据', () {
      final payload = Uint8List(16);
      void writeUint32(int offset, int value) {
        payload[offset] = value & 0xff;
        payload[offset + 1] = (value >> 8) & 0xff;
        payload[offset + 2] = (value >> 16) & 0xff;
        payload[offset + 3] = (value >> 24) & 0xff;
      }

      writeUint32(0, 0x6A9547FE);
      writeUint32(4, 1234);
      writeUint32(8, 150);
      writeUint32(12, 3700);
      final parsed = protocol.parseFrame(
        frame: codec.buildPlain(
          0,
          PatchPumpProtocolConstants.cmdDebugReport,
          payload,
        ),
      );
      expect(parsed['frameType'], 'debugReport');
      expect(parsed['cmdName'], 'debugReport');
      expect(parsed['deviceInitiated'], isTrue);
      expect(parsed['deviceTimestamp'], 0x6A9547FE);
      expect(parsed['totalDriveCount'], 1234);
      expect(parsed['totalInfusedX100'], 150);
      expect(parsed['totalInfusedValue'], closeTo(1.5, 0.001));
      expect(parsed['batteryVoltageMv'], 3700);
    });
  });

  group('0x22 双波方波部分记录', () {
    test('Byte[1–11] 为 0 时识别为方波部分记录', () {
      final payload = Uint8List(24);
      payload[0] = PatchPumpProtocolConstants.infusionFlagBolusDual;
      payload[12] = 0x10;
      payload[13] = 0x20;
      payload[14] = 0x30;
      payload[15] = 0x40;
      payload[20] = 0x2C;
      payload[21] = 0x01; // 300 x100? 0x012C = 300 -> 3.00 U
      payload[22] = 0x00;
      final parsed = protocol.parseFrame(
        frame: codec.buildPlain(
          1,
          PatchPumpProtocolConstants.cmdQueryInfusionHistory,
          payload,
        ),
      );
      final record = (parsed['records'] as List).first as Map;
      expect(record['squarePartOnly'], isTrue);
      expect(record['startTimestamp'], 0);
      expect(record['squareStartTimestamp'], 0x40302010);
      expect(record['squareDoseX100'], 0x012C);
      expect(record['ongoing'], isTrue);
    });
  });

  group('储药量 0x07', () {
    test('>50U 哨兵只置未知标志', () {
      final payload = Uint8List(4)
        ..[0] = 0xFF
        ..[1] = 0xFF
        ..[2] = 0xFF
        ..[3] = 0xFF;
      final parsed = protocol.parseFrame(
        frame: codec.buildPlain(
          1,
          PatchPumpProtocolConstants.cmdQueryReservoir,
          payload,
        ),
      );
      expect(parsed['reservoirUnknown'], isTrue);
      expect(parsed['reservoirX100'], isNull);
      expect(parsed['reservoirValue'], isNull);
      final reading = PatchPumpReservoirReading.fromEvent(parsed);
      expect(reading.unknown, isTrue);
      expect(reading.amountX100, isNull);
    });

    test('≤50U 解析为确定 x100 数字', () {
      final payload = Uint8List(4)
        ..[0] = 0x88
        ..[1] = 0x13
        ..[2] = 0x00
        ..[3] = 0x00; // 5000
      final parsed = protocol.parseFrame(
        frame: codec.buildPlain(
          1,
          PatchPumpProtocolConstants.cmdQueryReservoir,
          payload,
        ),
      );
      expect(parsed['reservoirUnknown'], isFalse);
      expect(parsed['reservoirX100'], 5000);
      expect(parsed['reservoirValue'], 50.0);
    });
  });
}
