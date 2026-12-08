package com.hesi.care.ble.pump;

import java.util.UUID;

/**
 * uAP_550S 胰岛素泵 BLE 常量（见《uTouchpump_550S_SE通信协议》）。
 */
public final class UTouchPumpConstants {

    private UTouchPumpConstants() {
    }

    /**
     * 通信服务短 UUID 0x4D35
     */
    public static final UUID SERVICE_UUID = UUID.fromString("00004d35-0000-1000-8000-00805f9b34fb");
    /**
     * 通信特征短 UUID 0xFFE8（Read & Write & Notify）
     */
    public static final UUID CHARACTERISTIC_UUID = UUID.fromString("0000ffe8-0000-1000-8000-00805f9b34fb");
    public static final UUID DESCRIPTOR_UUID = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb");

    public static final int HEADER = 0x7e7e;
    public static final int TAIL = 0x2e2e;
    public static final byte RES_HOST = (byte) 0xf1;
    /**
     * 泵侧应答预留字节（与主机 0xf1 区分）
     */
    public static final byte RES_PUMP = (byte) 0xf2;

    public static final int CMD_PAIR_REQUEST = 0x1010;
    public static final int CMD_PAIR_CODE = 0x1030;
    public static final int CMD_HOST_DISCONNECT = 0x0105;

    public static final int CMD_HISTORY_LARGE_BOLUS = 0x0131;
    public static final int CMD_HISTORY_TEMP_BASAL = 0x0a31;
    public static final int CMD_HISTORY_CHANGE_MED = 0x0831;
    public static final int CMD_HISTORY_DAILY_TOTAL = 0x0231;
    public static final int CMD_HISTORY_ALARM = 0x0531;
    public static final int CMD_HISTORY_DONE = 0xf131;
    public static final int CMD_HISTORY_RECENT_BOLUS_2H = 0x0631;
    public static final int CMD_HISTORY_RECENT_TEMP_5H = 0x0133;

    /** §4.4.1 历史条数索引（含基础率&amp;临时基础率条数） */
    public static final int CMD_QUERY_HISTORY_INDEX = 0x0283;
    /** §4.4.2 按索引导出；type=1 为 §4.4.3.2 标准/临时基础率历史（36 字节/条） */
    public static final int CMD_QUERY_HISTORY_FROM_INDEX = 0x0293;

    public static final int CMD_QUERY_DELIVERY_STATUS = 0x0303;
    public static final int CMD_QUERY_BASIC_STATUS = 0x0a02;
    /** 查询当前基础率（千分位 U/h×1000） */
    public static final int CMD_QUERY_CURRENT_BASAL_RATE = 0x0264;
    public static final int CMD_QUERY_ALARM_STATUS = 0x0206;
    /** 5.5 当前方波大剂量状态 */
    public static final int CMD_QUERY_SQUARE_WAVE_BOLUS_STATUS = 0x0702;
    /** 5.6 当前百分比临时基础率状态 */
    public static final int CMD_QUERY_PERCENT_TEMP_BASAL_STATUS = 0x0502;
    /** 5.7 当前绝对值临时基础率状态 */
    public static final int CMD_QUERY_ABSOLUTE_TEMP_BASAL_STATUS = 0x0d02;

    public static final int CMD_QUERY_MAX_LIMITS = 0x0532;
    public static final int CMD_QUERY_BASAL_PROFILE = 0x0273;
    public static final int CMD_QUERY_BASAL_MODE = 0x0c32;
    public static final int CMD_SET_BASAL_PROFILE_48 = 0x0243;
    public static final int CMD_SET_PRESET_BOLUS = 0x0253;
    public static final int CMD_GET_PRESET_BOLUS = 0x0263;
    /** 7.6 暂停/恢复输注 */
    public static final int CMD_CONTROL_INFUSION_PAUSE = 0x02E3;

    public static final int CMD_GET_PUMP_TIME = 0x0a32;
    public static final int CMD_SET_PUMP_TIME = 0x0a33;

    /**
     * 混淆密钥长度（读特征）
     */
    public static final int OBFUSCATED_KEY_LEN = 64;
    /**
     * AES-128 密钥长度
     */
    public static final int AES_KEY_LEN = 16;
}
