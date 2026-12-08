package com.hesi.care.ble.pump;

import android.util.Log;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.util.Arrays;

import javax.crypto.Cipher;
import javax.crypto.spec.SecretKeySpec;

/**
 * 协议 3.2 密钥解析 + 3.3 AES128-ECB（明文补零到 16 字节整数倍）。
 */
public final class UTouchPumpCrypto {

    private static final String TAG = "UTouchPumpCrypto";

    private UTouchPumpCrypto() {
    }

    /**
     * 与协议文档一致的 generate_key：64 字节混淆输入 -> 16 字节 AES 密钥。
     */
    public static byte[] generateKey(byte[] input64) {
        if (input64 == null || input64.length < UTouchPumpConstants.OBFUSCATED_KEY_LEN) {
            return null;
        }
        byte[] output = new byte[UTouchPumpConstants.AES_KEY_LEN];
        Arrays.fill(output, (byte) 0);
        for (int i = 0; i < 64; i++) {
            int v = input64[i] & 0xff;
            output[i % 16] = (byte) ((output[i % 16] & 0xff) ^ v);
            output[(i + 5) % 16] = (byte) (((output[(i + 5) % 16] & 0xff) + v) & 0xff);
            int rot = ((v >>> 4) | (v << 4)) & 0xff;
            output[(i + 11) % 16] = (byte) ((output[(i + 11) % 16] & 0xff) ^ rot);
        }
        for (int i = 0; i < 16; i++) {
            int a = output[i] & 0xff;
            int b = output[(i + 7) % 16] & 0xff;
            int c = output[(i + 13) % 16] & 0xff;
            output[i] = (byte) ((((a + b) & 0xff) ^ c) & 0xff);
        }
        return output;
    }

    public static byte[] aesEcbEncrypt(byte[] key16, byte[] plain) {
        try {
            byte[] padded = pkcsZeroPad(plain);
            Cipher cipher = Cipher.getInstance("AES/ECB/NoPadding");
            cipher.init(Cipher.ENCRYPT_MODE, new SecretKeySpec(key16, "AES"));
            return cipher.doFinal(padded);
        } catch (Exception e) {
            Log.e(TAG, "aes encrypt: " + e.getMessage());
            return null;
        }
    }

    public static byte[] aesEcbDecrypt(byte[] key16, byte[] cipher) {
        if (cipher == null || cipher.length == 0 || (cipher.length % 16) != 0) {
            return null;
        }
        try {
            Cipher c = Cipher.getInstance("AES/ECB/NoPadding");
            c.init(Cipher.DECRYPT_MODE, new SecretKeySpec(key16, "AES"));
            return c.doFinal(cipher);
        } catch (Exception e) {
            Log.e(TAG, "aes decrypt: " + e.getMessage());
            return null;
        }
    }

    /** 协议：不足 16 字节整数倍则补零（NoPadding + 自补零）。 */
    public static byte[] pkcsZeroPad(byte[] plain) {
        int rem = plain.length % 16;
        int pad = rem == 0 ? 0 : 16 - rem;
        if (pad == 0) {
            return Arrays.copyOf(plain, plain.length);
        }
        return Arrays.copyOf(plain, plain.length + pad);
    }

    public static void writeUint16Le(byte[] buf, int offset, int value) {
        ByteBuffer.wrap(buf, offset, 2).order(ByteOrder.LITTLE_ENDIAN).putShort((short) (value & 0xffff));
    }

    public static int readUint16Le(byte[] buf, int offset) {
        return ByteBuffer.wrap(buf, offset, 2).order(ByteOrder.LITTLE_ENDIAN).getShort() & 0xffff;
    }

    /** 协议帧内指令字为大端（如 0x0105 为 01 05，CRC 计算同序）。 */
    public static void writeUint16Be(byte[] buf, int offset, int value) {
        buf[offset] = (byte) ((value >>> 8) & 0xff);
        buf[offset + 1] = (byte) (value & 0xff);
    }

    public static int readUint16Be(byte[] buf, int offset) {
        return ((buf[offset] & 0xff) << 8) | (buf[offset + 1] & 0xff);
    }

    public static long readUint32Le(byte[] buf, int offset) {
        return ByteBuffer.wrap(buf, offset, 4).order(ByteOrder.LITTLE_ENDIAN).getInt() & 0xffffffffL;
    }
}
