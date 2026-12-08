import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:ecare_health_flutter/ble_platform/core/ble_orchestrator.dart';
import 'package:ecare_health_flutter/ble_platform/core/device_kind.dart';
import 'package:ecare_health_flutter/ble_platform/devices/utouch_pump/utouch_pump_cipher_pipeline.dart';
import 'package:ecare_health_flutter/ble_platform/devices/utouch_pump/utouch_pump_frame_codec.dart';
import 'package:ecare_health_flutter/ble_platform/devices/utouch_pump/utouch_pump_scan_filter.dart';
import 'package:ecare_health_flutter/ble_platform/devices/utouch_pump/utouch_pump_slot_coordinator.dart';
import 'package:ecare_health_flutter/ble_platform/devices/utouch_pump/utouch_pump_transport_util.dart';
import 'package:ecare_health_flutter/ble_platform/transport/ble_platform_channel.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/utouch/protocol/pump_constants.dart';
import 'package:ecare_health_flutter/pump/utouch/protocol/pump_frame.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_byte_util.dart';

import 'utouch_pump_crypto.dart';

typedef UtouchPumpEngineEventHandler = void Function(Map<String, dynamic> event);

enum _ConnectPhase {
  idle,
  connecting,
  readKey,
  enableNotify,
  session,
}

class _PendingHostSend {
  const _PendingHostSend(this.cmd16, this.afterCmd);

  final int cmd16;
  final List<int>? afterCmd;
}

/// uTouch 泵 BLE 协议引擎：扫描 / 连接 / 鉴权 / 加解密 / 指令串行。
class UtouchPumpProtocolEngine {
  UtouchPumpProtocolEngine({
    BleOrchestrator? orchestrator,
    BlePlatformChannel? channel,
  })  : _orchestrator = orchestrator ?? BleOrchestrator.shared,
        _channel = channel ?? BlePlatformChannel.instance {
    _nativeSubscription = _channel.events.listen(_onNativeEvent);
  }

  static final UtouchPumpProtocolEngine instance = UtouchPumpProtocolEngine();

  static const String _tag = 'UtouchPumpProtocolEngine';
  static const Duration _protocolAckTimeout = Duration(seconds: 20);
  static const Duration _indexedHistoryAckTimeout = Duration(seconds: 60);
  static const Duration _readKeyTimeout = Duration(seconds: 8);

  static const int _pairingSuccess = 1;
  static const int _pairingWrongOnce = 2;

  final BleOrchestrator _orchestrator;
  final BlePlatformChannel _channel;
  final UtouchPumpScanFilter _scanFilter = const UtouchPumpScanFilter();
  final UtouchPumpCipherPipeline _cipherPipeline = UtouchPumpCipherPipeline();
  final Queue<_PendingHostSend> _hostCmdQueue = Queue<_PendingHostSend>();

  late final StreamSubscription<Map<String, dynamic>> _nativeSubscription;

  UtouchPumpEngineEventHandler? _eventHandler;

  String _sessionId = '';
  String _mac = '';
  String _sn = '';
  Uint8List? _sessionKey;
  int _savedPairingCode = -1;
  int? _pendingPairingCode;

  _ConnectPhase _phase = _ConnectPhase.idle;
  bool _authenticated = false;
  bool _awaitingPairingInput = false;
  bool _scanning = false;
  int _readKeyAttempts = 0;

  bool _awaitingProtocolAck = false;
  bool _pendingExpectsHistoryDone = false;
  int _pendingHostCmd16 = -1;

  Timer? _protocolAckTimer;
  Timer? _readKeyTimer;

  bool get isNativeSupported => _channel.isNativeSupported;

  void setEventHandler(UtouchPumpEngineEventHandler? handler) {
    _eventHandler = handler;
  }

  Future<void> waitForEventChannelReady() => _orchestrator.waitUntilEventChannelReady();

