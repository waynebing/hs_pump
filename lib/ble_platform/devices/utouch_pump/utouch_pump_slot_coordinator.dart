import 'package:ecare_health_flutter/ble_platform/core/ble_orchestrator.dart';
import 'package:ecare_health_flutter/ble_platform/core/connection_slot.dart';

/// Tracks uTouch pump on [ConnectionSlot.insulinPump].
/// Real GATT sessions are registered by [BleOrchestrator.connect].
class UtouchPumpSlotCoordinator {
  UtouchPumpSlotCoordinator._();

  static final UtouchPumpSlotCoordinator instance = UtouchPumpSlotCoordinator._();

  void onSessionReady({required String mac}) {
    // Real session already registered by BleOrchestrator.connect.
  }

  void onDisconnected() {
    final handle =
        BleOrchestrator.shared.sessionForSlot(ConnectionSlot.insulinPump);
    if (handle != null && handle.sessionId.startsWith('external_')) {
      BleOrchestrator.shared.unregisterExternalSession(ConnectionSlot.insulinPump);
    }
  }
}
