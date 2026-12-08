import 'dart:async';

import 'package:ecare_health_flutter/ble_platform/core/ble_orchestrator.dart';
import 'package:ecare_health_flutter/ble_platform/core/device_kind.dart';
import 'package:ecare_health_flutter/ble_platform/devices/libre2_cgm/libre2_cgm_protocol_constants.dart';
import 'package:ecare_health_flutter/ble_platform/transport/ble_platform_channel.dart';
import 'package:ecare_health_flutter/utils/byte_utils.dart';

typedef Libre2NotifyCallback = void Function(
  String characteristicUuid,
  String payloadHex,
);

typedef Libre2ConnectionCallback = void Function(String state);

/// Libre2 raw GATT transport (Android BlePlatform only).
class Libre2CgmBleTransport {
  Libre2CgmBleTransport({
    BleOrchestrator? orchestrator,
    BlePlatformChannel? channel,
    this.onConnectionState,
    this.onNotify,
  })  : _orchestrator = orchestrator ?? BleOrchestrator.shared,
        _channel = channel ?? BlePlatformChannel.instance {
    _nativeSubscription = _channel.events.listen(_onNativeEvent);
  }

  final BleOrchestrator _orchestrator;
  final BlePlatformChannel _channel;
  final Libre2ConnectionCallback? onConnectionState;
  final Libre2NotifyCallback? onNotify;

  late final StreamSubscription<Map<String, dynamic>> _nativeSubscription;

  String _sessionId = '';
  String _mac = '';

  String get sessionId => _sessionId;
  String get mac => _mac;

  Future<bool> connect({required String mac, required String name}) async {
    await _orchestrator.waitUntilEventChannelReady();
    _mac = mac.trim().toUpperCase();
    _sessionId = BleOrchestrator.buildSessionId(DeviceKind.libre2Cgm, _mac);
    return _orchestrator.connect(
      deviceKind: DeviceKind.libre2Cgm,
      mac: _mac,
      serviceUuid: Libre2CgmProtocolConstants.serviceUuid,
      notifyUuid: Libre2CgmProtocolConstants.loginCharacteristic,
      writeUuid: Libre2CgmProtocolConstants.loginCharacteristic,
    );
  }

  Future<bool> disconnect() async {
    if (_sessionId.isEmpty) return true;
    final ok = await _orchestrator.disconnect(_sessionId);
    _sessionId = '';
    return ok;
  }

  Future<bool> writeLoginCommand(List<int> bytes) async {
    if (_sessionId.isEmpty) return false;
    return _orchestrator.writeCharacteristic(
      sessionId: _sessionId,
      serviceUuid: Libre2CgmProtocolConstants.serviceUuid,
      characteristicUuid: Libre2CgmProtocolConstants.loginCharacteristic,
      payloadHex: ByteUtil.bytesToHexString(bytes),
      requestId: 'libre2_${DateTime.now().microsecondsSinceEpoch}',
    );
  }

  Future<bool> enableDataNotify() {
    return _orchestrator.enableNotify(
      sessionId: _sessionId,
      serviceUuid: Libre2CgmProtocolConstants.serviceUuid,
      characteristicUuid: Libre2CgmProtocolConstants.dataCharacteristic,
    );
  }

  void _onNativeEvent(Map<String, dynamic> event) {
    if (_sessionId.isNotEmpty &&
        event['sessionId'] != null &&
        event['sessionId'] != _sessionId) {
      return;
    }
    switch (event['type'] as String?) {
      case 'connectionState':
        onConnectionState?.call(event['state'] as String? ?? '');
      case 'sessionReady':
        onConnectionState?.call('READY');
      case 'notify':
        final charUuid = event['characteristicUuid'] as String? ?? '';
        final hex = event['payloadHex'] as String? ?? '';
        if (hex.isNotEmpty) {
          onNotify?.call(charUuid, hex);
        }
      case 'notifyEnabled':
        onConnectionState?.call('DATA_NOTIFY');
      case 'error':
        onConnectionState?.call('ERROR');
    }
  }

  Future<void> dispose() async {
    await _nativeSubscription.cancel();
  }
}
