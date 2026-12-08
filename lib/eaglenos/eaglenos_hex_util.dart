import 'dart:typed_data';

class HexUtil {
  /// 将字节数组转换为十六进制字符串
  static String bytesToHexString(Uint8List bytes) {
    if (bytes.isNotEmpty) {
      StringBuffer hexString = StringBuffer();

      for (int i = 0; i < bytes.length; i++) {
        int byteValue = bytes[i] & 0xFF;
        hexString.write(byteValue.toRadixString(16).padLeft(2, '0').toUpperCase());
      }

      return hexString.toString();
    } else {
      return "";
    }
  }

  /// 将单个字节转换为十六进制字符串
  static String byteToHexString(int? b) {
    // 确保值在 0-255 范围内
    int unsignedByte = (b??0) & 0xFF;
    return unsignedByte.toRadixString(16).padLeft(2, '0').toUpperCase();
  }
}
