package com.hs.librex.nfc;

import static java.util.Arrays.copyOfRange;

import android.nfc.Tag;
import android.nfc.tech.NfcV;
import android.util.Log;

import com.hesi.care.utils.ByteUtil;
import com.hs.cgm.jni.Natives;

import java.util.Arrays;

public class Gen2 {
    public static final boolean newVersion = true;
    private static final String TAG = "Gen2";

    public static int GEN2_CMD_DECRYPT_BLE_DATA = 773;
    public static int GEN2_CMD_DECRYPT_NFC_DATA = 12545;
    public static int GEN2_CMD_DECRYPT_NFC_STREAM = 6520;
    public static int GEN2_CMD_END_SESSION = 37400;
    public static int GEN2_CMD_GET_AUTH_CONTEXT = 28960;
    public static int GEN2_CMD_GET_BLE_AUTHENTICATED_CMD = 6505;
    public static int GEN2_CMD_GET_CREATE_SESSION = 29465;
    public static int GEN2_CMD_GET_NFC_AUTHENTICATED_CMD = 6440;
    public static int GEN2_CMD_GET_PVALUES = 6145;
    public static int GEN2_CMD_INIT_LIB = 0;
    public static int GEN2_CMD_VERIFY_RESPONSE = 22321;
    public static int GEN2_ERROR_PROCESS_ERROR = -99;

    public static boolean loadAlgo() {
        return Natives.abbottinit();
    }

    public static byte[] lastV2(int i, int i2, int i3, byte[] bArr) {
        return Natives.V2(GEN2_CMD_DECRYPT_NFC_STREAM, i, new byte[]{(byte) i2, (byte) i3}, bArr);
    }

    public static byte[] readScanEnd(NfcV nfc, int start, int len, int extra) {
        Log.i(TAG, "readScanEnd " + start + " " + len + " " + extra);
        int startinblocks = start / 8;
        int startblock = start % 8;
        int totlen = len + startblock;
        int blocks = (totlen + 7) / 8;
        int lenwholeblocks = blocks * 8;
        byte[] buf = new byte[lenwholeblocks];
        int iter = 0;
        int uitit = 0;

        while (iter < blocks) {
            int curblock = startinblocks + iter;
            int min = Math.min(3, blocks - iter);
            byte[] received = AlgNfcV.nfcTransTimes(nfc, new byte[]{2, -95, 7, 33, (byte) curblock,
                    (byte) (min - 1)});
            if (!AlgNfcV.goodNfc(received) || received.length < (((min + 1) * 8) + 1)) {
                return null;
            }
            int takelen = received.length - 9;
            System.arraycopy(received, 9, buf, uitit, takelen);
            uitit += takelen;
            iter += min;
        }

        byte[] doorp2 = lastV2(extra, startinblocks, blocks, buf); //verschil

        return copyOfRange(doorp2, startblock, totlen);
    }

    public static int v1check(int i, int i2, byte[] bArr) {
        return Natives.V1(GEN2_CMD_GET_CREATE_SESSION, i, new byte[]{(byte) i2}, bArr);
    }

    public static void FSLLFailure() {
        Log.e(TAG, "FSLLAuthFailure");
    }

    //	byte[] uid = tag.getId();
    public static byte[] getUsPatch(NfcV nfc, byte[] uid, int start, int len) {
        if (!Natives.abbottinit()) {
            Log.e(TAG, "abbott  init failed");
            return null;
        }
        Log.d(TAG, "getUsPatch");

        final byte value = 0x1f;
        byte[] outar = new byte[0x13];
        int res = scanner(nfc, uid, value, outar);
        if (res < 0) {
            return null;
        }

        //==static private byte[] nfccmd(final Tag tag, final byte[] cmd)
        final byte[] transRes = AlgNfcV.nfcTransTimes(nfc, outar);
        if (!AlgNfcV.goodNfc(transRes)) {
            errorP1(res);
            return null;
        }

        byte[] notFirst = copyOfRange(transRes, 1, transRes.length);
        int checked = v1check(res, 0, notFirst);
        if (checked == -0xf) {
            Log.e(TAG, "v1check == -0xf");
            FSLLFailure();
            if (res > 0) {
                errorP1(res);
            }
            return null;
        } else {
            if (checked != -0x9) {
                if (checked >= 0) {
                    final byte[] nogeens = readScanEnd(nfc, start, len, res);
                    if (res == 0) {
                        return nogeens;
                    }
                    errorP1(res);
                    return nogeens;
                } else {
                    Log.e(TAG, "checked < 0");
                    if (res == 0) {
                        return null;
                    }
                    errorP1(res);
                    return null;
                }
            } else {
                Log.e(TAG, "checked == -0x9");
                FSLLFailure();
                if (res > 0) {
                    errorP1(res);
                }
                return null;
            }
        }
    }

