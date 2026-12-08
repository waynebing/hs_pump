package com.hesi.care.ble.pump;

import android.bluetooth.le.ScanRecord;
import android.bluetooth.le.ScanResult;
import android.os.ParcelUuid;
import android.text.TextUtils;

import com.hesi.care.ble.pump.util.PumpByteUtil;

import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.UUID;

/**
 * 从广播 / 扫描响应中解析泵 SN。
 * <p>
 * 优先解析蓝牙广播 AD 结构中 {@link #AD_TYPE_DEVICE_SN type = 0x24} 的数据段为 SN：
 * 去掉 Data 第 1 个字节，余下字节按单字节字符解码为 {@link String}（ISO-8859-1，与常见 ASCII SN 一致）；
 * 若无则依次尝试服务数据、设备名、MAC。
 */
public final class UTouchPumpAdvertisementParser {

    /** 广播数据中 SN 所在 AD type（与 uAP_550S 泵协议一致） */
    public static final int AD_TYPE_DEVICE_SN = 0x24;
    /** 泵 BLE 服务短 UUID（小端在 AD 中为 0x35 0x4D） */
    public static final int PUMP_SERVICE_UUID_16 = 0x4D35;

    private UTouchPumpAdvertisementParser() {
    }

    /**
     * 判断是否可能是 uAP_550S 泵：AD 0x24 SN、0x4D35 服务相关字段、或系统解析出的服务 UUID。
     * 用于扫描阶段软件过滤（硬件层不使用 ServiceUuid 过滤，避免扫不到仅 Scan Response 广播服务的设备）。
     */
    public static boolean isLikelyUtouchPump(ScanResult result) {
        if (result == null || result.getScanRecord() == null) {
            return false;
        }
        ScanRecord sr = result.getScanRecord();
        if (!TextUtils.isEmpty(parseSnFromAdType24(sr))) {
            return true;
        }
        byte[] sd = sr.getServiceData(new ParcelUuid(UTouchPumpConstants.SERVICE_UUID));
        if (sd != null && sd.length > 0) {
            return true;
        }
        List<ParcelUuid> uuids = sr.getServiceUuids();
        if (uuids != null) {
            UUID target = UTouchPumpConstants.SERVICE_UUID;
            for (ParcelUuid pu : uuids) {
                if (pu != null && target.equals(pu.getUuid())) {
                    return true;
                }
            }
        }
        return rawAdContainsPumpService(sr.getBytes());
    }

    /**
     * 从原始广播字节中查找 16-bit 服务列表（0x02/0x03）或 16-bit Service Data（0x16）是否含 0x4D35。
     */
    private static boolean rawAdContainsPumpService(byte[] raw) {
        if (raw == null || raw.length < 4) {
            return false;
        }
        int i = 0;
        while (i < raw.length - 2) {
            int len = raw[i] & 0xff;
            if (len == 0) {
                i++;
                continue;
            }
            if (i + 1 + len > raw.length) {
                break;
            }
            int type = raw[i + 1] & 0xff;
            if (type == 0x02 || type == 0x03) {
                for (int j = i + 2; j + 1 < i + 1 + len; j += 2) {
                    int u16 = (raw[j] & 0xff) | ((raw[j + 1] & 0xff) << 8);
                    if (u16 == PUMP_SERVICE_UUID_16) {
                        return true;
                    }
                }
            } else if (type == 0x16 && len >= 2) {
                int u16 = (raw[i + 2] & 0xff) | ((raw[i + 3] & 0xff) << 8);
                if (u16 == PUMP_SERVICE_UUID_16) {
                    return true;
                }
            }
            i += 1 + len;
        }
        return false;
    }

    public static String parseDisplaySn(ScanResult result) {
        if (result == null) {
            return "";
        }
        ScanRecord record = result.getScanRecord();
        if (record != null) {
            String fromAd24 = parseSnFromAdType24(record);
            if (isValidDisplaySn(fromAd24)) {
                return fromAd24;
            }
            byte[] serviceData = record.getServiceData(new ParcelUuid(UTouchPumpConstants.SERVICE_UUID));
            if (serviceData != null && serviceData.length > 0) {
                String fromSd = parseSnFromServiceData(serviceData);
                if (isValidDisplaySn(fromSd)) {
                    return fromSd;
                }
            }
        }
        return "";
    }

