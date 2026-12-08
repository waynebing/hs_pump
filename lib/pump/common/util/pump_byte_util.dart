import 'dart:typed_data';

/// 泵协议字节/十六进制工具。
abstract final class PumpByteUtil {
  static String bytesToHexString(List<int>? bytes) {
    if (bytes == null || bytes.isEmpty) {
      return '';
    }
    final buffer = StringBuffer();
    for (final b in bytes) {
      final hex = (b & 0xff).toRadixString(16);
      if (hex.length < 2) {
        buffer.write('0');
      }
      buffer.write(hex.toUpperCase());
    }
    return buffer.toString();
  }

  /// 解析连续十六进制字符串（忽略空白）；非法字符抛出 [FormatException]。
  static List<int> hexToBytes(String hex) {
    final normalized = hex.replaceAll(RegExp(r'\s+'), '');
    if (normalized.isEmpty) {
      return const [];
    }
    if (normalized.length.isOdd) {
      throw FormatException('hex string length must be even', hex);
    }
    final out = List<int>.filled(normalized.length ~/ 2, 0);
    for (var i = 0; i < out.length; i++) {
      final hi = normalized.substring(i * 2, i * 2 + 2);
      out[i] = int.parse(hi, radix: 16);
    }
    return out;
  }

  static int readUint16Le(List<int> buf, int offset) {
    if (buf.length < offset + 2) {
      return 0;
    }
    return (buf[offset] & 0xff) | ((buf[offset + 1] & 0xff) << 8);
  }

  static void writeUint16Le(Uint8List buf, int offset, int value) {
    buf[offset] = value & 0xff;
    buf[offset + 1] = (value >>> 8) & 0xff;
  }

  static int readUint16Be(List<int> buf, int offset) {
    if (buf.length < offset + 2) {
      return 0;
    }
    return ((buf[offset] & 0xff) << 8) | (buf[offset + 1] & 0xff);
  }

  static void writeUint16Be(Uint8List buf, int offset, int value) {
    buf[offset] = (value >>> 8) & 0xff;
    buf[offset + 1] = value & 0xff;
  }

  static int readUint32Le(List<int> buf, int offset) {
    if (buf.length < offset + 4) {
      return 0;
    }
    return (buf[offset] & 0xff) |
        ((buf[offset + 1] & 0xff) << 8) |
        ((buf[offset + 2] & 0xff) << 16) |
        ((buf[offset + 3] & 0xff) << 24);
  }

  static void writeUint32Le(Uint8List buf, int offset, int value) {
    buf[offset] = value & 0xff;
    buf[offset + 1] = (value >>> 8) & 0xff;
    buf[offset + 2] = (value >>> 16) & 0xff;
    buf[offset + 3] = (value >>> 24) & 0xff;
  }

  /// 3 字节小端无符号，高位在 offset+2。
  static int readUint24Le(List<int> buf, int offset) {
    if (buf.length < offset + 3) {
      return 0;
    }
    return (buf[offset] & 0xff) |
        ((buf[offset + 1] & 0xff) << 8) |
        ((buf[offset + 2] & 0xff) << 16);
  }

  static double readFloatLe(List<int> buf, int offset) {
    if (buf.length < offset + 4) {
      return 0;
    }
    final bytes = buf is Uint8List ? buf : Uint8List.fromList(buf);
    return ByteData.sublistView(bytes).getFloat32(offset, Endian.little);
  }
}