    public static int scanner(NfcV nfc, byte[] uid, byte b, byte[] uitar) {
        try {
            int numb = 0;
            final byte always7 = uid[6];
            if (newVersion) {
                byte[] extra = AlgNfcV.nfcTransTimes(nfc, new byte[]{2, -95, always7, 34});
                if (!AlgNfcV.goodNfc(extra)) {
                    Log.e(TAG, "new byte[]{2, -95, 7, 34}) failed");
                    return -1;
                }
                numb = (extra[3] | (extra[4] << 8)) & 0xFFFF;
            }

            byte[] a = AlgNfcV.nfcTransTimes(nfc, new byte[]{2, -95, always7, 32});
            if (AlgNfcV.goodNfc(a)) {
                byte[] result = copyOfRange(a, 1, a.length);
                return v1v2addCommand(b, numb, uid, result, uitar);
            } else {
                if (a == null) {
                    Log.d(TAG, "scanner returned null");
                } else {
                    Log.d(TAG, "scanner returned " + Arrays.toString(a));
                }
                return -1;
            }
        } catch (Throwable error) {
            Log.d(TAG, "scanner error:" + error.getMessage());
        }
        return -1;
    }

    public static int errorP1(int i) {
        return Natives.V1(GEN2_CMD_END_SESSION, i, null, null);
    }

    private static int v1v2addCommand(int i, int numb, byte[] bArr, byte[] bArr2, byte[] bArrout) {
        Log.d(TAG, "v1v2addCommand(" + i + " ...)");
        byte[] bArr4 = new byte[2];
        int resP1 = Natives.V1(GEN2_CMD_GET_AUTH_CONTEXT, numb, bArr, null);
        if (resP1 < 0) {
            return resP1;
        }
        bArr4[0] = 0;
        byte b = (byte) i;
        bArr4[1] = b;
        byte[] P2res = Natives.V2(GEN2_CMD_GET_NFC_AUTHENTICATED_CMD, resP1, bArr4, bArr2);
        if (P2res == null) {
            errorP1(resP1);
            return GEN2_ERROR_PROCESS_ERROR;
        }
        System.arraycopy(P2res, 0, bArrout, 0, P2res.length);
        bArrout[0] = 2;
        bArrout[1] = -95;
        bArrout[2] = 7;
        bArrout[3] = b;
        return resP1;
    }

    public static int getVersion(byte[] info) {
        return Natives.getinfogen(info);
    }

    private static int v2v1streaming(int i, int i2, byte[] bArr, byte[] bArr2) {
        byte[] P2res =
                Natives.V2(GEN2_CMD_VERIFY_RESPONSE, i, new byte[]{(byte) i2, (byte) bArr2.length},
                           bArr);

        if (P2res == null) {
            Natives.V1(GEN2_CMD_END_SESSION, i, null, null);
            return GEN2_ERROR_PROCESS_ERROR;
        }

        System.arraycopy(P2res, 0, bArr2, 0, P2res.length);

        return bArr2.length;
    }

