import 'package:ecare_health_flutter/ble_platform/core/connection_slot.dart';
import 'package:ecare_health_flutter/ble_platform/core/device_kind.dart';
import 'package:ecare_health_flutter/ble_platform/core/ble_scan_lease.dart';
import 'package:ecare_health_flutter/ble_platform/transport/ble_platform_channel.dart';
import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

/// Global BLE orchestrator: connection slots, scan leases, external pump sessions.
class BleOrchestrator {
  BleOrchestrator([BlePlatformChannel? channel])
      : _channel = channel ?? BlePlatformChannel.instance;

  static final BleOrchestrator shared = BleOrchestrator();

  static const String _tag = 'BleOrchestrator';

  final BlePlatformChannel _channel;
  final Map<ConnectionSlot, BleSessionHandle> _activeBySlot = {};
  final Map<String, BleSessionHandle> _sessionsById = {};

  BleScanLease? _scanLease;

  Stream<Map<String, dynamic>> get nativeEvents => _channel.events;

  BleScanLease? get activeScanLease => _scanLease;

  BleSessionHandle? sessionForSlot(ConnectionSlot slot) => _activeBySlot[slot];

  BleSessionHandle? sessionById(String sessionId) => _sessionsById[sessionId];

  static String buildSessionId(DeviceKind kind, String mac) =>
      '${kind.id}_${mac.trim().toUpperCase()}';

  Future<bool> acquireScanLease(BleScanLease lease) async {
    if (_scanLease == lease) return true;
    await _releaseActiveScanLease();
    _scanLease = lease;
    LogUtil().logI(tag: _tag, msg: 'acquireScanLease $lease');
    return true;
  }

  Future<void> releaseScanLease(BleScanLease lease) async {
    if (_scanLease != lease) return;
    LogUtil().logI(tag: _tag, msg: 'releaseScanLease $lease');
    await _releaseActiveScanLease();
    _scanLease = null;
  }

  Future<void> _releaseActiveScanLease() async {
    final lease = _scanLease;
    if (lease == null) return;
    switch (lease) {
      case BleScanLease.utouchPumpBind:
      case BleScanLease.utouchPumpSnPending:
        await UtouchPumpChannel.instance.stopScan();
      case BleScanLease.patchPumpDiscovery:
      case BleScanLease.generalDiscovery:
        await _channel.stopScan();
    }
  }

  /// Devices on legacy/hybrid channels (e.g. uTouch) occupy slot without GATT engine session.
  void registerExternalSession({
    required ConnectionSlot slot,
    required DeviceKind deviceKind,
    required String mac,
  }) {
    final sessionId = 'external_${buildSessionId(deviceKind, mac)}';
    final existing = _activeBySlot[slot];
    if (existing != null && existing.sessionId != sessionId) {
      _sessionsById.remove(existing.sessionId);
    }
    final handle = BleSessionHandle(
      sessionId: sessionId,
      deviceKind: deviceKind,
      mac: mac.trim().toUpperCase(),
      slot: slot,
    );
    _activeBySlot[slot] = handle;
    _sessionsById[sessionId] = handle;
  }

  void unregisterExternalSession(ConnectionSlot slot) {
    final handle = _activeBySlot.remove(slot);
    if (handle != null) {
      _sessionsById.remove(handle.sessionId);
    }
  }

  Future<bool> connect({
    required DeviceKind deviceKind,
    required String mac,
    String? sn,
    String? serviceUuid,
    String? notifyUuid,
    String? writeUuid,
    bool autoEnableNotify = true,
  }) async {
    final slot = slotForDeviceKind(deviceKind);
    final sessionId = buildSessionId(deviceKind, mac);
    final existing = _activeBySlot[slot];
    if (existing != null && existing.sessionId != sessionId) {
      if (existing.sessionId.startsWith('external_')) {
        unregisterExternalSession(slot);
      } else {
        await disconnect(existing.sessionId);
      }
    }
    final accepted = await _channel.connect(
      sessionId: sessionId,
      deviceKind: deviceKind.id,
      mac: mac,
      serviceUuid: serviceUuid,
      notifyUuid: notifyUuid,
      writeUuid: writeUuid,
      autoEnableNotify: autoEnableNotify,
    );
    if (!accepted) return false;
    final handle = BleSessionHandle(
      sessionId: sessionId,
      deviceKind: deviceKind,
      mac: mac.trim().toUpperCase(),
      slot: slot,
    );
    _activeBySlot[slot] = handle;
    _sessionsById[sessionId] = handle;
    return true;
  }

  Future<bool> disconnect(String sessionId) async {
    final handle = _sessionsById.remove(sessionId);
    if (handle != null && _activeBySlot[handle.slot]?.sessionId == sessionId) {
      _activeBySlot.remove(handle.slot);
    }
    if (sessionId.startsWith('external_')) {
      return true;
    }
    return _channel.disconnect(sessionId: sessionId);
  }

  Future<bool> isSessionReady(String sessionId) {
    if (sessionId.startsWith('external_')) {
      return Future.value(true);
    }
    return _channel.isSessionReady(sessionId: sessionId);
  }

  Future<bool> startScan({List<String>? serviceUuids}) =>
      _channel.startScan(serviceUuids: serviceUuids);

  Future<bool> stopScan() => _channel.stopScan();

  Future<bool> requestMtu({
    required String sessionId,
    int mtu = 247,
  }) =>
      _channel.requestMtu(sessionId: sessionId, mtu: mtu);

  Future<bool> writeCharacteristic({
    required String sessionId,
    required String serviceUuid,
    required String characteristicUuid,
    required String payloadHex,
    required String requestId,
  }) =>
      _channel.writeCharacteristic(
        sessionId: sessionId,
        serviceUuid: serviceUuid,
        characteristicUuid: characteristicUuid,
        payloadHex: payloadHex,
        requestId: requestId,
      );

  Future<bool> enableNotify({
    required String sessionId,
    required String serviceUuid,
    required String characteristicUuid,
  }) =>
      _channel.enableNotify(
        sessionId: sessionId,
        serviceUuid: serviceUuid,
        characteristicUuid: characteristicUuid,
      );

  Future<bool> readCharacteristic({
    required String sessionId,
    required String serviceUuid,
    required String characteristicUuid,
  }) =>
      _channel.readCharacteristic(
        sessionId: sessionId,
        serviceUuid: serviceUuid,
        characteristicUuid: characteristicUuid,
      );

  Future<void> waitUntilEventChannelReady() =>
      _channel.waitForEventChannelReady();
}

class BleSessionHandle {
  const BleSessionHandle({
    required this.sessionId,
    required this.deviceKind,
    required this.mac,
    required this.slot,
  });

  final String sessionId;
  final DeviceKind deviceKind;
  final String mac;
  final ConnectionSlot slot;
}
