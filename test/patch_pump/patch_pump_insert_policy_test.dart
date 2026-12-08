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
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_runtime_policy.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTransport implements PatchPumpTransport {
  _FakeTransport({required this.statusForQuery});

  int Function() statusForQuery;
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
    scheduleMicrotask(() => _controller.add(_reply(cmd, usedSeq)));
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
  Future<PatchPumpService> createService({
    required _FakeTransport transport,
    required PatchPumpRuntimePolicy policy,
  }) async {
    final runner = PatchPumpCommandRunner(
      transport: transport,
      responseTimeout: const Duration(seconds: 2),
    );
    final service = PatchPumpService(
      transport: transport,
      commandRunner: runner,
      repository: PatchPumpRepository(
        runner: runner,
        mapper: const PatchPumpProtocolMapper(),
      ),
      localStore: MemoryPatchPumpLocalStore(),
      safetyPolicy: PatchPumpSafetyPolicy.defaults,
      runtimePolicy: policy,
    );
    transport._controller.add({'type': 'sessionReady'});
    await service.snapshots.firstWhere((value) => value.isReady);
    return service;
  }

  void _emitDeviceStatus(_FakeTransport transport, int statusCode) {
    transport._controller.add({
      'type': 'frame',
      'frameType': 'deviceStatus',
      'deviceStatusCode': statusCode,
      'deviceStatusName':
          PatchPumpProtocolConstants.deviceStatusName(statusCode),
      'filled': PatchPumpProtocolConstants.isFilledStatus(statusCode),
      'infusionRunning':
          PatchPumpProtocolConstants.isInfusionRunningStatus(statusCode),
      'deviceInitiated': false,
    });
  }

  void _emitInsertStatus(_FakeTransport transport, int statusCode) {
    transport._controller.add({
      'type': 'frame',
      'frameType': 'insertStatus',
      'cmd': PatchPumpProtocolConstants.cmdInsertStatusReport,
      'statusCode': statusCode,
      'deviceInitiated': true,
    });
  }

  test('旁路关闭时：二次确认后本地进 04，不下发 0x11', () async {
    final transport = _FakeTransport(
      statusForQuery: () =>
          PatchPumpProtocolConstants.deviceStatusFilledNotPrimed,
    );
    final service = await createService(
      transport: transport,
      policy: const PatchPumpRuntimePolicy(
        forceStopOnCriticalAlarm: false,
        requireInsertHardwareComplete: false,
      ),
    );
    addTearDown(() async {
      await service.dispose();
      await transport._controller.close();
    });

    if (service.snapshot.lifecycleStage != PatchPumpLifecycleStage.filled) {
      final pending = service.snapshots.firstWhere(
        (value) => value.lifecycleStage == PatchPumpLifecycleStage.filled,
      );
      _emitDeviceStatus(
        transport,
        PatchPumpProtocolConstants.deviceStatusFilledNotPrimed,
      );
      await pending;
    }

    final result = await service.startInsert();
    expect(result.isSuccess, isTrue);
    expect(
      service.snapshot.lifecycleStage,
      PatchPumpLifecycleStage.inserted,
    );
    expect(
      service.snapshot.deviceStatusCode,
      PatchPumpProtocolConstants.deviceStatusInserted,
    );
    expect(service.snapshot.insertedAt, isNotNull);
    expect(
      transport.sent.contains(PatchPumpProtocolConstants.cmdInsert),
      isFalse,
    );
    expect(
      transport.sent.contains(PatchPumpProtocolConstants.cmdPrime),
      isFalse,
    );
  });

  test('当前策略：下发 0x11，收到 0x16 完成后进入已植入', () async {
    final transport = _FakeTransport(
      statusForQuery: () =>
          PatchPumpProtocolConstants.deviceStatusPrimedNotInserted,
    );
    final service = await createService(
      transport: transport,
      policy: PatchPumpRuntimePolicy.current,
    );
    addTearDown(() async {
      await service.dispose();
      await transport._controller.close();
    });

    if (service.snapshot.lifecycleStage != PatchPumpLifecycleStage.primed) {
      final pending = service.snapshots.firstWhere(
        (value) => value.lifecycleStage == PatchPumpLifecycleStage.primed,
      );
      _emitDeviceStatus(
        transport,
        PatchPumpProtocolConstants.deviceStatusPrimedNotInserted,
      );
      await pending;
    }

    final inserted = service.snapshots.firstWhere(
      (value) => value.lifecycleStage == PatchPumpLifecycleStage.inserted,
    );
    final pending = service.startInsert();
    await Future<void>.delayed(Duration.zero);
    expect(
      transport.sent.contains(PatchPumpProtocolConstants.cmdInsert),
      isTrue,
    );
    _emitInsertStatus(
      transport,
      PatchPumpProtocolConstants.processStatusStarted,
    );
    _emitInsertStatus(
      transport,
      PatchPumpProtocolConstants.processStatusFinished,
    );
    await inserted;
    final result = await pending;
    expect(result.isSuccess, isTrue);
    expect(
      service.snapshot.lifecycleStage,
      PatchPumpLifecycleStage.inserted,
    );
    expect(service.snapshot.insertedAt, isNotNull);
  });

  test('正式流程：未充盈时拒绝植入', () async {
    final transport = _FakeTransport(
      statusForQuery: () => PatchPumpProtocolConstants.deviceStatusSelfChecked,
    );
    final service = await createService(
      transport: transport,
      policy: PatchPumpRuntimePolicy.official,
    );
    addTearDown(() async {
      await service.dispose();
      await transport._controller.close();
    });

    if (service.snapshot.lifecycleStage !=
        PatchPumpLifecycleStage.awaitingFill) {
      final pending = service.snapshots.firstWhere(
        (value) =>
            value.lifecycleStage == PatchPumpLifecycleStage.awaitingFill,
      );
      _emitDeviceStatus(
        transport,
        PatchPumpProtocolConstants.deviceStatusSelfChecked,
      );
      await pending;
    }

    final result = await service.startInsert();
    expect(result.isSuccess, isFalse);
    expect(result.message, contains('充盈完成'));
    expect(
      transport.sent.contains(PatchPumpProtocolConstants.cmdInsert),
      isFalse,
    );
  });
}
