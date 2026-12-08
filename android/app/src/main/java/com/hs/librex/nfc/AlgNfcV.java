package com.hs.librex.nfc;

import android.nfc.Tag;
import android.nfc.tech.NfcV;
import android.util.Log;

import com.hesi.care.utils.ByteUtil;
import com.hs.cgm.jni.Natives;
import com.hs.librex.LibreParser;

import java.io.IOException;
import java.util.Arrays;

public class AlgNfcV {
    private static final String TAG = "AlgNfcV";
    private static final long nfcReadTimeout = 5000; // [ms]
    //读取patch信息的指令
    private static final byte[] CMD_READ_PATCH = {(byte) 0x02, (byte) 0xA1, (byte) 0x07};

    private static void log(final String str) {
        Log.d(TAG, str);
    }

    public static boolean goodNfc(final byte[] data) {
        return data != null && data.length > 0 && (data[0] & 1) == 0;
    }

    //nfc读写
    public static byte[] nfcTrans(NfcV nfcV, byte[] cmd) {
        try {
            return nfcV.transceive(cmd);
        } catch (IOException e) {
            Log.e(TAG, "nfc trans ex:" + e.getMessage());
        }
        return null;
    }

    //连续读取多个数据块
    public static byte[] readBlockData(NfcV nfcV, int startBlk, int readBlkNum) {
        //读取的总数据的缓存
        byte[] readData = new byte[readBlkNum * 8];
        //此次读取数据的截止块号
        int endBlk = startBlk + readBlkNum;
        //单次读取的数据块的个数
        int ibkNum = 0;
        byte[] cmd;
        //单次读取的数据结果
        byte[] blkData = null;

        //循环读取数据块
        for (int i = startBlk; i < endBlk; i += 3) {
            //每次读取的数据块个数，最大为3
            ibkNum = Math.min(endBlk - i, 3);

            cmd = new byte[]{(byte) 0x02, (byte) 0xB3, (byte) 0x07, (byte) (i & 0xFF),
                    (byte) (i >> 8), (byte) (ibkNum - 1)};
            //读取数据为空，再次重读（重试次数3次）
            int retryCount = 3;
            while (retryCount-- > 0) {
                blkData = nfcTrans(nfcV, cmd);
                if (blkData != null) {
                    break;
                }
            }
            if (blkData == null) {
                return null;
            }
//            Log.e(TAG, "blockData[" + i + "]=" + ByteUtil.bytesToHexString(blkData));

            //返回数据的第一个字节是返回码，00表示正确接收到NFC标签响应，非0为错误代码。所以有效数据需要去除第一个字节
            blkData = Arrays.copyOfRange(blkData, 1, blkData.length);
            if (blkData.length < 8) {
                continue;
            }

            //将读取的数据放入总缓存
            for (int j = 0; j < ibkNum; j++) {
                System.arraycopy(blkData, j * 8, readData, (i - startBlk) * 8 + j * 8, 8);
            }
        }
        return readData;
    }

    //nfc读写
    public static byte[] nfcTransTimes(NfcV nfc, byte[] cmd) {
        final int retries = 5;
        long startReadingTime = System.currentTimeMillis();
        for (int i = 0; i < retries; i++) {
            try {
                byte[] data = nfc.transceive(cmd);
                if (goodNfc(data)) {
                    return data;
                }
            } catch (Throwable e) {
                if ((System.currentTimeMillis() > startReadingTime + nfcReadTimeout)) {
                    Log.i(TAG, "tag read timeout");
                    return null;
                }
            }
        }
        return null;
    }

    private static byte[] wholeNfcCmdTimes(final Tag tag, final byte[] cmd, int times) {
        Log.i(TAG, "wholeNfcCmdTimes " + times);
        for (int outi = 0; outi < times; outi++) {
            final NfcV nfcVTag = NfcV.get(tag);
            if (nfcVTag == null) {
                Log.e(TAG, "NfcV.get(tag)==null");
                return null;
            }

            try {
                nfcVTag.connect();
                final long endReadingTime = System.currentTimeMillis() + nfcReadTimeout;
                byte[] infodata = null;
                int it = times;
                do {
                    try {
                        Log.d(TAG, "NFC_TX CMD: " + ByteUtil.bytesToHexString(cmd));
                        infodata = nfcVTag.transceive(cmd);
                    } catch (Throwable error) {
                        String mess = error.toString();
                        Log.i(TAG, "transceive " + mess);
                        if ((System.currentTimeMillis() > endReadingTime)) {
                            Log.i(TAG, "tag read timeout " + System.currentTimeMillis());
                            return null;
                        }
                    }
                    if (goodNfc(infodata)) {
                        return infodata;
                    }
                } while (--it != 0);
                Log.i(TAG, "tried " + times + " times");
                return null;
            } catch (Exception e) {
                Log.i(TAG, "wholeNfcCmdTimes error:" + e.getMessage());
            } finally {
                try {
                    Log.i(TAG, "nfcvTag.close()");
                    nfcVTag.close();
                } catch (Exception e) {
                    Log.e(TAG, "close nfcV error:" + e.getMessage());
                }
            }
        }
        return null;
    }

    public static byte[] wholeNfcCmd(final Tag tag, final byte[] cmd) {
        return wholeNfcCmdTimes(tag, cmd, 10);
    }

    private static byte[] nfcCmd(final Tag tag, final byte[] cmd) {
        byte[] res = wholeNfcCmd(tag, cmd);
        if (res == null) {
            return null;
        }
        return Arrays.copyOfRange(res, 1, res.length);
    }

    public static boolean nfcTry(final Tag tag) {
        log("nfcTry");
        return nfcCmd(tag, new byte[]{38, 1, 0}) != null;
    }

