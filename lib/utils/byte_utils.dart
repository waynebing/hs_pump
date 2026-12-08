class ByteUtil {
  //将字符串转换成16进制
  static List<int> hexStringToBytes(String hexString) {
    if (hexString.isEmpty) {
      return [];
    }
    hexString = hexString.toUpperCase();
    int length = hexString.length ~/ 2;
    List<String> hexChars = hexString.split('');
    List<int> d = List<int>.filled(length, 0);
    for (int i = 0; i < length; i++) {
      int pos = i * 2;
      d[i] = (charToByte(hexChars[pos]) << 4 | charToByte(hexChars[pos + 1]));
    }
    return d;
  }

  /// 将字节数组转换为十六进制字符串
  static String bytesToHexString(List<int> bArray) {
    StringBuffer sb = StringBuffer();
    String sTemp;
    for (int i = 0; i < bArray.length; i++) {
      sTemp = (bArray[i] & 0xFF).toRadixString(16);
      if (sTemp.length < 2) {
        sb.write('0');
      }
      sb.write(sTemp.toUpperCase());
    }
    return sb.toString();
  }

  /// 将字符转换为对应的字节值
  static int charToByte(String c) {
    return "0123456789ABCDEF".indexOf(c);
  }

  /**
   * Convert signed bytes to a 16-bit unsigned int.
   */
  static int unsignedBytesToInt(int b0, int b1) {
    return (unsignedByteToInt(b0) + (unsignedByteToInt(b1) << 8));
  }

  /**
   * Convert a signed byte to an unsigned int.
   */
  static int unsignedByteToInt(int b) {
    return b & 0xFF;
  }
}
