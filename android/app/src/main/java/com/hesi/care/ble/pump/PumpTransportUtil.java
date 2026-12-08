package com.hesi.care.ble.pump;

import java.util.Locale;

/**
 * BLE 传输层帧工具（业务解析已迁至 Flutter）。
 */
public final class PumpTransportUtil {

    private PumpTransportUtil() {
    }

    public static String formatCmdHex(int cmd16) {
        return String.format(Locale.CHINA, "%04X", cmd16 & 0xffff);
    }

    /** 泵侧应答帧：res 为 0xF2 或 0xF3。 */
    public static boolean isPumpResponseFrame(byte[] frame) {
        if (frame == null || frame.length < 4) {
            return false;
        }
        int res = UTouchPumpFrame.readResByte(frame);
        return res == (UTouchPumpConstants.RES_PUMP & 0xff) || res == 0xf3;
    }

    /**
     * 0x0293 索引历史上传结束：payload 首字节 flag=0（§4.4.4）。
     */
    public static boolean isIndexedHistoryStreamBatchEnd(byte[] frame) {
        if (frame == null) {
            return false;
        }
        if (UTouchPumpFrame.readCommand(frame) != UTouchPumpConstants.CMD_QUERY_HISTORY_FROM_INDEX) {
            return false;
        }
        byte[] payload = UTouchPumpFrame.readPayload(frame);
        return payload != null && payload.length >= 1 && (payload[0] & 0xff) == 0;
    }
}
