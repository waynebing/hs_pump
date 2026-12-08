import 'package:ecare_health_flutter/ble_platform/core/ble_orchestrator.dart';

/// Routes native BLE events to the session that owns them (by sessionId).
class BleDataRouter {
  BleDataRouter(this._orchestrator);

  final BleOrchestrator _orchestrator;

  void route(Map<String, dynamic> event, void Function(Map<String, dynamic>) onEvent) {
    final sessionId = event['sessionId'] as String?;
    if (sessionId == null || sessionId.isEmpty) {
      onEvent(event);
      return;
    }
    final handle = _orchestrator.sessionById(sessionId);
    if (handle == null) return;
    onEvent(event);
  }
}