    private static boolean lastEnableBle(int i, byte[] aTail, byte[] aAuth, byte[] aBleAddr) {
        byte[] bArr4 = new byte[9];
        byte[] bArr5 = new byte[1];

        if (v2v1streaming(i, 0, aTail, bArr4) < 0) {
            return false;
        }

        if (newVersion) {
            bArr5[0] = 9;
            byte[] P2res = Natives.V2(GEN2_CMD_GET_PVALUES, i, bArr5, null);
            if (P2res == null) {
                return false;
            }
            Log.i(TAG, "P2res.length=" + P2res.length);
            System.arraycopy(bArr4, 0, aBleAddr, 0, 6);

            int begin = P2res.length - 2;
            System.arraycopy(P2res, 0, aAuth, 0, begin);
            System.arraycopy(bArr4, 6, aAuth, begin, 3);
            System.arraycopy(P2res, begin, aAuth, begin + 3, 2);
        } else {
            bArr5[0] = 7;
            byte[] P2res = Natives.V2(GEN2_CMD_GET_PVALUES, i, bArr5, null);
            if (P2res == null) {
                return false;
            }
            System.arraycopy(bArr4, 0, aBleAddr, 0, 6);
            System.arraycopy(P2res, 0, aAuth, 0, P2res.length);
            System.arraycopy(bArr4, 6, aAuth, P2res.length, 3);
        }

        return true;
    }

    private static boolean inactivate(NfcV nfc, byte[] uid) {
        byte[] outarv2 = new byte[0x13];
        byte value = 27;
        Log.d(TAG, "activate");
        int resv1 = scanner(nfc, uid, value, outarv2);
        if (resv1 < 0) {
            return false;
        }

        final byte[] resp1 = AlgNfcV.nfcTransTimes(nfc, outarv2);
        final boolean res = resp1 != null &&
                (v2v1streaming(resv1, 0, Arrays.copyOfRange(resp1, 1, resp1.length), new byte[5]) >
                        0);
        errorP1(resv1);
        return res;
    }

    public static boolean activate(final Tag tag) {
        try {
            byte[] uid = tag.getId();
            final NfcV nfc = NfcV.get(tag);
            nfc.connect();
            boolean res = inactivate(nfc, uid);
            nfc.close();
            return res;
        } catch (Throwable error) {
            Log.e(TAG, "activate error:" + error.getMessage());
        }
        return false;
    }

    public static boolean activate(NfcV nfc, byte[] uid) {
        byte[] outarv2 = new byte[0x13];
        byte value = 27;
        Log.d(TAG, "activate");
        int resv1 = scanner(nfc, uid, value, outarv2);
        if (resv1 < 0) {
            return false;
        }

        final byte[] resp1 = AlgNfcV.nfcTransTimes(nfc, outarv2);
        final boolean res = resp1 != null &&
                (v2v1streaming(resv1, 0, Arrays.copyOfRange(resp1, 1, resp1.length), new byte[5]) >
                        0);
        errorP1(resv1);
        return res;
    }

    public static boolean gen2enableStreaming(NfcV nfc, byte[] uid, byte[] auth, byte[] bleMac) {
        Log.d(TAG, "gen2 enable streaming");
        byte[] outarv2 = new byte[0x13];
        byte value = 0x1e;
        int resv1 = scanner(nfc, uid, value, outarv2);
        Log.d(TAG, "scanner=" + resv1);
        if (resv1 >= 0) {
            byte[] resp1 = AlgNfcV.nfcTransTimes(nfc, outarv2);
            if (!AlgNfcV.goodNfc(resp1)) {
                FSLLFailure();
                if (resv1 > 0) {
                    errorP1(resv1);
                }
                return false;
            } else {
                byte[] tail = copyOfRange(resp1, 1, resp1.length);
                if (lastEnableBle(resv1, tail, auth, bleMac)) {
                    Log.d("ID", "BLE MAC:" + ByteUtil.bytesToHexString(bleMac));
                    Log.d("ID", "BLE Auth:" + ByteUtil.bytesToHexString(auth));

                    if (resv1 > 0) {
                        errorP1(resv1);
                    }
                    return true;
                } else {
                    FSLLFailure();
                    return false;
                }
            }
        } else {
            return false;
        }
    }

    public static boolean gen2enableStreaming(final Tag tag, byte[] auth, byte[] addr) {
        try {
            byte[] uid = tag.getId();
            final NfcV nfc = NfcV.get(tag);
            if (!nfc.isConnected()) {
                nfc.connect();
            }
            boolean res = gen2enableStreaming(nfc, uid, auth, addr);
            nfc.close();
            return res;
        } catch (Throwable error) {
            Log.e(TAG, "gen2enableStreaming error:" + error.getMessage());
        }

        return false;
    }
}
