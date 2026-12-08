import 'package:ecare_health_flutter/ble_platform/core/device_kind.dart';

enum ConnectionSlot {
  cgm,
  biochemical,
  insulinPump,
}

extension ConnectionSlotMapping on ConnectionSlot {
  DeviceKind? get activeKindHint => switch (this) {
        ConnectionSlot.cgm => null,
        ConnectionSlot.biochemical => DeviceKind.biochemicalAnalyzer,
        ConnectionSlot.insulinPump => DeviceKind.patchPump,
      };

  bool accepts(DeviceKind kind) => switch (this) {
        ConnectionSlot.cgm =>
          kind == DeviceKind.libre2Cgm ||
              kind == DeviceKind.eaglenosCgm ||
              kind == DeviceKind.libreHCgm,
        ConnectionSlot.biochemical => kind == DeviceKind.biochemicalAnalyzer,
        ConnectionSlot.insulinPump =>
          kind == DeviceKind.patchPump || kind == DeviceKind.utouchPump,
      };
}

DeviceKind deviceKindForSlot(DeviceKind kind) => kind;

ConnectionSlot slotForDeviceKind(DeviceKind kind) => switch (kind) {
      DeviceKind.libre2Cgm ||
      DeviceKind.eaglenosCgm ||
      DeviceKind.libreHCgm =>
        ConnectionSlot.cgm,
      DeviceKind.biochemicalAnalyzer => ConnectionSlot.biochemical,
      DeviceKind.patchPump || DeviceKind.utouchPump => ConnectionSlot.insulinPump,
    };