    private static byte[] nfcCmdTimes(final Tag tag, final byte[] cmd, int times) {
        byte[] res = wholeNfcCmdTimes(tag, cmd, times);
        if (res == null) {
            return null;
        }
        return Arrays.copyOfRange(res, 1, res.length);
    }

    public static byte[] nfcInfoTimes(final Tag tag, int times) {
        log("nfcInfoTimes: " + times);
        return nfcCmdTimes(tag, CMD_READ_PATCH, times);
    }

    public static byte[] nfcInfo(final Tag tag) {
        log("nfcInfo");
        return nfcCmd(tag, CMD_READ_PATCH);
    }

    public static byte[] readPatch(NfcV nfcV) {
        byte[] patchInfo = nfcTrans(nfcV, CMD_READ_PATCH);
        if (patchInfo == null) {
            return null;
        }
        return Arrays.copyOfRange(patchInfo, 1, patchInfo.length);
    }

    //激活CGM
    public static byte[] activeLibreH(NfcV nfcV) {
        //取当前时间（System.currentTimeMillis()获取的是毫秒值，所以除以1000获取秒值）
        int currTicks = (int) (System.currentTimeMillis() / 1000);
        byte cmd20 = (byte) ((((currTicks - LibreParser.BASE_TIME) / 60) >> 16) & 0xFF);
        byte cmd21 = (byte) ((((currTicks - LibreParser.BASE_TIME) / 60) >> 8) & 0xFF);
        byte cmd22 = (byte) (((currTicks - LibreParser.BASE_TIME) / 60) & 0xFF);
        byte[] cmd =
                {0x02, (byte) 0xA0, 0x07, (byte) 0xC2, (byte) 0xAD, 0x00, (byte) 0x90, 0x4A, 0x45,
                        0x4D, 0x57, 0x31, 0x36, 0x38, 0x2D, 0x54, 0x38, 0x36, 0x32, 0x30, cmd20,
                        cmd21, cmd22};
        return nfcTrans(nfcV, cmd);
    }

    public static boolean activate(final Tag tag, byte[] info, byte[] uid) {
        log("start activate");
        //Overbodig?
        if (!nfcTry(tag)) {
            return false;
        }

        if (Gen2.getVersion(info) == 2) {
            Log.i(TAG, "libre2 activate");
            return Gen2.activate(tag);
        } else {
            byte activationCommand = Natives.activationcommand(info);
            log("command=" + activationCommand);
            byte person = 0;
            byte[] activationPayload = Natives.activationpayload(uid, info, person);
            Log.i(TAG, "Non libre2 activate");
            byte[] preCmd = {2, activationCommand, 7};
            byte[] cmd = new byte[(preCmd.length + activationPayload.length)];
            System.arraycopy(preCmd, 0, cmd, 0, preCmd.length);
            System.arraycopy(activationPayload, 0, cmd, preCmd.length, activationPayload.length);
            log("activate cmd = " + ByteUtil.bytesToHexString(cmd));
            if (nfcCmd(tag, cmd) == null) {
                log("activation failed");
                return false;
            }
        }
        return true;
    }

    //读取通用信息
    public static byte[] readLibreHCommData(NfcV nfcV) {
        return readBlockData(nfcV, 0, 22);
    }

    public static byte[] readNfcTag(NfcV nfcv, byte[] uid, byte[] info) {
        log("readNfcTag");
        try {
            if (!nfcv.isConnected()) {
                nfcv.connect();
            }
            return readDataLibre2(nfcv, uid, info);
        } catch (IOException e) {
            return null;
        }
    }

    public static byte[] readDataLibre2(NfcV nfc, byte[] uid, byte[] info) {
        final int start = 0;
        final int len = 344;
        if (Gen2.getVersion(info) == 2) {
            return Gen2.getUsPatch(nfc, uid, start, len);
        } else {
            return readOnceData(nfc, uid, start, len);
        }
    }

    public static byte[] readOnceData(NfcV nfc, byte[] uid, int start, int len) {
        Log.i(TAG, "readOnceData " + start + " " + len);
        int startinblocks = start / 8;
        int startblock = start % 8;
        int totlen = len + startblock;
        int blocks = (totlen + 7) / 8;
        int lenwholeblocks = blocks * 8;
        byte[] buf = new byte[lenwholeblocks];
        int iter = 0;
        while (iter < blocks) {
            int curblock = startinblocks + iter;
            int min = Math.min(3, blocks - iter);
            byte[] received =
                    nfcTransTimes(nfc, new byte[]{2, 35, (byte) curblock, (byte) (min - 1)});
            if (!goodNfc(received) || received.length < (min * 8) + 1) {
                return null;
            }
            int destpos = iter * 8;
            int copylen = Math.min(received.length - 1, lenwholeblocks - destpos);
            Log.i(TAG, "destpos=" + destpos + " len=" + copylen);
            System.arraycopy(received, 1, buf, destpos, copylen);
            iter += min;
        }
        return Arrays.copyOfRange(buf, startblock, totlen);
    }

    //打开Libre2的蓝牙流
    public static boolean enableStreaming(final Tag tag, byte[] auth, byte[] bleaddr) {
        return Gen2.gen2enableStreaming(tag, auth, bleaddr);
    }

    public static byte[] enableStreaming2(final Tag tag, byte[] payload) {
        byte[] cmd = {2, -95, 7};
        byte[] all = new byte[(cmd.length + payload.length)];
        System.arraycopy(cmd, 0, all, 0, cmd.length);
        System.arraycopy(payload, 0, all, cmd.length, payload.length);
        return nfcCmd(tag, all);
    }
}



