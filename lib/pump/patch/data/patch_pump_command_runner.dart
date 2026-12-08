import 'dart:async';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_security_context.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_transport.dart';

enum PatchPumpCommandFailureKind {
  notReady,
  transport,
  timeout,
  deviceRejected,
  disposed,
  encryptionUnsupported,
}

class PatchPumpCommandException implements Exception {
  const PatchPumpCommandException(
    this.kind,
    this.message, {
    this.errorCode,
  });

  final PatchPumpCommandFailureKind kind;
  final String message;
  final int? errorCode;

  @override
  String toString() => 'PatchPumpCommandException($kind, $message)';
}

class PatchPumpCommandResponse {
  const PatchPumpCommandResponse({
    required this.seq,
    required this.cmd,
    required this.payloadHex,
    required this.event,
    required this.frameMode,
  });

  final int seq;
  final int cmd;
  final String payloadHex;
  final Map<String, dynamic> event;
  final PatchPumpFrameMode frameMode;
}

class _PendingCommand {
  _PendingCommand({
    required this.expectedCmd,
    required this.frameMode,
    required this.collectMultiple,
  });

  final int expectedCmd;
  final PatchPumpFrameMode frameMode;
  final bool collectMultiple;
  int? seq;
  Completer<PatchPumpCommandResponse> singleCompleter = Completer<PatchPumpCommandResponse>();
  Completer<List<PatchPumpCommandResponse>>? multiCompleter;
  final List<PatchPumpCommandResponse> collected = <PatchPumpCommandResponse>[];
  Timer? collectionIdleTimer;

  void resetWaiter() {
    singleCompleter = Completer<PatchPumpCommandResponse>();
    multiCompleter = null;
    collected.clear();
    collectionIdleTimer?.cancel();
    collectionIdleTimer = null;
  }

  Completer<List<PatchPumpCommandResponse>> ensureMultiCompleter() {
    return multiCompleter ??= Completer<List<PatchPumpCommandResponse>>();
  }
}

class _AckWaiter {
  _AckWaiter({required this.expectedSeq});

  final int expectedSeq;
  final Completer<void> completer = Completer<void>();
}

/// Serializes commands and applies the V1.5 retry rule: two-second timeout,
/// same sequence on retry, at most three transmissions.
///
/// 应答匹配：Cmd 必须一致；Seq 是否校验由
/// [PatchPumpProtocolConstants.enforceResponseSeqMatch] 控制。
class PatchPumpCommandRunner {
  PatchPumpCommandRunner({
    required PatchPumpTransport transport,
    this.responseTimeout = const Duration(seconds: 2),
    this.maxAttempts = 3,
    this.collectionIdle = const Duration(milliseconds: 500),
    this.collectionMaxWait = const Duration(seconds: 12),
  }) : _transport = transport {
    _eventSubscription = _transport.events.listen(_onEvent);
  }

  final PatchPumpTransport _transport;
  final Duration responseTimeout;
  final int maxAttempts;
  final Duration collectionIdle;
  final Duration collectionMaxWait;
  late final StreamSubscription<Map<String, dynamic>> _eventSubscription;

  Future<void> _queueTail = Future<void>.value();
  _PendingCommand? _pending;
  _AckWaiter? _ackWaiter;
  bool _disposed = false;

  /// Plaintext command (FCB=0).
  Future<PatchPumpCommandResponse> executePlain({
    required int cmd,
    String? payloadHex,
    int? expectedCmd,
  }) =>
      execute(
        cmd: cmd,
        payloadHex: payloadHex,
        expectedCmd: expectedCmd,
        mode: PatchPumpFrameMode.plain,
      );

  /// Encrypted command (FCB ENC=1).
  Future<PatchPumpCommandResponse> executeEncrypted({
    required int cmd,
    String? payloadHex,
    int? expectedCmd,
  }) =>
      execute(
        cmd: cmd,
        payloadHex: payloadHex,
        expectedCmd: expectedCmd,
        mode: PatchPumpFrameMode.encrypted,
      );

