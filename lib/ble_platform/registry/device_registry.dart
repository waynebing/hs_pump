import 'package:ecare_health_flutter/ble_platform/core/device_kind.dart';

/// Registry of supported device kinds (extensible without native changes for rawGatt).
class DeviceRegistry {
  DeviceRegistry._();

  static final DeviceRegistry instance = DeviceRegistry._();

  final Set<DeviceKind> _registered = {
    DeviceKind.patchPump,
    DeviceKind.biochemicalAnalyzer,
    DeviceKind.utouchPump,
    DeviceKind.libre2Cgm,
    DeviceKind.eaglenosCgm,
    DeviceKind.libreHCgm,
  };

  bool supports(DeviceKind kind) => _registered.contains(kind);

  Iterable<DeviceKind> get kinds => _registered;
}
