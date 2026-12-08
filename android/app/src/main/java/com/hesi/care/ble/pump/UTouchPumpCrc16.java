package com.hesi.care.ble.pump;

/**
 * 协议规定 CRC 为 uint16，计算范围为「预留 res」到「校验码之前」的所有字节。
 * 文档示例中多处 CRC 为 0x0000，与常见 Modbus CRC16 计算结果不一致，实机对接时若校验失败可在此类中调整算法。
 */
public final class UTouchPumpCrc16 {

    private UTouchPumpCrc16() {
    }

    /**
     * Modbus CRC16：初值 0xFFFF，多项式 0xA001（反射 0x8005），小端写入报文。
     */
    public static int modbus(byte[] data, int offset, int length) {
        int crc = 0xffff;
        for (int i = 0; i < length; i++) {
            crc ^= (data[offset + i] & 0xff);
            for (int b = 0; b < 8; b++) {
                if ((crc & 1) != 0) {
                    crc = (crc >>> 1) ^ 0xa001;
                } else {
                    crc >>>= 1;
                }
            }
        }
        return crc & 0xffff;
    }

    public static void writeLe(byte[] packet, int crcOffset, int crc) {
        packet[crcOffset] = (byte) (crc & 0xff);
        packet[crcOffset + 1] = (byte) ((crc >>> 8) & 0xff);
    }
}
