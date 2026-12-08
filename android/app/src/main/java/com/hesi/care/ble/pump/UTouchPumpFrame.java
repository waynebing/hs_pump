package com.hesi.care.ble.pump;

import java.util.Arrays;

/**
 * 组包 / 解包 7e7e … 2e2e 明文帧（加解密由 {@link UTouchPumpCrypto} 完成）。
 */
public final class UTouchPumpFrame {

    private UTouchPumpFrame() {
    }

    /**
     * 组装主机发送的明文一帧（未 AES）。
     *
     * @param cmd16    指令类别（小端写入，与实机泵一致）
     * @param afterCmd 指令后的负载（如配对码 4 字节、历史查询附加字段等），可为 null
     */
    public static byte[] buildHostPlainFrame(int cmd16, byte[] afterCmd) {
        byte[] rest = afterCmd == null ? new byte[0] : afterCmd;
        int innerLen = 1 + 2 + rest.length;
        int total = 2 + 1 + innerLen + 2 + 2;
        byte[] p = new byte[total];
        int i = 0;
        p[i++] = 0x7e;
        p[i++] = 0x7e;
        p[i++] = (byte) innerLen;
        p[i++] = UTouchPumpConstants.RES_HOST;
        UTouchPumpCrypto.writeUint16Le(p, i, cmd16);
        i += 2;
        System.arraycopy(rest, 0, p, i, rest.length);
        i += rest.length;
        int crc = UTouchPumpCrc16.modbus(p, 3, innerLen);
        UTouchPumpCrc16.writeLe(p, i, crc);
        i += 2;
        p[i++] = 0x2e;
        p[i++] = 0x2e;
        return p;
    }

    /**
     * 首次配对请求：指令 0x1010，后随 4 字节保留（文档为 4 字节 res，示例长度以 1+2+4 为准）。
     */
    public static byte[] buildPairingRequest() {
        return buildHostPlainFrame(UTouchPumpConstants.CMD_PAIR_REQUEST, new byte[]{0, 0, 0, 0});
    }

    /**
     * 发送 / 重连配对码：6 位十进制 -> 4 字节大端数值（协议说明）。
     */
    public static byte[] buildPairingCodeFrame(int sixDigitDecimalCode) {
        if (sixDigitDecimalCode < 0 || sixDigitDecimalCode > 999_999) {
            throw new IllegalArgumentException("pairing code must be 0..999999");
        }
        byte[] code = new byte[]{(byte) ((sixDigitDecimalCode >>> 24) & 0xff), (byte) ((sixDigitDecimalCode >>> 16) & 0xff),
                (byte) ((sixDigitDecimalCode >>> 8) & 0xff), (byte) (sixDigitDecimalCode & 0xff)};
        return buildHostPlainFrame(UTouchPumpConstants.CMD_PAIR_CODE, code);
    }

    /**
     * 主机主动断开蓝牙（泵不回复）。
     */
    public static byte[] buildHostDisconnect() {
        return buildHostPlainFrame(UTouchPumpConstants.CMD_HOST_DISCONNECT, null);
    }

    /**
     * 在缓冲任意位置查找第一帧完整 7e7e…2e2e（应对 AES 块解密产生的前导填充字节）。
     *
     * @return new int[]{startOffsetInclusive, frameLength}，未凑齐返回 null
     */
    public static int[] findFirstCompleteFrameSpan(byte[] buf, int len) {
        if (buf == null || len < 6) {
            return null;
        }
        for (int s = 0; s + 4 <= len; s++) {
            if (buf[s] != 0x7e || buf[s + 1] != 0x7e) {
                continue;
            }
            int innerLen = buf[s + 2] & 0xff;
            int frameEnd = s + 3 + innerLen + 2 + 2;
            if (frameEnd > len) {
                return null;
            }
            if (buf[frameEnd - 2] == 0x2e && buf[frameEnd - 1] == 0x2e) {
                return new int[]{s, frameEnd - s};
            }
        }
        return null;
    }

    /**
     * 从解密后的缓冲中提取「从 offset 0 起」的第一帧完整明文长度；帧前有杂字节时返回 -1。
     *
     * @deprecated 解密缓冲可能含 AES 对齐前导字节，请用 {@link #findFirstCompleteFrameSpan} 并在切片时带上偏移。
     */
    public static int indexOfCompleteFrame(byte[] buf, int len) {
        int[] span = findFirstCompleteFrameSpan(buf, len);
        if (span == null) {
            return -1;
        }
        return span[0] == 0 ? span[1] : -1;
    }

