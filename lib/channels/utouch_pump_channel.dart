import 'dart:async';

import 'package:ecare_health_flutter/ble_platform/devices/utouch_pump/utouch_pump_protocol_engine.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

typedef UtouchPumpEventHandler = void Function(Map<String, dynamic> event);

/// 异步泵事件处理器（协调器用，保证串行处理）。
typedef UtouchPumpAsyncEventHandler = Future<void> Function(
  Map<String, dynamic> event,
);

/// 联影 uAP_550S 胰岛素泵通道：BlePlatform GATT + Flutter 协议栈。
class UtouchPumpChannel {
  static const String _tag = 'UtouchPumpChannel';

  UtouchPumpChannel._();

  static final UtouchPumpChannel instance = UtouchPumpChannel._();

  final UtouchPumpProtocolEngine _engine = UtouchPumpProtocolEngine.instance;

  UtouchPumpEventHandler? _syncHandler;
  UtouchPumpAsyncEventHandler? _asyncHandler;
  Future<void>? _serializedEventChain;
  bool _handlerBound = false;

  bool get isNativeSupported => _engine.isNativeSupported;

  void _enqueueEvent(Map<String, dynamic> event) {
    _serializedEventChain = (_serializedEventChain ?? Future<void>.value()).then((_) async {
      if (_asyncHandler != null) {
        await _asyncHandler!(event);
        return;
      }
      _syncHandler?.call(event);
    }).catchError((Object e, StackTrace st) {
      LogUtil().logE(tag: _tag, msg: 'serialized event error: $e\n$st');
    });
  }

  void _bindEngineHandler() {
    if (_handlerBound) {
      return;
    }
    _engine.setEventHandler(_enqueueEvent);
    _handlerBound = true;
  }

  void _unbindEngineHandler() {
    if (!_handlerBound) {
      return;
    }
    _engine.setEventHandler(null);
    _handlerBound = false;
  }

  Future<void> waitForEventChannelReady() => _engine.waitForEventChannelReady();

  void setEventHandler(UtouchPumpEventHandler? handler) {
    if (handler == null) {
      _syncHandler = null;
      _asyncHandler = null;
      _serializedEventChain = null;
      _unbindEngineHandler();
      return;
    }
    if (!isNativeSupported) {
      return;
    }
    _asyncHandler = null;
    _syncHandler = handler;
    _bindEngineHandler();
  }

  void setSerializedAsyncEventHandler(UtouchPumpAsyncEventHandler? handler) {
    if (handler == null) {
      _syncHandler = null;
      _asyncHandler = null;
      _serializedEventChain = null;
      _unbindEngineHandler();
      return;
    }
    if (!isNativeSupported) {
      return;
    }
    _syncHandler = null;
    _asyncHandler = handler;
    _bindEngineHandler();
  }

  Future<bool> startScan() {
    _bindEngineHandler();
    return _engine.startScan();
  }

  Future<bool> stopScan() => _engine.stopScan();

  Future<bool> connect({
    required String mac,
    required String sn,
    int? pairingCode,
  }) {
    _bindEngineHandler();
    return _engine.connect(mac: mac, sn: sn, pairingCode: pairingCode);
  }

  Future<bool> submitPairingCode(int code) => _engine.submitPairingCode(code);

  Future<bool> disconnect() => _engine.disconnect();

  Future<bool> resetAfterUnbind() async {
    _unbindEngineHandler();
    _syncHandler = null;
    _asyncHandler = null;
    _serializedEventChain = null;
    return _engine.resetAfterUnbind();
  }

  Future<bool> ensureConnected({
    required String mac,
    required String sn,
    int? pairingCode,
  }) async {
    if (await isSessionReady()) {
      return true;
    }
    _bindEngineHandler();
    return _engine.connect(mac: mac, sn: sn, pairingCode: pairingCode);
  }

  Future<bool> isSessionReady() => _engine.isSessionReady();

  Future<bool> sendCommand({
    required int cmd,
    String? payloadHex,
  }) =>
      _engine.sendCommand(cmd: cmd, payloadHex: payloadHex);

  Future<void> clearPendingHostCommands() => _engine.clearPendingHostCommands();
}