  Future<bool> startScan() async {
    if (!isNativeSupported) return false;
    await waitForEventChannelReady();
    final ok = await _orchestrator.startScan();
    _scanning = ok;
    return ok;
  }

  Future<bool> stopScan() async {
    if (!isNativeSupported) return false;
    final ok = await _orchestrator.stopScan();
    _scanning = false;
    _emit({'type': 'scanStopped'});
    return ok;
  }

  Future<bool> connect({
    required String mac,
    String? sn,
    int? pairingCode,
  }) async {
    if (!isNativeSupported) return false;
    await stopScan();
    final normalizedMac = mac.trim().toUpperCase();
    if (normalizedMac.isEmpty) {
      _emitError('mac empty');
      return false;
    }

    if (_sessionId.isNotEmpty) {
      await disconnect();
    }

    _resetSessionState(keepPairingCode: false);
    _mac = normalizedMac;
    _sn = sn?.trim() ?? '';
    _savedPairingCode = pairingCode != null && pairingCode > 0 ? pairingCode : -1;
    _awaitingPairingInput = _savedPairingCode <= 0;
    _authenticated = false;
    _sessionId = BleOrchestrator.buildSessionId(DeviceKind.utouchPump, _mac);

    _emit({
      'type': 'connectionState',
      'state': 'CONNECTING',
      'mac': _mac,
    });

    final accepted = await _orchestrator.connect(
      deviceKind: DeviceKind.utouchPump,
      mac: _mac,
      sn: _sn,
      serviceUuid: PumpConstants.serviceUuid,
      notifyUuid: PumpConstants.characteristicUuid,
      writeUuid: PumpConstants.characteristicUuid,
      autoEnableNotify: false,
    );
    if (!accepted) {
      _emitError('connect rejected');
      return false;
    }
    _phase = _ConnectPhase.connecting;
    return true;
  }

  Future<bool> disconnect() async {
    final mac = _mac;
    if (_sessionId.isNotEmpty) {
      await _orchestrator.disconnect(_sessionId);
    }
    _resetSessionState(keepPairingCode: true);
    UtouchPumpSlotCoordinator.instance.onDisconnected();
    _emit({
      'type': 'connectionState',
      'state': 'DISCONNECTED',
      'mac': mac,
    });
    return true;
  }

  Future<bool> submitPairingCode(int code) async {
    if (code < 0 || code > 999999) {
      _emitError('pairing code must be 0..999999');
      return false;
    }
    _savedPairingCode = code;
    _pendingPairingCode = code;
    _flushPendingPairingCode();
    return true;
  }

  Future<bool> sendCommand({
    required int cmd,
    String? payloadHex,
  }) async {
    if (!_authenticated || _sessionKey == null) {
      LogUtil().logW(tag: _tag, msg: 'sendCommand skipped: not authenticated');
      return false;
    }
    if (cmd == PumpConstants.cmdHostDisconnect) {
      _clearHostCmdQueue();
      await _enqueuePlainOutbound(
        UtouchPumpFrameCodec.buildHostDisconnect(),
        operationName: 'HOST_DISCONNECT',
      );
      return true;
    }

    List<int>? payload;
    if (payloadHex != null && payloadHex.isNotEmpty) {
      payload = PumpByteUtil.hexToBytes(payloadHex);
    }

    if (_awaitingProtocolAck && _pendingHostCmd16 == cmd) {
      LogUtil().logW(
        tag: _tag,
        msg: 'sendCommand skipped: already awaiting cmd=0x${UtouchPumpTransportUtil.formatCmdHex(cmd)}',
      );
      return false;
    }

    _hostCmdQueue.addLast(_PendingHostSend(cmd, payload));
    await _dispatchNextSerializedHostCommand();
    return true;
  }

  Future<void> clearPendingHostCommands() async {
    _protocolAckTimer?.cancel();
    _protocolAckTimer = null;
    _hostCmdQueue.clear();
    _awaitingProtocolAck = false;
    _pendingHostCmd16 = -1;
    _pendingExpectsHistoryDone = false;
  }

