import 'dart:async';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_payload_cipher.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_security_context.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_command_runner.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_transport.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('满帧 0x21 判定后续还有分包', () {
    expect(
      PatchPumpProtocolConstants.isFullHistoryFragment(
        cmd: PatchPumpProtocolConstants.cmdQueryDeviceEventHistory,
        recordCount: 29,
      ),
      isTrue,
    );
    expect(
      PatchPumpProtocolConstants.isFullHistoryFragment(
        cmd: PatchPumpProtocolConstants.cmdQueryDeviceEventHistory,
        recordCount: 7,
      ),
      isFalse,
    );
    expect(
      PatchPumpProtocolConstants.isFullHistoryFragment(
        cmd: PatchPumpProtocolConstants.cmdQueryBasalSettingHistory,
        recordCount: 2,
      ),
      isTrue,
    );
    expect(
      PatchPumpProtocolConstants.isFullHistoryFragment(
        cmd: PatchPumpProtocolConstants.cmdQueryBolusSettingHistory,
        recordCount: 18,
      ),
      isFalse,
    );
  });

  test('0x21 满帧 29 条后续包在短空闲之后到达仍要收齐', () async {
    final transport = _FakeHistoryTransport(
      secondFrameDelay: const Duration(milliseconds: 1500),
    );
    final runner = PatchPumpCommandRunner(
      transport: transport,
      collectionIdle: const Duration(milliseconds: 200),
      responseTimeout: const Duration(seconds: 2),
    );
    addTearDown(runner.dispose);

    final frames = await runner
        .executePlainCollecting(
          cmd: PatchPumpProtocolConstants.cmdQueryDeviceEventHistory,
        )
        .timeout(const Duration(seconds: 5));

    expect(frames, hasLength(2));
    expect((frames.first.event['records'] as List), hasLength(29));
    expect((frames.last.event['records'] as List), hasLength(29));
  });

  test('0x21 末包不足 29 条时可以尽快结束收集', () async {
    final transport = _FakeHistoryTransport(
      firstRecordCount: 29,
      secondRecordCount: 7,
      secondFrameDelay: const Duration(milliseconds: 200),
    );
    final runner = PatchPumpCommandRunner(
      transport: transport,
      collectionIdle: const Duration(milliseconds: 80),
      responseTimeout: const Duration(seconds: 2),
    );
    addTearDown(runner.dispose);

    final frames = await runner
        .executePlainCollecting(
          cmd: PatchPumpProtocolConstants.cmdQueryDeviceEventHistory,
        )
        .timeout(const Duration(seconds: 3));

    expect(frames, hasLength(2));
    expect((frames.last.event['records'] as List), hasLength(7));
  });
}

class _FakeHistoryTransport implements PatchPumpTransport {
  _FakeHistoryTransport({
    this.secondFrameDelay = const Duration(milliseconds: 600),
    this.firstRecordCount = 29,
    this.secondRecordCount = 29,
  });

  final Duration secondFrameDelay;
  final int firstRecordCount;
  final int secondRecordCount;

  final StreamController<Map<String, dynamic>> _events =
      StreamController<Map<String, dynamic>>.broadcast(sync: true);
  int _nextSeq = 1;

  @override
  Stream<Map<String, dynamic>> get events => _events.stream;

  @override
  PatchPumpSecurityContext get securityContext => PatchPumpSecurityContext();

  @override
  void configureEncryptedCipher(PatchPumpPayloadCipher? cipher) {}

  @override
  Future<bool> connect({required String mac, required String sn}) async => false;

  @override
  Future<bool> disconnect() async => false;

  @override
  Future<bool> isSessionReady() async => true;

  @override
  Future<int?> sendFrameWithSeq({
    required int cmd,
    String? payloadHex,
    int? seq,
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) {
    switch (mode) {
      case PatchPumpFrameMode.plain:
        return sendPlainFrameWithSeq(cmd: cmd, payloadHex: payloadHex, seq: seq);
      case PatchPumpFrameMode.encrypted:
        return sendEncryptedFrameWithSeq(
          cmd: cmd,
          payloadHex: payloadHex,
          seq: seq,
        );
    }
  }

  @override
  Future<int?> sendEncryptedFrameWithSeq({
    required int cmd,
    String? payloadHex,
    int? seq,
  }) =>
      sendPlainFrameWithSeq(cmd: cmd, payloadHex: payloadHex, seq: seq);

  @override
  Future<int?> sendPlainFrameWithSeq({
    required int cmd,
    String? payloadHex,
    int? seq,
  }) async {
    final used = seq ?? _nextSeq++;
    if (cmd == PatchPumpProtocolConstants.cmdQueryDeviceEventHistory) {
      Future<void>.delayed(Duration.zero, () {
        _emitHistoryFrame(seq: used, recordCount: firstRecordCount);
        Future<void>.delayed(secondFrameDelay, () {
          if (_events.isClosed) return;
          _emitHistoryFrame(seq: used + 1, recordCount: secondRecordCount);
        });
      });
    }
    return used;
  }

  void _emitHistoryFrame({required int seq, required int recordCount}) {
    if (_events.isClosed) return;
    _events.add({
      'type': 'frame',
      'frameType': 'deviceEventHistory',
      'cmd': PatchPumpProtocolConstants.cmdQueryDeviceEventHistory,
      'cmdHex': '0x21',
      'seq': seq,
      'payloadHex': '',
      'records': List<Map<String, int>>.generate(
        recordCount,
        (index) => {'timestamp': 1000 + index, 'eventCode': 0x8001},
      ),
      'deviceInitiated': false,
    });
  }

  @override
  Future<bool> startScan() async => false;

  @override
  Future<bool> stopScan() async => false;

  @override
  Future<void> waitUntilEventChannelReady() async {}
}
