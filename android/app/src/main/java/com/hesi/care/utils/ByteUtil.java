package com.hesi.care.utils;

import android.bluetooth.BluetoothGattCharacteristic;

import java.io.ByteArrayOutputStream;
import java.util.Formatter;
import java.util.List;
import java.util.Locale;

public class ByteUtil {

    private static final String HEX_STRING = "0123456789abcdef";

    /**
     * Returns the size of a give value type.
     */
    public static int getTypeLen(int formatType) {
        return formatType & 0xF;
    }

    /**
     * Convert a signed byte to an unsigned int.
     */
    public static int unsignedByteToInt(byte b) {
        return b & 0xFF;
    }

    /**
     * Convert signed bytes to a 16-bit unsigned int.
     */
    public static int unsignedBytesToInt(byte b0, byte b1) {
        return (unsignedByteToInt(b0) + (unsignedByteToInt(b1) << 8));
    }

    public static int unsignedBytesToInt(byte b0, byte b1, byte b2) {
        return (unsignedByteToInt(b0) + (unsignedByteToInt(b1) << 8)) + (unsignedByteToInt(b2) << 16);
    }

    /**
     * Convert signed bytes to a 32-bit unsigned int.
     */
    public static int unsignedBytesToInt(byte b0, byte b1, byte b2, byte b3) {
        return (unsignedByteToInt(b0) + (unsignedByteToInt(b1) << 8)) + (unsignedByteToInt(b2) << 16) + (unsignedByteToInt(b3)
                << 24);
    }

    /**
     * Convert an unsigned integer value to a two's-complement encoded
     * signed value.
     */
    public static int unsignedToSigned(int unsigned, int size) {
        if ((unsigned & (1 << size - 1)) != 0) {
            unsigned = -1 * ((1 << size - 1) - (unsigned & ((1 << size - 1) - 1)));
        }
        return unsigned;
    }

    public static short bytesToShort(byte[] b) {
        return (short) (((b[1] << 8) | b[0] & 0xff));
    }

    /**
     * Convert signed bytes to a 16-bit short float value.
     */
    public static float bytesToFloat(byte b0, byte b1) {
        return (float) unsignedByteToInt(b0) + ((unsignedByteToInt(b1) & 0x0F) << 8);
    }

    /**
     * Convert signed bytes to a 32-bit short float value.
     */
    public static float bytesToFloat(byte b0, byte b1, byte b2, byte b3) {
        int mantissa = unsignedToSigned(unsignedByteToInt(b0) + (unsignedByteToInt(b1) << 8) + (unsignedByteToInt(b2) << 16), 24);
        return (float) (mantissa * Math.pow(10, b3));
    }

    public static float bytesToFloat(List<Byte> array) {
        if (array.size() > 4) {
            return 0;
        }
        int value = 0;
        value = value | (array.get(0) & 0xff);
        value = value | (array.get(1) & 0xff) << 8;
        value = value | (array.get(2) & 0xff) << 16;
        value = value | (array.get(3) & 0xff) << 24;
        return Float.intBitsToFloat(value);
    }

    public static float bytesToFloat(byte[] data, int formatType, int offset) {
        if ((offset + getTypeLen(formatType)) > data.length) {
            return 0;
        }

        switch (formatType) {
            case BluetoothGattCharacteristic.FORMAT_SFLOAT:
                return bytesToFloat(data[offset], data[offset + 1]);

            case BluetoothGattCharacteristic.FORMAT_FLOAT:
                return bytesToFloat(data[offset], data[offset + 1], data[offset + 2], data[offset + 3]);
        }

        return 0;
    }

    public static String byteToHexStr(byte data) {
        String hexStr = Integer.toHexString(0xFF & data);
        if (hexStr.length() < 2) {
            hexStr = hexStr + "0";
        }
        return hexStr.toUpperCase(Locale.CHINA);
    }