  Future<bool> isSessionReady() async {
    return _authenticated && _sessionKey != null && _phase == _ConnectPhase.session;
  }

  Future<bool> resetAfterUnbind() async {
    await stopScan();
    await disconnect();
    _sn = '';
    _mac = '';
    _savedPairingCode = -1;
    return true;
  }

  void _onNativeEvent(Map<String, dynamic> event) {
    final type = event['type'] as String?;
    if (type == 'scanResult') {
      _handleScanResult(event);
      return;
    }
    if (_sessionId.isNotEmpty && event['sessionId'] != null && event['sessionId'] != _sessionId) {
      return;
    }
    switch (type) {
      case 'connectionState':
        _handleConnectionState(event);
      case 'gattDiscovered':
        unawaited(_onGattDiscovered());
      case 'readResult':
        _handleReadResult(event);
      case 'notifyEnabled':
        unawaited(_onNotifyEnabled());
      case 'notify':
        _handleNotify(event);
      case 'writeResult':
        break;
      case 'error':
        _emitError(event['message'] as String? ?? '');
        if (_sessionId.isNotEmpty) {
          unawaited(disconnect());
        }
    }
  }

  void _handleScanResult(Map<String, dynamic> event) {
    if (!_scanning) return;

    final mac = (event['mac'] as String?)?.toUpperCase() ?? '';
    if (mac.isEmpty) return;

    final advertisementHex = event['advertisementHex'] as String?;
    final serviceDataRaw = event['serviceData'];
    final serviceData = <String, String>{};
    if (serviceDataRaw is Map) {
      serviceDataRaw.forEach((key, value) {
        serviceData['$key'] = '$value';
      });
    }
    final serviceUuidsRaw = event['serviceUuids'];
    final serviceUuids = <String>[];
    if (serviceUuidsRaw is List) {
      for (final item in serviceUuidsRaw) {
        serviceUuids.add('$item');
      }
    }

    if (!_scanFilter.isLikelyUtouchPump(
      advertisementHex: advertisementHex,
      serviceData: serviceData,
      serviceUuids: serviceUuids,
    )) {
      return;
    }

    final sn = _scanFilter.parseDisplaySn(
      advertisementHex: advertisementHex,
      serviceData: serviceData,
    );
    if (!_scanFilter.isValidDisplaySn(sn)) {
      return;
    }

    _emit({
      'type': 'scanResult',
      'mac': mac,
      'sn': sn,
      'name': event['name'] ?? '',
      'rssi': event['rssi'],
    });
  }

  void _handleConnectionState(Map<String, dynamic> event) {
    final state = event['state'] as String? ?? '';
    final mac = (event['mac'] as String?)?.toUpperCase() ?? _mac;
    _emit({
      'type': 'connectionState',
      'state': state,
      'mac': mac,
    });
    if (state == 'DISCONNECTED') {
      _resetSessionState(keepPairingCode: true);
      UtouchPumpSlotCoordinator.instance.onDisconnected();
    }
  }

  Future<void> _onGattDiscovered() async {
    if (_sessionId.isEmpty || _phase != _ConnectPhase.connecting) {
      return;
    }
    _phase = _ConnectPhase.readKey;
    _readKeyAttempts = 1;
    await _readObfuscatedKey();
  }

  Future<void> _readObfuscatedKey() async {
    _readKeyTimer?.cancel();
    _readKeyTimer = Timer(_readKeyTimeout, () {
      unawaited(_onReadKeyTimeout());
    });
    await _orchestrator.readCharacteristic(
      sessionId: _sessionId,
      serviceUuid: PumpConstants.serviceUuid,
      characteristicUuid: PumpConstants.characteristicUuid,
    );
  }

  Future<void> _onReadKeyTimeout() async {
    if (_phase != _ConnectPhase.readKey) {
      return;
    }
    if (_readKeyAttempts < 2) {
      _readKeyAttempts++;
      await _readObfuscatedKey();
      return;
    }
    _emitError('read key timeout');
    await disconnect();
  }

