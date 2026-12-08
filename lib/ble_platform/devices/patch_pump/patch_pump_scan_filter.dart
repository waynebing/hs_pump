import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_frame_codec.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_sn.dart';

class PatchPumpScanFilter {
  const PatchPumpScanFilter();

  bool isValidSn(String? sn) => PatchPumpSn.isValid(sn);

  /// 绑定设备必须具有 HS 前缀名称，服务 UUID 或服务数据不能绕过名称校验。
  bool matchesScanResult({
    required String mac,
    String? name,
    Map<String, String>? serviceData,
    Iterable<String> serviceUuids = const [],
  }) {
    if (mac.trim().isEmpty) return false;
    return (name ?? '').trim().toUpperCase().startsWith('HS');
  }

  String parseDisplaySn({
    String? name,
    Map<String, String>? serviceData,
  }) {
    final fromName = _parseSnFromBroadcastName(name);
    if (fromName != null) return fromName;
    if (serviceData != null) {
      for (final value in serviceData.values) {
        final sn = PatchPumpSn.normalize(_parseAsciiSn(value));
        if (sn != null) return sn;
      }
    }
    final rawName = (name ?? '').trim();
    return rawName.isEmpty ? '' : rawName.toUpperCase();
  }

  String? _parseSnFromBroadcastName(String? name) =>
      PatchPumpSn.fromBroadcastName(name);

  String _parseAsciiSn(String hexOrAscii) {
    if (hexOrAscii.isEmpty) return '';
    try {
      if (RegExp(r'^[0-9A-Fa-f]+$').hasMatch(hexOrAscii) &&
          hexOrAscii.length.isEven) {
        final bytes = PatchPumpFrameCodec.hexToBytes(hexOrAscii);
        var ascii = String.fromCharCodes(bytes).trim();
        final zero = ascii.indexOf('\x00');
        if (zero >= 0) ascii = ascii.substring(0, zero).trim();
        return ascii;
      }
    } catch (_) {}
    return hexOrAscii.trim();
  }
}