    public static String bytesToHexString(byte[] bArray) {
        StringBuffer sb = new StringBuffer(bArray.length);
        String sTemp;
        for (int i = 0; i < bArray.length; i++) {
            sTemp = Integer.toHexString(0xFF & bArray[i]);
            if (sTemp.length() < 2) {
                sb.append(0);
            }
            sb.append(sTemp.toUpperCase());
        }
        return sb.toString();
    }

    public static String bytesToHexString(List<Byte> bArray) {
        StringBuffer sb = new StringBuffer(bArray.size());
        String sTemp;
        for (int i = 0; i < bArray.size(); i++) {
            sTemp = Integer.toHexString(0xFF & bArray.get(i));
            if (sTemp.length() < 2) {
                sb.append(0);
            }
            sb.append(sTemp.toUpperCase());
        }
        return sb.toString();
    }

    /**
     * 16进制转换成为string类型字符串
     *
     * @param bytes
     * @return
     */
    public static String decode(String bytes) {
        ByteArrayOutputStream baos = new ByteArrayOutputStream(bytes.length() / 2);
        //将每2位16进制整数组装成一个字节
        for (int i = 0; i < bytes.length(); i += 2) {
            baos.write((HEX_STRING.indexOf(bytes.charAt(i)) << 4 | HEX_STRING.indexOf(bytes.charAt(i + 1))));
        }
        String bb = "";
        try {
            bb = baos.toString("utf-16le");
        } catch (Exception e) {
            e.printStackTrace();
        }
        return bb;
    }

    //十六进制转换成Ascii字符
    public static String hexToAsciiChar(String hex) {
        StringBuilder sb = new StringBuilder();
        StringBuilder temp = new StringBuilder();
        //49204c6f7665204a617661 split into two characters 49, 20, 4c...
        for (int i = 0; i < hex.length() - 1; i += 2) {
            //grab the hex in pairs
            String output = hex.substring(i, (i + 2));
            //convert hex to decimal
            int decimal = Integer.parseInt(output, 16);
            //convert the decimal to character
            sb.append((char) decimal);
            temp.append(decimal);
        }

        return sb.toString();
    }

    //将字符串转换成16进制
    public static byte[] hexStringToBytes(String hexString) {
        if (hexString == null || hexString.isEmpty()) {
            return null;
        }
        hexString = hexString.replaceAll("\\s+", "");
        hexString = hexString.toUpperCase();
        int length = hexString.length() / 2;
        char[] hexChars = hexString.toCharArray();
        byte[] d = new byte[length];
        for (int i = 0; i < length; i++) {
            int pos = i * 2;
            d[i] = (byte) (charToByte(hexChars[pos]) << 4 | charToByte(hexChars[pos + 1]));
        }
        return d;
    }

    private static byte charToByte(char c) {
        return (byte) "0123456789ABCDEF".indexOf(c);
    }

    //byte转二进制字符串
    public static String byteToBinaryStr(byte data) {
        StringBuilder sb = new StringBuilder(8);
        for (int i = 7; i >= 0; i--) {
            sb.append((data >> i) & 1);
        }
        return sb.toString();
    }

    public static String bytesToBinaryStr(byte[] bytes) {
        if (bytes == null || bytes.length == 0) {
            return null;
        }

        StringBuilder binarySb = new StringBuilder();
        for (byte item : bytes) {
            binarySb.append(byteToBinaryStr(item));
        }
        return binarySb.toString();
    }

    //二进制转十进制
    public static int binaryToDec(String binary) {
        int decimal = 0;
        int power = 0;
        for (int i = binary.length() - 1; i >= 0; i--) {
            if (binary.charAt(i) == '1') {
                decimal += Math.pow(2, power);
            }
            power++;
        }
        return decimal;
    }

    public static String bytesToMacAddress(byte[] macBytes) {
        StringBuilder sb = new StringBuilder();
        Formatter formatter = new Formatter(sb);
        for (int i = 0; i < macBytes.length; i++) {
            formatter.format("%02X%s", macBytes[5 - i], (i < 5) ? ":" : "");
        }
        formatter.close();
        return sb.toString();
    }
}
