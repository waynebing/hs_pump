import 'dart:typed_data';

/// Modbus CRC16 for uTouch pump frames.
abstract final class UtouchPumpCrc16 {
  /// Modbus CRC16：初值 0xFFFF，多项式 0xA001（反射 0x8005），小端写入报文。
  static int modbus(List<int> data, int offset, int length) {
    var crc = 0xffff;
    for (var i = 0; i < length; i++) {
      crc ^= data[offset + i] & 0xff;
      for (var b = 0; b < 8; b++) {
        if ((crc & 1) != 0) {
          crc = (crc >>> 1) ^ 0xa001;
        } else {
          crc >>>= 1;
        }
      }
    }
    return crc & 0xffff;
  }

  static void writeLe(Uint8List packet, int crcOffset, int crc) {
    packet[crcOffset] = crc & 0xff;
    packet[crcOffset + 1] = (crc >>> 8) & 0xff;
  }
}
