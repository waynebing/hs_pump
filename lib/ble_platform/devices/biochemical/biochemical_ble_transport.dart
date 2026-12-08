import 'dart:async';

import 'package:ecare_health_flutter/ble_platform/core/ble_orchestrator.dart';
import 'package:ecare_health_flutter/ble_platform/core/device_kind.dart';
import 'package:ecare_health_flutter/ble_platform/devices/biochemical/biochemical_data_pipeline.dart';
import 'package:ecare_health_flutter/ble_platform/devices/biochemical/biochemical_protocol_constants.dart';
import 'package:ecare_health_flutter/ble_platform/devices/biochemical/biochemical_scan_filter.dart';
import 'package:ecare_health_flutter/ble_platform/transport/ble_platform_channel.dart';

typedef BiochemicalConnectionCallback = void Function(String state, String mac, String name);

/// Biochemical analyzer GATT transport (Android): raw notify → [BiochemicalDataPipeline].
class BiochemicalBleTransport {
  BiochemicalBleTransport({
    BleOrchestrator? orchestrator,
    BlePlatformChannel? channel,
    this.onConnectionState,
  })  : _orchestrator = orchestrator ?? BleOrchestrator.shared,
        _channel = channel ?? BlePlatformChannel.instance {
    _nativeSubscription = _channel.events.listen(_onNativeEvent);
  }

  final BleOrchestrator _orchestrator;
  final BlePlatformChannel _channel;
  final BiochemicalScanFilter _scanFilter = const BiochemicalScanFilter();
  final BiochemicalConnectionCallback? onConnectionState;

  late final StreamSubscription<Map<String, dynamic>> _nativeSubscription;

  String _sessionId = '';
  String _mac = '';
  String _name = '';
  String? _pendingMac;
  String? _pendingName;

  Future<bool> startScan({String? targetMac, String? targetName}) async {
    await _orchestrator.waitUntilEventChannelReady();
    _pendingMac = targetMac?.trim().toUpperCase();
    _pendingName = targetName;
    return _orchestrator.startScan(
      serviceUuids: [BiochemicalProtocolConstants.serviceUuid],
    );
  }

  Future<bool> stopScan() => _orchestrator.stopScan();

  Future<bool> connect({required String mac, required String name}) async {
    await _orchestrator.waitUntilEventChannelReady();
    _mac = mac.trim().toUpperCase();
    _name = name;
    _sessionId = BleOrchestrator.buildSessionId(DeviceKind.biochemicalAnalyzer, _mac);
    BiochemicalDataPipeline.instance.clearBuffer();
    return _orchestrator.connect(
      deviceKind: DeviceKind.biochemicalAnalyzer,
      mac: _mac,
      serviceUuid: BiochemicalProtocolConstants.serviceUuid,
      notifyUuid: BiochemicalProtocolConstants.notifyCharacteristic,
      writeUuid: BiochemicalProtocolConstants.writeCharacteristic,
    );
  }

  Future<bool> disconnect() async {
    if (_sessionId.isEmpty) return true;
    BiochemicalDataPipeline.instance.clearBuffer();
    final ok = await _orchestrator.disconnect(_sessionId);
    _sessionId = '';
    return ok;
  }

  Future<bool> isSessionReady() {
    if (_sessionId.isEmpty) return Future.value(false);
    return _orchestrator.isSessionReady(_sessionId);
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
          unawaited(BiochemicalDataPipeline.instance.handleNotifyHex(hex));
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
        !name.startsWith(_pendingName!)) {
      return;
    }
    unawaited(connect(mac: mac, name: name));
  }

  Future<void> dispose() async {
    await _nativeSubscription.cancel();
  }
}