  Future<PatchPumpCommandResponse> execute({
    required int cmd,
    String? payloadHex,
    int? expectedCmd,
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) {
    final result = Completer<PatchPumpCommandResponse>();
    _queueTail = _queueTail.then((_) async {
      if (_disposed) {
        result.completeError(
          const PatchPumpCommandException(
            PatchPumpCommandFailureKind.disposed,
            'command runner disposed',
          ),
        );
        return;
      }
      try {
        result.complete(
          await _executeInternal(
            cmd: cmd,
            payloadHex: payloadHex,
            expectedCmd: expectedCmd ?? cmd,
            mode: mode,
            collectMultiple: false,
          ),
        );
      } catch (error, stackTrace) {
        result.completeError(error, stackTrace);
      }
    });
    return result.future;
  }

  /// Sends a plaintext command and collects multiple response frames (0x21/0x22).
  Future<List<PatchPumpCommandResponse>> executePlainCollecting({
    required int cmd,
    String? payloadHex,
    int? expectedCmd,
  }) =>
      _executeCollecting(
        cmd: cmd,
        payloadHex: payloadHex,
        expectedCmd: expectedCmd ?? cmd,
        mode: PatchPumpFrameMode.plain,
      );

  /// Sends an encrypted command and collects multiple response frames.
  Future<List<PatchPumpCommandResponse>> executeEncryptedCollecting({
    required int cmd,
    String? payloadHex,
    int? expectedCmd,
  }) =>
      _executeCollecting(
        cmd: cmd,
        payloadHex: payloadHex,
        expectedCmd: expectedCmd ?? cmd,
        mode: PatchPumpFrameMode.encrypted,
      );

  /// Waits for 0xF0 fragment ACK after sending a multi-packet command.
  Future<void> waitForFragmentAck({
    required int requestSeq,
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) {
    final result = Completer<void>();
    _queueTail = _queueTail.then((_) async {
      if (_disposed) {
        result.completeError(
          const PatchPumpCommandException(
            PatchPumpCommandFailureKind.disposed,
            'command runner disposed',
          ),
        );
        return;
      }
      try {
        await _waitForFragmentAckInternal(
          requestSeq: requestSeq,
          mode: mode,
        );
        result.complete();
      } catch (error, stackTrace) {
        result.completeError(error, stackTrace);
      }
    });
    return result.future;
  }

  Future<List<PatchPumpCommandResponse>> _executeCollecting({
    required int cmd,
    required int expectedCmd,
    String? payloadHex,
    required PatchPumpFrameMode mode,
  }) {
    final result = Completer<List<PatchPumpCommandResponse>>();
    _queueTail = _queueTail.then((_) async {
      if (_disposed) {
        result.completeError(
          const PatchPumpCommandException(
            PatchPumpCommandFailureKind.disposed,
            'command runner disposed',
          ),
        );
        return;
      }
      try {
        final first = await _executeInternal(
          cmd: cmd,
          payloadHex: payloadHex,
          expectedCmd: expectedCmd,
          mode: mode,
          collectMultiple: true,
        );
        final pending = _pending;
        if (pending == null || pending.multiCompleter == null) {
          result.complete([first]);
          return;
        }
        result.complete(await pending.multiCompleter!.future);
      } catch (error, stackTrace) {
        result.completeError(error, stackTrace);
      }
    });
    return result.future;
  }

  Future<PatchPumpCommandResponse> _executeInternal({
    required int cmd,
    required int expectedCmd,
    String? payloadHex,
    required PatchPumpFrameMode mode,
    required bool collectMultiple,
  }) async {
    if (mode == PatchPumpFrameMode.encrypted && !_transport.securityContext.supportsEncryptedCommands) {
      throw const PatchPumpCommandException(
        PatchPumpCommandFailureKind.encryptionUnsupported,
        'encrypted cipher is not configured',
      );
    }
    if (!await _transport.isSessionReady()) {
      throw const PatchPumpCommandException(
        PatchPumpCommandFailureKind.notReady,
        'patch pump session is not ready',
      );
    }

    final pending = _PendingCommand(
      expectedCmd: expectedCmd,
      frameMode: mode,
      collectMultiple: collectMultiple,
    );
    _pending = pending;
    int? seq;
    try {
      for (var attempt = 1; attempt <= maxAttempts; attempt++) {
        if (attempt > 1) {
          pending.resetWaiter();
        }
        final acceptedSeq = await _transport.sendFrameWithSeq(
          cmd: cmd,
          payloadHex: payloadHex,
          seq: seq,
          mode: mode,
        );
        if (acceptedSeq == null) {
          throw const PatchPumpCommandException(
            PatchPumpCommandFailureKind.transport,
            'native GATT queue rejected the frame',
          );
        }
        seq ??= acceptedSeq;
        pending.seq = seq;
        try {
          if (collectMultiple) {
            pending.ensureMultiCompleter();
            if (pending.collected.isEmpty) {
              pending.collectionIdleTimer?.cancel();
              pending.collectionIdleTimer = Timer(collectionMaxWait, () {
                _completeCollecting(pending);
              });
            }
            if (pending.singleCompleter.isCompleted) {
              return pending.collected.first;
            }
            return await pending.singleCompleter.future.timeout(responseTimeout);
          }
          return await pending.singleCompleter.future.timeout(responseTimeout);
        } on TimeoutException {
          if (attempt == maxAttempts) {
            throw PatchPumpCommandException(
              PatchPumpCommandFailureKind.timeout,
              'command 0x${cmd.toRadixString(16).padLeft(2, '0')} timed out '
              'after $maxAttempts attempts',
            );
          }
        } on PatchPumpCommandException catch (error) {
          if (error.kind != PatchPumpCommandFailureKind.deviceRejected ||
              error.errorCode != PatchPumpProtocolConstants.errorDeviceBusy ||
              attempt == maxAttempts) {
            rethrow;
          }
        }
      }
      throw const PatchPumpCommandException(
        PatchPumpCommandFailureKind.timeout,
        'command timed out',
      );
    } finally {
      if (identical(_pending, pending) && !collectMultiple) {
        _pending = null;
      }
    }
  }

  void _completeCollecting(_PendingCommand pending) {
    pending.collectionIdleTimer?.cancel();
    pending.collectionIdleTimer = null;
    final multi = pending.multiCompleter;
    if (multi != null && !multi.isCompleted) {
      multi.complete(List<PatchPumpCommandResponse>.unmodifiable(
        pending.collected,
      ));
    }
    if (identical(_pending, pending)) {
      _pending = null;
    }
  }

  void _onEvent(Map<String, dynamic> event) {
    final type = event['type'] as String?;
    if (type == 'frame' && event['frameType'] != 'invalid') {
      final cmd = event['cmd'] as int?;
      final seq = event['seq'] as int?;
      if (cmd == PatchPumpProtocolConstants.cmdFragmentAck && seq != null) {
        final waiter = _ackWaiter;
        if (waiter != null && !waiter.completer.isCompleted && seq == waiter.expectedSeq) {
          waiter.completer.complete();
          _ackWaiter = null;
        }
      }
    }

    final pending = _pending;
    if (pending == null) return;

    if (type == 'connectionState' && event['state'] == 'DISCONNECTED') {
      _failPending(
        pending,
        const PatchPumpCommandException(
          PatchPumpCommandFailureKind.transport,
          'device disconnected while waiting for response',
        ),
      );
      return;
    }
    if (type == 'writeResult' && event['success'] == false) {
      if (_matchesSequence(event['seq'] as int?, pending.seq)) {
        _failPending(
          pending,
          PatchPumpCommandException(
            PatchPumpCommandFailureKind.transport,
            event['message'] as String? ?? 'GATT write failed',
          ),
        );
      }
      return;
    }
    if (type != 'frame' || event['frameType'] == 'invalid') return;

    final cmd = event['cmd'] as int?;
    final seq = event['seq'] as int?;
    final deviceInitiated = event['deviceInitiated'] == true;

    // V1.5：设备主动上报 Seq=0，Cmd 与当前等待命令无关时忽略。
    if (deviceInitiated && cmd != pending.expectedCmd && cmd != PatchPumpProtocolConstants.cmdError) {
      return;
    }

    if (cmd == PatchPumpProtocolConstants.cmdError) {
      _failPending(
        pending,
        PatchPumpCommandException(
          PatchPumpCommandFailureKind.deviceRejected,
          event['errorName'] as String? ?? 'device rejected command',
          errorCode: event['errorCode'] as int?,
        ),
      );
      return;
    }

    if (cmd != pending.expectedCmd) return;

    // 协议：应答 Seq 须与请求 Seq 一致（多帧历史允许递增）。
    // 调试固件未对齐时可经 [PatchPumpProtocolConstants.enforceResponseSeqMatch] 暂时跳过。
    if (PatchPumpProtocolConstants.enforceResponseSeqMatch && !deviceInitiated) {
      if (pending.collectMultiple) {
        if (!_matchesSequence(seq, pending.seq, allowFollowUp: true)) {
          return;
        }
      } else if (!_matchesSequence(seq, pending.seq)) {
        return;
      }
    }

    final response = PatchPumpCommandResponse(
      seq: seq ?? 0,
      cmd: cmd!,
      payloadHex: event['payloadHex'] as String? ?? '',
      event: Map<String, dynamic>.unmodifiable(event),
      frameMode: pending.frameMode,
    );

    if (pending.collectMultiple) {
      pending.collected.add(response);
      if (!pending.singleCompleter.isCompleted) {
        pending.singleCompleter.complete(response);
      }
      unawaited(_ackAndScheduleCollectionIdle(pending, seq!, response));
      return;
    }

    if (pending.singleCompleter.isCompleted) return;
    pending.singleCompleter.complete(response);
    if (identical(_pending, pending)) {
      _pending = null;
    }
  }

  void _failPending(_PendingCommand pending, PatchPumpCommandException error) {
    pending.collectionIdleTimer?.cancel();
    if (!pending.singleCompleter.isCompleted) {
      pending.singleCompleter.completeError(error);
    }
    final multi = pending.multiCompleter;
    if (multi != null && !multi.isCompleted) {
      multi.completeError(error);
    }
    if (identical(_pending, pending)) {
      _pending = null;
    }
  }

  bool _matchesSequence(int? actual, int? request, {bool allowFollowUp = false}) {
    if (request == null) return true;
    if (actual == null) return false;
    if (actual == request) return true;
    if (!allowFollowUp) return false;
    // History multi-frame responses increment Seq per packet.
    return actual > request;
  }

  Future<void> _ackAndScheduleCollectionIdle(
    _PendingCommand pending,
    int seq,
    PatchPumpCommandResponse response,
  ) async {
    try {
      await _sendFragmentAck(seq, pending.frameMode);
    } catch (_) {
      // ACK 失败仍按空闲结束，避免一直挂起。
    }
    if (!identical(_pending, pending)) return;
    pending.collectionIdleTimer?.cancel();
    final records = response.event['records'];
    final recordCount = records is List ? records.length : 0;
    final wait = PatchPumpProtocolConstants.isFullHistoryFragment(
      cmd: response.cmd,
      recordCount: recordCount,
    )
        ? responseTimeout
        : collectionIdle;
    pending.collectionIdleTimer = Timer(wait, () {
      _completeCollecting(pending);
    });
  }

  Future<void> _waitForFragmentAckInternal({
    required int requestSeq,
    required PatchPumpFrameMode mode,
  }) async {
    _ackWaiter = _AckWaiter(expectedSeq: requestSeq);
    try {
      await _ackWaiter!.completer.future.timeout(responseTimeout);
    } on TimeoutException {
      throw PatchPumpCommandException(
        PatchPumpCommandFailureKind.timeout,
        'fragment ACK timeout for seq 0x${requestSeq.toRadixString(16)}',
      );
    } finally {
      if (_ackWaiter?.expectedSeq == requestSeq) {
        _ackWaiter = null;
      }
    }
  }

  Future<void> _sendFragmentAck(int receivedSeq, PatchPumpFrameMode mode) async {
    await _transport.sendFrameWithSeq(
      cmd: PatchPumpProtocolConstants.cmdFragmentAck,
      seq: receivedSeq,
      mode: mode,
    );
  }

  Future<void> dispose() async {
    _disposed = true;
    final pending = _pending;
    if (pending != null) {
      _failPending(
        pending,
        const PatchPumpCommandException(
          PatchPumpCommandFailureKind.disposed,
          'command runner disposed',
        ),
      );
    }
    await _eventSubscription.cancel();
  }
}
