import 'package:ecare_health_flutter/ble_platform/devices/biochemical/biochemical_protocol_constants.dart';

class BiochemicalScanFilter {
  const BiochemicalScanFilter();

  bool matches({String? name, String? mac}) {
    if (name == null || name.isEmpty) return false;
    if (!name.startsWith(BiochemicalProtocolConstants.nameFilter)) {
      return false;
    }
    if (RegExp(r'^HS26[0-9A-Z]{5,16}$').hasMatch(name.trim().toUpperCase())) {
      return false;
    }
    return mac != null && mac.isNotEmpty;
  }
}
