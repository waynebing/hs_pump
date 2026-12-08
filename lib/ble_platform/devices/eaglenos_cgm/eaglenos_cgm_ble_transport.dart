import 'dart:async';
import 'dart:io';

import 'package:ecare_health_flutter/ble_platform/core/ble_orchestrator.dart';
import 'package:ecare_health_flutter/ble_platform/core/device_kind.dart';
import 'package:ecare_health_flutter/ble_platform/devices/eaglenos_cgm/eaglenos_cgm_protocol_constants.dart';
import 'package:ecare_health_flutter/ble_platform/devices/eaglenos_cgm/eaglenos_cgm_scan_filter.dart';
import 'package:ecare_health_flutter/ble_platform/transport/ble_platform_channel.dart';

typedef EaglenosScanCallback = void Function(String mac, String name);
typedef EaglenosNotifyCallback = void Function(String payloadHex);
typedef EaglenosConnectionCallback = void Function(String state, String mac, String name);

/// Eaglenos CGM GATT transport via BlePlatform.
class EaglenosCgmBleTransport {
  EaglenosCgmBleTransport({
    BleOrchestrator? orchestrator,
    BlePlatformChannel? channel,
    this.onConnectionState,
    this.onNotify,
    this.onScanResult,
  })  : _orchestrator = orchestrator ?? BleOrchestrator.shared,
        _channel = channel ?? BlePlatformChannel.instance {
    _nativeSubscription = _channel.events.listen(_onNativeEvent);
  }

  final BleOrchestrator _orchestrator;
  final BlePlatformChannel _channel;
  final EaglenosConnectionCallback? onConnectionState;
  final EaglenosNotifyCallback? onNotify;
  final EaglenosScanCallback? onScanResult;
  final EaglenosCgmScanFilter _scanFilter = const EaglenosCgmScanFilter();

  late final StreamSubscription<Map<String, dynamic>> _nativeSubscription;

  String _sessionId = '';
  String _mac = '';
  String _name = '';
  String? _pendingMac;
  String? _pendingName;
  bool _emitScanDialog = false;

  Future<bool> startScan({
    String? targetMac,
    String? targetName,
    bool emitScanDialog = false,
  }) async {
    await _orchestrator.waitUntilEventChannelReady();
    _pendingMac = targetMac?.trim().toUpperCase();
    _pendingName = targetName;
    _emitScanDialog = emitScanDialog;
    return _orchestrator.startScan();
  }

  Future<bool> stopScan() => _orchestrator.stopScan();

  Future<bool> connect({required String mac, required String name}) async {
    await _orchestrator.waitUntilEventChannelReady();
    await stopScan();
    _mac = mac.trim().toUpperCase();
    _name = name;
    _sessionId = BleOrchestrator.buildSessionId(DeviceKind.eaglenosCgm, _mac);
    final accepted = await _orchestrator.connect(
      deviceKind: DeviceKind.eaglenosCgm,
      mac: _mac,
      serviceUuid: EaglenosCgmProtocolConstants.serviceUuid,
      notifyUuid: EaglenosCgmProtocolConstants.notifyCharacteristic,
      writeUuid: EaglenosCgmProtocolConstants.writeCharacteristic,
    );
    if (accepted && Platform.isAndroid) {
      await _orchestrator.requestMtu(sessionId: _sessionId, mtu: 255);
    }
    return accepted;
  }

  Future<bool> disconnect() async {
    if (_sessionId.isEmpty) return true;
    final ok = await _orchestrator.disconnect(_sessionId);
    _sessionId = '';
    return ok;
  }

  Future<bool> writeCommandHex(String payloadHex) async {
    if (_sessionId.isEmpty || payloadHex.isEmpty) return false;
    return _orchestrator.writeCharacteristic(
      sessionId: _sessionId,
      serviceUuid: EaglenosCgmProtocolConstants.serviceUuid,
      characteristicUuid: EaglenosCgmProtocolConstants.writeCharacteristic,
      payloadHex: payloadHex,
      requestId: 'eaglenos_${DateTime.now().microsecondsSinceEpoch}',
    );
  }

  void _onNativeEvent(Map<String, dynamic> event) {
    final type = event['type'] as String?;
    if (type == 'scanResult') {
      _handleScan(event);
      return;
    }
    if (_sessionId.isNotEmpty &&
        event['sessionId'] != null &&
        event['sessionId'] != _sessionId) {
      return;
    }
    switch (type) {
      case 'connectionState':
        onConnectionState?.call(
          event['state'] as String? ?? '',
          _mac,
          _name,
        );
      case 'sessionReady':
        onConnectionState?.call('READY', _mac, _name);
      case 'notify':
        final hex = event['payloadHex'] as String? ?? '';
        if (hex.isNotEmpty) {
          onNotify?.call(hex);
        }
      case 'error':
        break;
    }
  }

  void _handleScan(Map<String, dynamic> event) {
    final mac = (event['mac'] as String?)?.toUpperCase() ?? '';
    final name = event['name'] as String? ?? '';
    if (!_scanFilter.matches(name: name, mac: mac)) return;
    if (_pendingMac != null &&
        _pendingMac!.isNotEmpty &&
        mac != _pendingMac) {
      return;
    }
    if (_pendingName != null &&
        _pendingName!.isNotEmpty &&
        !name.toLowerCase().startsWith(_pendingName!.toLowerCase())) {
      return;
    }
    if (_emitScanDialog) {
      onScanResult?.call(mac, name);
      return;
    }
    unawaited(connect(mac: mac, name: name));
  }

  Future<void> dispose() async {
    await _nativeSubscription.cancel();
  }
}