  void _handleReadResult(Map<String, dynamic> event) {
    if (_phase != _ConnectPhase.readKey) {
      return;
    }
    _readKeyTimer?.cancel();
    _readKeyTimer = null;

    final payloadHex = event['payloadHex'] as String? ?? '';
    if (payloadHex.isEmpty) {
      _emitError('obfuscated key length invalid');
      unawaited(disconnect());
      return;
    }

    final obfuscated = PumpByteUtil.hexToBytes(payloadHex);
    if (obfuscated.length < PumpConstants.obfuscatedKeyLen) {
      _emitError('obfuscated key length invalid');
      unawaited(disconnect());
      return;
    }

    _sessionKey = UtouchPumpCrypto.generateKey(obfuscated);
    if (_sessionKey == null) {
      _emitError('generateKey failed');
      unawaited(disconnect());
      return;
    }

    _phase = _ConnectPhase.enableNotify;
    unawaited(_enableNotify());
  }

  Future<void> _enableNotify() async {
    final ok = await _orchestrator.enableNotify(
      sessionId: _sessionId,
      serviceUuid: PumpConstants.serviceUuid,
      characteristicUuid: PumpConstants.characteristicUuid,
    );
    if (!ok) {
      _emitError('enable notify failed');
      await disconnect();
    }
  }

  Future<void> _onNotifyEnabled() async {
    if (_phase != _ConnectPhase.enableNotify) {
      return;
    }
    _phase = _ConnectPhase.session;

    if (_pendingPairingCode != null) {
      await _sendPairingCode(_pendingPairingCode!);
      _pendingPairingCode = null;
    } else if (_savedPairingCode > 0) {
      await _sendPairingCode(_savedPairingCode);
    } else {
      await _enqueuePlainOutbound(
        UtouchPumpFrameCodec.buildPairingRequest(),
        operationName: 'PAIR_REQUEST',
      );
    }
  }

  void _handleNotify(Map<String, dynamic> event) {
    final payloadHex = event['payloadHex'] as String? ?? '';
    if (payloadHex.isEmpty || _sessionKey == null) {
      return;
    }
    final chunk = PumpByteUtil.hexToBytes(payloadHex);
    final ok = _cipherPipeline.feedCipherChunk(
      _sessionKey,
      chunk,
      _onCompletePlainFrame,
    );
    if (!ok) {
      _emitError('cipher pipeline decrypt failed');
      unawaited(disconnect());
    }
  }

  void _onCompletePlainFrame(List<int> frame) {
    _routePlainFrame(frame);
    _onInboundPlainFrameMaybeCompletePending(frame);
  }

  void _routePlainFrame(List<int> frame) {
    if (frame.length < 6) {
      return;
    }
    final cmd = PumpFrame.readCommand(frame);
    final payload = PumpFrame.readPayload(frame);
    final event = <String, dynamic>{
      'type': 'plainFrame',
      'cmd': cmd,
      'frameHex': PumpByteUtil.bytesToHexString(frame),
      'pumpSN': _sn,
      'pumpMac': _mac,
    };
    if (payload.isNotEmpty) {
      event['payloadHex'] = PumpByteUtil.bytesToHexString(payload);
    }
    _emit(event);

    if (!_authenticated) {
      _routePairing(cmd, frame);
    }
  }

  void _routePairing(int cmd, List<int> frame) {
    if (cmd == PumpConstants.cmdPairRequest) {
      if (_awaitingPairingInput) {
        _emit({'type': 'pairingCodeRequired'});
      }
      return;
    }
    if (cmd == PumpConstants.cmdPairCode) {
      final result = _readPairingResult(frame);
      if (result == _pairingWrongOnce) {
        _savedPairingCode = -1;
        _prepareForPairingRetry();
      }
      _emit({
        'type': 'pairingCodeResult',
        'result': result,
      });
      if (result == _pairingSuccess) {
        _authenticated = true;
        _awaitingPairingInput = false;
        UtouchPumpSlotCoordinator.instance.onSessionReady(mac: _mac);
        _emit({
          'type': 'sessionReady',
          'mac': _mac,
          'sn': _sn,
          'pairingCode': _savedPairingCode > 0 ? _savedPairingCode : 0,
        });
      } else if (result == _pairingWrongOnce) {
        _emit({'type': 'pairingCodeRequired'});
      }
    }
  }