    public static byte[] sliceFrame(byte[] buf, int offset, int frameLen) {
        return Arrays.copyOfRange(buf, offset, offset + frameLen);
    }

    public static int readCommandLe(byte[] frame) {
        if (frame.length < 6) {
            return -1;
        }
        return UTouchPumpCrypto.readUint16Le(frame, 4);
    }

    public static int readCommandBe(byte[] frame) {
        if (frame.length < 6) {
            return -1;
        }
        return UTouchPumpCrypto.readUint16Be(frame, 4);
    }

    /**
     * 解析指令字：协议为大端；兼容少数固件以小端回传。
     */
    public static int readCommand(byte[] frame) {
        int le = readCommandLe(frame);
        if (isKnownCommand(le)) {
            return le;
        }
        int be = readCommandBe(frame);
        if (isKnownCommand(be)) {
            return be;
        }
        return le;
    }

    private static boolean isKnownCommand(int cmd) {
        switch (cmd) {
            case UTouchPumpConstants.CMD_PAIR_REQUEST:
            case UTouchPumpConstants.CMD_PAIR_CODE:
            case UTouchPumpConstants.CMD_HOST_DISCONNECT:
            case UTouchPumpConstants.CMD_HISTORY_LARGE_BOLUS:
            case UTouchPumpConstants.CMD_HISTORY_TEMP_BASAL:
            case UTouchPumpConstants.CMD_HISTORY_CHANGE_MED:
            case UTouchPumpConstants.CMD_HISTORY_DAILY_TOTAL:
            case UTouchPumpConstants.CMD_HISTORY_ALARM:
            case UTouchPumpConstants.CMD_HISTORY_DONE:
            case UTouchPumpConstants.CMD_HISTORY_RECENT_BOLUS_2H:
            case UTouchPumpConstants.CMD_HISTORY_RECENT_TEMP_5H:
            case UTouchPumpConstants.CMD_QUERY_HISTORY_INDEX:
            case UTouchPumpConstants.CMD_QUERY_HISTORY_FROM_INDEX:
            case UTouchPumpConstants.CMD_QUERY_DELIVERY_STATUS:
            case UTouchPumpConstants.CMD_QUERY_BASIC_STATUS:
            case UTouchPumpConstants.CMD_QUERY_CURRENT_BASAL_RATE:
            case UTouchPumpConstants.CMD_QUERY_ALARM_STATUS:
            case UTouchPumpConstants.CMD_QUERY_SQUARE_WAVE_BOLUS_STATUS:
            case UTouchPumpConstants.CMD_QUERY_PERCENT_TEMP_BASAL_STATUS:
            case UTouchPumpConstants.CMD_QUERY_ABSOLUTE_TEMP_BASAL_STATUS:
            case UTouchPumpConstants.CMD_QUERY_MAX_LIMITS:
            case UTouchPumpConstants.CMD_QUERY_BASAL_PROFILE:
            case UTouchPumpConstants.CMD_QUERY_BASAL_MODE:
            case UTouchPumpConstants.CMD_SET_BASAL_PROFILE_48:
            case UTouchPumpConstants.CMD_SET_PRESET_BOLUS:
            case UTouchPumpConstants.CMD_GET_PRESET_BOLUS:
            case UTouchPumpConstants.CMD_CONTROL_INFUSION_PAUSE:
            case UTouchPumpConstants.CMD_GET_PUMP_TIME:
            case UTouchPumpConstants.CMD_SET_PUMP_TIME:
                return true;
            default:
                return false;
        }
    }

    public static boolean isPumpOrigin(byte[] frame) {
        int res = readResByte(frame);
        return res == (UTouchPumpConstants.RES_PUMP & 0xff);
    }

    public static int readResByte(byte[] frame) {
        if (frame == null || frame.length < 4) {
            return -1;
        }
        return frame[3] & 0xff;
    }

    /**
     * 指令后负载（不含 res、cmd、CRC、帧尾）
     */
    public static byte[] readPayload(byte[] frame) {
        if (frame == null || frame.length < 7) {
            return new byte[0];
        }
        int innerLen = frame[2] & 0xff;
        int dataLen = innerLen - 3;
        if (dataLen <= 0) {
            return new byte[0];
        }
        int end = 6 + dataLen;
        if (end > frame.length - 4) {
            end = frame.length - 4;
        }
        if (end <= 6) {
            return new byte[0];
        }
        return Arrays.copyOfRange(frame, 6, end);
    }
}
