import 'package:ecare_health_flutter/ble_platform/core/ble_orchestrator.dart';
import 'package:ecare_health_flutter/ble_platform/core/connection_slot.dart';
import 'package:ecare_health_flutter/ble_platform/core/device_kind.dart';

/// Tracks CGM devices on [ConnectionSlot.cgm].
/// Real GATT sessions are registered by [BleOrchestrator.connect] (Libre2/Eaglenos bridges).
class CgmSlotCoordinator {
  CgmSlotCoordinator._();

  static final CgmSlotCoordinator instance = CgmSlotCoordinator._();

  /// [legacySession] true for legacy BLEManager paths without BlePlatform GATT session.
  void onSessionReady({
    required DeviceKind deviceKind,
    required String mac,
    bool legacySession = false,
  }) {
    if (!legacySession) return;
    BleOrchestrator.shared.registerExternalSession(
      slot: ConnectionSlot.cgm,
      deviceKind: deviceKind,
      mac: mac,
    );
  }

  void onDisconnected() {
    final handle =
        BleOrchestrator.shared.sessionForSlot(ConnectionSlot.cgm);
    if (handle != null && handle.sessionId.startsWith('external_')) {
      BleOrchestrator.shared.unregisterExternalSession(ConnectionSlot.cgm);
    }
  }
}