  int _readPairingResult(List<int> frame) {
    if (frame.length > 6) {
      return frame[6] & 0xff;
    }
    final payload = PumpFrame.readPayload(frame);
    if (payload.isNotEmpty) {
      return payload[0] & 0xff;
    }
    return -1;
  }

  void _prepareForPairingRetry() {
    _savedPairingCode = -1;
    _pendingPairingCode = null;
    _awaitingPairingInput = true;
    _authenticated = false;
  }

  void _flushPendingPairingCode() {
    if (_pendingPairingCode == null || _sessionKey == null || _phase != _ConnectPhase.session) {
      return;
    }
    final code = _pendingPairingCode!;
    _pendingPairingCode = null;
    unawaited(_sendPairingCode(code));
  }

  Future<void> _sendPairingCode(int code) async {
    await _enqueuePlainOutbound(
      UtouchPumpFrameCodec.buildPairingCodeFrame(code),
      operationName: 'PAIR_CODE',
    );
  }

  Future<void> _enqueuePlainOutbound(
    List<int> plain, {
    required String operationName,
  }) async {
    if (_sessionId.isEmpty || _sessionKey == null) {
      return;
    }
    final cipher = UtouchPumpCrypto.aesEcbEncrypt(_sessionKey!, plain);
    if (cipher == null) {
      _emitError('encrypt fail');
      await disconnect();
      return;
    }
    final requestId = '${operationName}_${DateTime.now().microsecondsSinceEpoch}';
    await _channel.writeCharacteristic(
      sessionId: _sessionId,
      serviceUuid: PumpConstants.serviceUuid,
      characteristicUuid: PumpConstants.characteristicUuid,
      payloadHex: PumpByteUtil.bytesToHexString(cipher),
      requestId: requestId,
    );
  }

  bool _expectsHistoryStreamDone(int cmd16) {
    switch (cmd16) {
      case PumpConstants.cmdHistoryRecentBolus2h:
      case PumpConstants.cmdHistoryRecentTemp5h:
      case PumpConstants.cmdHistoryLargeBolus:
      case PumpConstants.cmdHistoryTempBasal:
      case PumpConstants.cmdHistoryChangeMed:
      case PumpConstants.cmdHistoryDailyTotal:
      case PumpConstants.cmdHistoryAlarm:
      case PumpConstants.cmdQueryHistoryFromIndex:
        return true;
      default:
        return false;
    }
  }

  Future<void> _dispatchNextSerializedHostCommand() async {
    if (_awaitingProtocolAck || _hostCmdQueue.isEmpty) {
      return;
    }
    final head = _hostCmdQueue.first;
    _awaitingProtocolAck = true;
    _pendingExpectsHistoryDone = _expectsHistoryStreamDone(head.cmd16);
    _pendingHostCmd16 = head.cmd16;
    _scheduleProtocolAckTimeout(head.cmd16);

    await _enqueuePlainOutbound(
      UtouchPumpFrameCodec.buildHostPlainFrame(head.cmd16, head.afterCmd),
      operationName: 'HOST_CMD_0x${UtouchPumpTransportUtil.formatCmdHex(head.cmd16)}',
    );
  }

