import 'dart:typed_data';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_frame_codec.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_telemetry_alarms.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _deviceInfoPayload({
  int battery = 100,
  int status = PatchPumpProtocolConstants.deviceStatusInfusing,
  int totalInfusedX100 = 0,
  int reservoirX100 = 0,
  int edition = PatchPumpProtocolConstants.editionHospital,
  int eventCode = 0,
}) {
  final data = Uint8List(20);
  data[0] = 0xFE;
  data[1] = 0x47;
  data[2] = 0x95;
  data[3] = 0x6A;
  data[4] = battery;
  data[5] = status;
  data[6] = totalInfusedX100 & 0xff;
  data[7] = (totalInfusedX100 >> 8) & 0xff;
  data[8] = (totalInfusedX100 >> 16) & 0xff;
  data[9] = (totalInfusedX100 >> 24) & 0xff;
  data[10] = reservoirX100 & 0xff;
  data[11] = (reservoirX100 >> 8) & 0xff;
  data[12] = (reservoirX100 >> 16) & 0xff;
  data[13] = (reservoirX100 >> 24) & 0xff;
  data[14] = edition;
  data[15] = eventCode & 0xff;
  data[16] = (eventCode >> 8) & 0xff;
  return data;
}

void main() {
  group('0x08 deviceInfoReport 解析', () {
    test('电量/状态/药量/累计输注与版本完整解析', () {
      const codec = PatchPumpFrameCodec();
      const protocol = PatchPumpProtocol();
      final frame = codec.buildPlain(
        0,
        PatchPumpProtocolConstants.cmdDeviceInfoReport,
        _deviceInfoPayload(),
      );
      final parsed = protocol.parseFrame(frame: frame);

      expect(parsed['cmd'], PatchPumpProtocolConstants.cmdDeviceInfoReport);
      expect(parsed['frameType'], 'deviceInfo');
      expect(parsed['batteryPercent'], 100);
      expect(parsed['deviceStatusName'], 'infusing');
      expect(parsed['reservoirValue'], 0.0);
      expect(parsed['totalInfusedValue'], 0.0);
      expect(parsed['infusionRunning'], isTrue);
      expect(parsed['personalEdition'], isFalse);
    });

    test('>50U 的 0xFFFFFFFF 只置未知标志，不解析为数字', () {
      const codec = PatchPumpFrameCodec();
      const protocol = PatchPumpProtocol();
      final frame = codec.buildPlain(
        0,
        PatchPumpProtocolConstants.cmdDeviceInfoReport,
        _deviceInfoPayload(
          reservoirX100: PatchPumpProtocolConstants.reservoirUnknownSentinel,
        ),
      );
      final parsed = protocol.parseFrame(frame: frame);
      expect(parsed['reservoirUnknown'], isTrue);
      expect(parsed['reservoirX100'], isNull);
      expect(parsed['reservoirValue'], isNull);
    });

    test('≤50U 解析为确定 x100 数字', () {
      const codec = PatchPumpFrameCodec();
      const protocol = PatchPumpProtocol();
      final frame = codec.buildPlain(
        0,
        PatchPumpProtocolConstants.cmdDeviceInfoReport,
        _deviceInfoPayload(reservoirX100: 5000),
      );
      final parsed = protocol.parseFrame(frame: frame);
      expect(parsed['reservoirUnknown'], isFalse);
      expect(parsed['reservoirX100'], 5000);
      expect(parsed['reservoirValue'], 50.0);
    });

    test('保留字段携带设备异常事件码', () {
      const codec = PatchPumpFrameCodec();
      const protocol = PatchPumpProtocol();
      final frame = codec.buildPlain(
        0,
        PatchPumpProtocolConstants.cmdDeviceInfoReport,
        _deviceInfoPayload(
          status: PatchPumpProtocolConstants.deviceStatusStopped,
          eventCode: PatchPumpProtocolConstants.eventDeviceChipAbnormal,
        ),
      );
      final parsed = protocol.parseFrame(frame: frame);
      expect(
        parsed['eventCode'],
        PatchPumpProtocolConstants.eventDeviceChipAbnormal,
      );
      expect(parsed['eventName'], 'deviceChipAbnormal');
      expect(parsed['stopReasonEventName'], 'deviceChipAbnormal');
    });
  });

  group('0x08 电量/药量推导首页告警', () {
    test('药量低于 50U 为药量不足', () {
      expect(
        patchPumpTelemetryAlarmCodes(batteryPercent: 100, reservoirX100: 2000),
        {PatchPumpProtocolConstants.eventReservoirLowWarning},
      );
    });

    test('药量为 0U 为药量耗尽', () {
      expect(
        patchPumpTelemetryAlarmCodes(batteryPercent: 100, reservoirX100: 0),
        {PatchPumpProtocolConstants.eventReservoirEmpty},
      );
    });

    test('电量低于 5% 为电量耗尽', () {
      expect(
        patchPumpTelemetryAlarmCodes(batteryPercent: 4, reservoirX100: 6000),
        {PatchPumpProtocolConstants.eventBatteryDepleted},
      );
    });

    test('事件码为设备异常时带上该告警', () {
      expect(
        patchPumpTelemetryAlarmCodes(
          batteryPercent: 100,
          reservoirX100: 6000,
          reportedEventCode: PatchPumpProtocolConstants.eventDeviceChipAbnormal,
        ),
        {PatchPumpProtocolConstants.eventDeviceChipAbnormal},
      );
    });

    test('储药量未知且电量正常不推导药量告警', () {
      expect(
        patchPumpTelemetryAlarmCodes(
          batteryPercent: 100,
          reservoirUnknown: true,
        ),
        isEmpty,
      );
    });
  });
}