    /** 与 iOS isValidPumpDisplaySn 一致：8~20 位字母数字，排除广播名。 */
    public static boolean isValidDisplaySn(String sn) {
        if (TextUtils.isEmpty(sn)) {
            return false;
        }
        String trimmed = sn.trim();
        if (trimmed.length() < 8 || trimmed.length() > 20) {
            return false;
        }
        String upper = trimmed.toUpperCase(Locale.US);
        if (upper.contains("UAP")) {
            return false;
        }
        for (int i = 0; i < trimmed.length(); i++) {
            char c = trimmed.charAt(i);
            if (!Character.isLetterOrDigit(c)) {
                return false;
            }
        }
        return true;
    }

    /**
     * 遍历 {@link ScanRecord#getBytes()} 中的 AD 结构，查找 type == 0x24，将其 Data 解析为展示用 SN。
     * <p>
     * AD 单元格式：Length(1) = Type(1) + Data 的字节数；其后为 Type、Data。
     * <p>
     * 0x24 段规则：Data 去掉第 1 个字节，剩余字节解码为字符串字符（{@link StandardCharsets#ISO_8859_1}）。
     */
    public static String parseSnFromAdType24(ScanRecord record) {
        if (record == null) {
            return null;
        }
        byte[] raw = record.getBytes();
        if (raw == null || raw.length < 3) {
            return null;
        }
        int i = 0;
        while (i < raw.length - 2) {
            int len = raw[i] & 0xff;
            if (len == 0) {
                i++;
                continue;
            }
            if (i + 1 + len > raw.length) {
                break;
            }
            int type = raw[i + 1] & 0xff;
            if (type == AD_TYPE_DEVICE_SN && len >= 1) {
                int dataLen = len - 1;
                if (dataLen > 0) {
                    byte[] payload = Arrays.copyOfRange(raw, i + 2, i + 2 + dataLen);
                    String sn = formatSnPayload(payload);
                    if (!TextUtils.isEmpty(sn)) {
                        return sn;
                    }
                }
            }
            i += 1 + len;
        }
        return null;
    }

    private static String parseSnFromServiceData(byte[] serviceData) {
        String ascii = tryAsciiPrintable(serviceData);
        if (!TextUtils.isEmpty(ascii) && ascii.length() >= 4) {
            return ascii;
        }
        return PumpByteUtil.bytesToHexString(serviceData);
    }

    /**
     * 0x24 Data：跳过第 1 字节；其余按字节解码为 {@link String}（ISO-8859-1），去掉尾部 0x00 与首尾空白。
     */
    private static String formatSnPayload(byte[] payload) {
        if (payload == null || payload.length < 2) {
            return "";
        }
        byte[] rest = Arrays.copyOfRange(payload, 1, payload.length);
        int end = rest.length;
        while (end > 0 && rest[end - 1] == 0) {
            end--;
        }
        if (end == 0) {
            return "";
        }
        byte[] trimmed = end == rest.length ? rest : Arrays.copyOfRange(rest, 0, end);
        String s = new String(trimmed, StandardCharsets.ISO_8859_1).trim();
        int zero = s.indexOf('\0');
        if (zero >= 0) {
            s = s.substring(0, zero).trim();
        }
        return s;
    }

    private static String tryAsciiPrintable(byte[] data) {
        StringBuilder sb = new StringBuilder();
        for (byte b : data) {
            int v = b & 0xff;
            if (v >= 0x20 && v < 0x7f) {
                sb.append((char) v);
            } else if (v == 0) {
                break;
            } else {
                return "";
            }
        }
        return sb.toString();
    }

    private static String safeMac(String address) {
        if (TextUtils.isEmpty(address)) {
            return "";
        }
        return address.toUpperCase();
    }
}
