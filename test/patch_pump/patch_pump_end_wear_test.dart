import 'dart:async';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_payload_cipher.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_security_context.dart';
import 'package:ecare_health_flutter/pump/patch/application/patch_pump_service.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_command_runner.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_local_store.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_protocol_mapper.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_repository.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_transport.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTransport implements PatchPumpTransport {
  _FakeTransport({required this.statusForQuery, this.silentCmds = const {}});

  int Function() statusForQuery;
  Set<int> silentCmds;
  final sent = <int>[];
  final _controller = StreamController<Map<String, dynamic>>.broadcast();
  var _seq = 1;

  @override
  Stream<Map<String, dynamic>> get events => _controller.stream;

  @override
  final securityContext = PatchPumpSecurityContext();

  @override
  Future<bool> startScan() async => true;

  @override
  Future<bool> stopScan() async => true;

  @override
  Future<bool> connect({required String mac, required String sn}) async => true;

  @override
  Future<bool> disconnect() async => true;

  @override
  Future<bool> isSessionReady() async => true;

  @override
  Future<void> waitUntilEventChannelReady() async {}

  @override
  Future<int?> sendPlainFrameWithSeq({
    required int cmd,
    String? payloadHex,
    int? seq,
  }) async {
    sent.add(cmd);
    final usedSeq = seq ?? _seq++;
    if (!silentCmds.contains(cmd)) {
      scheduleMicrotask(() => _controller.add(_reply(cmd, usedSeq)));
    }
    return usedSeq;
  }

  @override
  Future<int?> sendEncryptedFrameWithSeq({
    required int cmd,
    String? payloadHex,
    int? seq,
  }) =>
      sendPlainFrameWithSeq(cmd: cmd, payloadHex: payloadHex, seq: seq);

  @override
  Future<int?> sendFrameWithSeq({
    required int cmd,
    String? payloadHex,
    int? seq,
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) =>
      sendPlainFrameWithSeq(cmd: cmd, payloadHex: payloadHex, seq: seq);

  @override
  void configureEncryptedCipher(PatchPumpPayloadCipher? cipher) {}

  Map<String, dynamic> _reply(int cmd, int seq) {
    if (cmd == PatchPumpProtocolConstants.cmdQueryDeviceStatus) {
      final code = statusForQuery();
      return {
        'type': 'frame',
        'frameType': 'deviceStatus',
        'cmd': cmd,
        'seq': seq,
        'payloadHex': code.toRadixString(16).padLeft(2, '0'),
        'deviceStatusCode': code,
        'deviceStatusName': PatchPumpProtocolConstants.deviceStatusName(code),
        'filled': PatchPumpProtocolConstants.isFilledStatus(code),
        'infusionRunning':
            PatchPumpProtocolConstants.isInfusionRunningStatus(code),
        'deviceInitiated': false,
      };
    }
    return {
      'type': 'frame',
      'frameType': 'response',
      'cmd': cmd,
      'seq': seq,
      'payloadHex': '',
      'deviceInitiated': false,
    };
  }
}

void main() {
  late _FakeTransport transport;
  late PatchPumpService service;

  setUp(() {
    transport = _FakeTransport(
      statusForQuery: () => PatchPumpProtocolConstants.deviceStatusStopped,
    );
    final runner = PatchPumpCommandRunner(
      transport: transport,
      responseTimeout: const Duration(seconds: 2),
    );
    service = PatchPumpService(
      transport: transport,
      commandRunner: runner,
      repository: PatchPumpRepository(
        runner: runner,
        mapper: const PatchPumpProtocolMapper(),
      ),
      localStore: MemoryPatchPumpLocalStore(),
      safetyPolicy: PatchPumpSafetyPolicy.defaults,
    );
    transport._controller.add({'type': 'sessionReady'});
  });

  tearDown(() async {
    await service.dispose();
    await transport._controller.close();
  });

  test('0x05 status=stopped 后结束佩戴成功，且先发 0x17 再查 0x05', () async {
    final result = await service.endWear();
    expect(result.isSuccess, isTrue);
    expect(transport.sent, [
      PatchPumpProtocolConstants.cmdStopDevice,
      PatchPumpProtocolConstants.cmdQueryDeviceStatus,
    ]);
    expect(
      service.snapshot.lifecycleStage,
      PatchPumpLifecycleStage.stopped,
    );
  });

  test('0x05 仍为输注中则结束佩戴失败，不把 0x17 应答当成功', () async {
    transport.statusForQuery =
        () => PatchPumpProtocolConstants.deviceStatusInfusing;
    final result = await service.endWear(
      statusTimeout: const Duration(milliseconds: 80),
    );
    expect(result.isSuccess, isFalse);
    expect(result.code, PatchPumpOperationCode.timeout);
    expect(result.message, contains('停止运行指令失败'));
    expect(result.message, isNot(contains('timed out')));
    expect(
      service.snapshot.lifecycleStage,
      isNot(PatchPumpLifecycleStage.stopped),
    );
  });

  test('0x17 三次超时后 0x05 已是 stopped 则结束佩戴成功，不报技术超时', () async {
    final previous = transport;
    await service.dispose();
    await previous._controller.close();
    transport = _FakeTransport(
      statusForQuery: () => PatchPumpProtocolConstants.deviceStatusStopped,
      silentCmds: {PatchPumpProtocolConstants.cmdStopDevice},
    );
    final runner = PatchPumpCommandRunner(
      transport: transport,
      responseTimeout: const Duration(milliseconds: 20),
    );
    service = PatchPumpService(
      transport: transport,
      commandRunner: runner,
      repository: PatchPumpRepository(
        runner: runner,
        mapper: const PatchPumpProtocolMapper(),
      ),
      localStore: MemoryPatchPumpLocalStore(),
      safetyPolicy: PatchPumpSafetyPolicy.defaults,
    );
    transport._controller.add({'type': 'sessionReady'});
    if (!service.snapshot.isReady) {
      await service.snapshots.firstWhere((value) => value.isReady);
    }

    final result = await service.endWear(
      statusTimeout: const Duration(milliseconds: 80),
    );
    expect(result.isSuccess, isTrue);
    expect(result.message, isNot(contains('timed out')));
    expect(result.message, isNot(contains('0x17')));
    expect(
      service.snapshot.lifecycleStage,
      PatchPumpLifecycleStage.stopped,
    );
    expect(
      transport.sent.first,
      PatchPumpProtocolConstants.cmdStopDevice,
    );
    expect(
      transport.sent.contains(PatchPumpProtocolConstants.cmdQueryDeviceStatus),
      isTrue,
    );
  });
}
