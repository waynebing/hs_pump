import 'dart:typed_data';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_frame_codec.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const protocol = PatchPumpProtocol();

  test('0x22 请求帧携带起止时间，应答解析出 2 条大剂量', () {
    const requestHex =
        '5aa5000b0f00225522956a675c956a95';
    final request = protocol.parseFrame(
      frame: PatchPumpFrameCodec.hexToBytes(requestHex),
    );
    expect(request['cmd'], PatchPumpProtocolConstants.cmdQueryInfusionHistory);
    expect(request['seq'], 15);
    final requestPayload = request['payloadHex'] as String;
    expect(requestPayload.length, 16);

    const responseHex =
        '5AA50033000022028326956ABF26956A8F000100000000000000000000000003F24E956AA65E956AF80000000000000000000000000000E1';
    final response = protocol.parseFrame(
      frame: PatchPumpFrameCodec.hexToBytes(responseHex),
    );
    expect(response['frameType'], 'infusionHistory');
    final records = response['records'] as List;
    expect(records, hasLength(2));

    final first = records[0] as Map;
    expect(first['infusionFlag'], PatchPumpProtocolConstants.infusionFlagBolusRegular);
    expect(first['doseX100'], 0x008F);
    expect(first['doseValue'], closeTo(1.43, 0.001));

    final second = records[1] as Map;
    expect(second['infusionFlag'], PatchPumpProtocolConstants.infusionFlagBolusSquare);
    expect(second['doseX100'], 0x00F8);
    expect(second['doseValue'], closeTo(2.48, 0.001));
  });

  test('0x21 请求帧携带同一时间窗，应答按 8 字节解析事件', () {
    const requestHex =
        '5aa5000b1000215522956a675c956a89';
    final request = protocol.parseFrame(
      frame: PatchPumpFrameCodec.hexToBytes(requestHex),
    );
    expect(
      request['cmd'],
      PatchPumpProtocolConstants.cmdQueryDeviceEventHistory,
    );
    expect(request['seq'], 16);
    expect((request['payloadHex'] as String).length, 16);

    const firstFrameHex =
        '5AA500EB000021A743956A01000000E343956A030000001F44956A040000005B44956A058000009744956A04800000D344956A058000000F45956A048000004B45956A038000008745956A02800000C345956A05800000FF45956A018000003B46956A040000007746956A03800000B346956A02000000EF46956A020000002B47956A040000006747956A05800000A347956A02000000DF47956A058000001B48956A028000005748956A028000009348956A05800000CF48956A040000000B49956A020000004749956A018000008349956A03000000BF49956A02000000FB49956A03000000374A956A0100000038';
    final response = protocol.parseFrame(
      frame: PatchPumpFrameCodec.hexToBytes(firstFrameHex),
    );
    expect(response['frameType'], 'deviceEventHistory');
    final records = response['records'] as List;
    expect(records, hasLength(29));
    expect((records.first as Map)['eventCode'], 0x0001);
    expect((records[3] as Map)['eventCode'], 0x8005);
    expect((records.first as Map)['eventParam'], 0);
    expect((records.first as Map)['eventParamName'], 'none');
  });

  test('0x21 历史事件解析 0x1008 大剂量参数', () {
    const codec = PatchPumpFrameCodec();
    final payload = Uint8List(8);
    payload[0] = 0xA7;
    payload[1] = 0x43;
    payload[2] = 0x95;
    payload[3] = 0x6A;
    payload[4] = 0x08;
    payload[5] = 0x10;
    payload[6] = 0x02; // APP 取消
    payload[7] = 0x00;
    final frame = codec.buildPlain(
      1,
      PatchPumpProtocolConstants.cmdQueryDeviceEventHistory,
      payload,
    );
    final parsed = protocol.parseFrame(frame: frame);
    final record = (parsed['records'] as List).first as Map;
    expect(record['eventCode'], PatchPumpProtocolConstants.historyEventBolusInfusion);
    expect(record['eventName'], 'bolusInfusion');
    expect(record['historyOnly'], isTrue);
    expect(record['eventParam'], 0x0002);
    expect(record['eventParamName'], 'cancelledByApp');
  });
}
