package com.hs.cgm.jni;

import android.util.Log;

public class Natives {
    static final private String TAG = "Natives";

    static {
        try {
            Log.d(TAG, "before LoadLibrary");
            System.loadLibrary("g");
            Log.d(TAG, "after LoadLibrary");
        } catch (Throwable error) {
            String mess = error.getMessage();
            if (mess == null) {
                mess = "error";
            }
            Log.e(TAG, mess);
        }
    }

    public static native boolean abbottinit();

    public static native int V1(int i, int i2, byte[] ar1, byte[] ar2);

    public static native byte[] V2(int i, int i2, byte[] ar1, byte[] ar2);

    public static native int nfcdata(byte[] uid, byte[] info, byte[] dat, GlucoseHistory histVal,
                                     GlucoseNow nowVal);

    public static native int getinfogen(byte[] info);

    public static native byte activationcommand(byte[] info);

    public static native byte[] activationpayload(byte[] id, byte[] info, byte person);
}