  void _scheduleProtocolAckTimeout(int pendingCmd16) {
    _protocolAckTimer?.cancel();
    final timeout =
        pendingCmd16 == PumpConstants.cmdQueryHistoryFromIndex ? _indexedHistoryAckTimeout : _protocolAckTimeout;
    _protocolAckTimer = Timer(timeout, () {
      if (!_awaitingProtocolAck) {
        return;
      }
      final timedCmd = _pendingHostCmd16;
      if (_hostCmdQueue.isNotEmpty) {
        _hostCmdQueue.removeFirst();
      }
      _awaitingProtocolAck = false;
      _pendingHostCmd16 = -1;
      if (timedCmd >= 0) {
        _emit({
          'type': 'hostCommandFinished',
          'cmd': timedCmd,
          'pumpSN': _sn,
          'pumpMac': _mac,
        });
      }
      unawaited(_dispatchNextSerializedHostCommand());
    });
  }

  void _bumpProtocolAckTimeout() {
    if (!_awaitingProtocolAck) {
      return;
    }
    _scheduleProtocolAckTimeout(_pendingHostCmd16);
  }

  void _onInboundPlainFrameMaybeCompletePending(List<int> frame) {
    if (frame.length < 6 || !_authenticated) {
      return;
    }
    if (!_awaitingProtocolAck) {
      return;
    }

    final respCmd = PumpFrame.readCommand(frame);
    var unlock = false;

    if (_pendingExpectsHistoryDone) {
      if (_pendingHostCmd16 == PumpConstants.cmdQueryHistoryFromIndex &&
          respCmd == PumpConstants.cmdQueryHistoryFromIndex) {
        if (UtouchPumpTransportUtil.isIndexedHistoryStreamBatchEnd(frame)) {
          unlock = true;
        } else {
          _bumpProtocolAckTimeout();
        }
      } else {
        unlock = respCmd == PumpConstants.cmdHistoryDone;
      }
    } else {
      final pumpAck = UtouchPumpTransportUtil.isPumpResponseFrame(frame) &&
          respCmd != PumpConstants.cmdPairRequest &&
          respCmd != PumpConstants.cmdPairCode;
      final cmdEcho = respCmd == _pendingHostCmd16;
      unlock = pumpAck || cmdEcho;
    }

    if (!unlock) {
      return;
    }

    final completedCmd = _pendingHostCmd16;
    _protocolAckTimer?.cancel();
    _protocolAckTimer = null;
    if (_hostCmdQueue.isNotEmpty) {
      _hostCmdQueue.removeFirst();
    }
    _awaitingProtocolAck = false;
    _pendingHostCmd16 = -1;

    if (completedCmd >= 0) {
      _emit({
        'type': 'hostCommandFinished',
        'cmd': completedCmd,
        'pumpSN': _sn,
        'pumpMac': _mac,
      });
    }
    unawaited(_dispatchNextSerializedHostCommand());
  }

  void _clearHostCmdQueue() {
    _protocolAckTimer?.cancel();
    _protocolAckTimer = null;
    _hostCmdQueue.clear();
    _awaitingProtocolAck = false;
    _pendingHostCmd16 = -1;
    _pendingExpectsHistoryDone = false;
  }

  void _resetSessionState({required bool keepPairingCode}) {
    _protocolAckTimer?.cancel();
    _protocolAckTimer = null;
    _readKeyTimer?.cancel();
    _readKeyTimer = null;
    _phase = _ConnectPhase.idle;
    _sessionId = '';
    if (!keepPairingCode) {
      _savedPairingCode = -1;
    }
    _pendingPairingCode = null;
    _sessionKey = null;
    _authenticated = false;
    _awaitingPairingInput = false;
    _readKeyAttempts = 0;
    _cipherPipeline.reset();
    _clearHostCmdQueue();
  }

  void _emitError(String message) {
    _emit({
      'type': 'error',
      'message': message,
    });
  }

  void _emit(Map<String, dynamic> event) {
    final handler = _eventHandler;
    if (handler == null) {
      return;
    }
    scheduleMicrotask(() => handler(event));
  }

  Future<void> dispose() async {
    await _nativeSubscription.cancel();
    _protocolAckTimer?.cancel();
    _readKeyTimer?.cancel();
  }
}
