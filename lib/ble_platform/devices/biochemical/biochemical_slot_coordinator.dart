import 'package:ecare_health_flutter/ble_platform/core/ble_orchestrator.dart';
import 'package:ecare_health_flutter/ble_platform/core/connection_slot.dart';

/// Tracks biochemical analyzer on [ConnectionSlot.biochemical].
/// Real GATT sessions are registered by [BleOrchestrator.connect].
class BiochemicalSlotCoordinator {
  BiochemicalSlotCoordinator._();

  static final BiochemicalSlotCoordinator instance =
      BiochemicalSlotCoordinator._();

  void onSessionReady({required String mac}) {
    // Real session already registered by BleOrchestrator.connect.
  }

  void onDisconnected() {
    final handle = BleOrchestrator.shared
        .sessionForSlot(ConnectionSlot.biochemical);
    if (handle != null && handle.sessionId.startsWith('external_')) {
      BleOrchestrator.shared.unregisterExternalSession(
        ConnectionSlot.biochemical,
      );
    }
  }
}
