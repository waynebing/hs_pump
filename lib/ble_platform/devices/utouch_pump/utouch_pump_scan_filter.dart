import 'package:ecare_health_flutter/pump/utouch/protocol/pump_constants.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_byte_util.dart';

/// 从广播字节中解析 uTouch 泵 SN 与设备识别。
class UtouchPumpScanFilter {
  const UtouchPumpScanFilter();

  /// 广播数据中 SN 所在 AD type（与 uAP_550S 泵协议一致）。
  static const int adTypeDeviceSn = 0x24;

  /// 泵 BLE 服务短 UUID（小端在 AD 中为 0x35 0x4D）。
  static const int pumpServiceUuid16 = 0x4d35;

  /// 从原始广播 hex 解析 AD type 0x24 的 SN。
  String? parseSnFromAdType24Hex(String? advertisementHex) {
    final raw = _hexToBytesOrNull(advertisementHex);
    if (raw == null || raw.length < 3) {
      return null;
    }
    return _parseSnFromAdType24(raw);
  }

  /// 从原始广播字节解析 AD type 0x24 的 SN。
  String? parseSnFromAdType24(List<int>? raw) {
    if (raw == null || raw.length < 3) {
      return null;
    }
    return _parseSnFromAdType24(raw);
  }

  /// 判断是否可能是 uAP_550S 泵。
  bool isLikelyUtouchPump({
    String? advertisementHex,
    Map<String, String>? serviceData,
    List<String>? serviceUuids,
  }) {
    if (parseSnFromAdType24Hex(advertisementHex)?.isNotEmpty == true) {
      return true;
    }
    if (serviceData != null) {
      for (final entry in serviceData.entries) {
        if (entry.key.toLowerCase() == PumpConstants.serviceUuid.toLowerCase() &&
            entry.value.isNotEmpty) {
          return true;
        }
      }
    }
    if (serviceUuids != null) {
      for (final uuid in serviceUuids) {
        if (uuid.toLowerCase() == PumpConstants.serviceUuid.toLowerCase()) {
          return true;
        }
      }
    }
    final raw = _hexToBytesOrNull(advertisementHex);
    if (raw != null && _rawAdContainsPumpService(raw)) {
      return true;
    }
    return false;
  }

  /// 与 iOS isValidPumpDisplaySn 一致：8~20 位字母数字，排除广播名。
  bool isValidDisplaySn(String? sn) {
    if (sn == null || sn.trim().isEmpty) {
      return false;
    }
    final trimmed = sn.trim();
    if (trimmed.length < 8 || trimmed.length > 20) {
      return false;
    }
    final upper = trimmed.toUpperCase();
    if (upper.contains('UAP')) {
      return false;
    }
    for (var i = 0; i < trimmed.length; i++) {
      final c = trimmed.codeUnitAt(i);
      final isDigit = c >= 0x30 && c <= 0x39;
      final isUpper = c >= 0x41 && c <= 0x5a;
      final isLower = c >= 0x61 && c <= 0x7a;
      if (!isDigit && !isUpper && !isLower) {
        return false;
      }
    }
    return true;
  }

  String parseDisplaySn({
    String? advertisementHex,
    Map<String, String>? serviceData,
  }) {
    final fromAd = parseSnFromAdType24Hex(advertisementHex);
    if (isValidDisplaySn(fromAd)) {
      return fromAd!.trim();
    }
    if (serviceData != null) {
      final sd = serviceData[PumpConstants.serviceUuid] ??
          serviceData[PumpConstants.serviceUuid.toUpperCase()];
      if (sd != null && sd.isNotEmpty) {
        final fromSd = _parseSnFromServiceDataHex(sd);
        if (isValidDisplaySn(fromSd)) {
          return fromSd.trim();
        }
      }
    }
    return '';
  }

  String? _parseSnFromAdType24(List<int> raw) {
    var i = 0;
    while (i < raw.length - 2) {
      final len = raw[i] & 0xff;
      if (len == 0) {
        i++;
        continue;
      }
      if (i + 1 + len > raw.length) {
        break;
      }
      final type = raw[i + 1] & 0xff;
      if (type == adTypeDeviceSn && len >= 1) {
        final dataLen = len - 1;
        if (dataLen > 0) {
          final payload = raw.sublist(i + 2, i + 2 + dataLen);
          final sn = _formatSnPayload(payload);
          if (sn.isNotEmpty) {
            return sn;
          }
        }
      }
      i += 1 + len;
    }
    return null;
  }

  bool _rawAdContainsPumpService(List<int> raw) {
    if (raw.length < 4) {
      return false;
    }
    var i = 0;
    while (i < raw.length - 2) {
      final len = raw[i] & 0xff;
      if (len == 0) {
        i++;
        continue;
      }
      if (i + 1 + len > raw.length) {
        break;
      }
      final type = raw[i + 1] & 0xff;
      if (type == 0x02 || type == 0x03) {
        for (var j = i + 2; j + 1 < i + 1 + len; j += 2) {
          final u16 = (raw[j] & 0xff) | ((raw[j + 1] & 0xff) << 8);
          if (u16 == pumpServiceUuid16) {
            return true;
          }
        }
      } else if (type == 0x16 && len >= 2) {
        final u16 = (raw[i + 2] & 0xff) | ((raw[i + 3] & 0xff) << 8);
        if (u16 == pumpServiceUuid16) {
          return true;
        }
      }
      i += 1 + len;
    }
    return false;
  }

  String _formatSnPayload(List<int> payload) {
    if (payload.length < 2) {
      return '';
    }
    var rest = payload.sublist(1);
    var end = rest.length;
    while (end > 0 && rest[end - 1] == 0) {
      end--;
    }
    if (end == 0) {
      return '';
    }
    if (end != rest.length) {
      rest = rest.sublist(0, end);
    }
    var s = String.fromCharCodes(rest).trim();
    final zero = s.indexOf('\x00');
    if (zero >= 0) {
      s = s.substring(0, zero).trim();
    }
    return s;
  }

  String _parseSnFromServiceDataHex(String serviceDataHex) {
    try {
      final bytes = PumpByteUtil.hexToBytes(serviceDataHex);
      final ascii = _tryAsciiPrintable(bytes);
      if (ascii.isNotEmpty && ascii.length >= 4) {
        return ascii;
      }
    } catch (_) {}
    return serviceDataHex.trim();
  }

  String _tryAsciiPrintable(List<int> data) {
    final buffer = StringBuffer();
    for (final b in data) {
      final v = b & 0xff;
      if (v >= 0x20 && v < 0x7f) {
        buffer.writeCharCode(v);
      } else if (v == 0) {
        break;
      } else {
        return '';
      }
    }
    return buffer.toString();
  }

  List<int>? _hexToBytesOrNull(String? hex) {
    if (hex == null || hex.isEmpty) {
      return null;
    }
    try {
      return PumpByteUtil.hexToBytes(hex);
    } catch (_) {
      return null;
    }
  }
}
