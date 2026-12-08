import 'package:ecare_health_flutter/ble_platform/core/ble_orchestrator.dart';
import 'package:ecare_health_flutter/ble_platform/core/ble_scan_lease.dart';

/// Patch pump scan lease helper (GATT session owned by orchestrator.connect).
class PatchPumpSlotCoordinator {
  PatchPumpSlotCoordinator._();

  static final PatchPumpSlotCoordinator instance = PatchPumpSlotCoordinator._();

  Future<void> onScanStarted() async {
    await BleOrchestrator.shared.acquireScanLease(
      BleScanLease.patchPumpDiscovery,
    );
  }

  Future<void> onScanStopped() async {
    await BleOrchestrator.shared.releaseScanLease(
      BleScanLease.patchPumpDiscovery,
    );
  }
}
