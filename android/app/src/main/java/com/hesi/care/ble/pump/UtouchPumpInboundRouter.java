package com.hesi.care.ble.pump;

import android.util.Log;

import com.hesi.care.ble.pump.model.PumpPairingResult;

/**
 * 解密后明文帧路由：配对鉴权 + 业务帧回调。
 */
public final class UtouchPumpInboundRouter {

    private static final String TAG = "UtouchPumpInbound";

    private UtouchPumpInboundRouter() {
    }

    public static void routePlainFrame(byte[] frame, UTouchPumpGattClient.Listener listener,
            PumpSessionAuth auth) {
        if (frame == null || frame.length < 6 || listener == null || auth == null) {
            return;
        }
        int cmd = UTouchPumpFrame.readCommand(frame);
        listener.onPlainFrame(frame);

        if (!auth.authenticated) {
            routePairing(cmd, frame, listener, auth);
        }
    }

    private static void routePairing(int cmd, byte[] frame, UTouchPumpGattClient.Listener listener,
            PumpSessionAuth auth) {
        if (cmd == UTouchPumpConstants.CMD_PAIR_REQUEST) {
            if (auth.awaitingPairingInput) {
                listener.onPairingCodeRequired();
            }
        } else if (cmd == UTouchPumpConstants.CMD_PAIR_CODE) {
            int result = readPairingResult(frame);
            Log.i(TAG, "PAIR_CODE result=" + result);
            listener.onPairingCodeResult(result);
            if (PumpPairingResult.isSuccess(result)) {
                auth.authenticated = true;
                auth.awaitingPairingInput = false;
                listener.onSessionReady();
            } else if (PumpPairingResult.canRetry(result)) {
                auth.authenticated = false;
                auth.awaitingPairingInput = true;
                listener.onPairingCodeRequired();
            }
        }
    }

    private static int readPairingResult(byte[] frame) {
        if (frame.length > 6) {
            return frame[6] & 0xff;
        }
        byte[] payload = UTouchPumpFrame.readPayload(frame);
        if (payload.length > 0) {
            return payload[0] & 0xff;
        }
        return -1;
    }
}
