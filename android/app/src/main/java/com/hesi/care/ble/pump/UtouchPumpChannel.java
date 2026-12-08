package com.hesi.care.ble.pump;

import android.app.Activity;
import android.util.Log;

import androidx.annotation.NonNull;

import java.util.HashMap;
import java.util.Map;

import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

/**
 * 联影胰岛素泵独立 MethodChannel / EventChannel，不复用现有 BleChannel。
 */
public final class UtouchPumpChannel implements MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    public static final String METHOD_CHANNEL = "com.hesi.care/utouch_pump";
    public static final String EVENT_CHANNEL = "com.hesi.care/utouch_pump_events";

    private static final String TAG = "UtouchPumpChannel";

    private final Activity mActivity;
    private EventChannel.EventSink mEventSink;

    public UtouchPumpChannel(Activity activity, MethodChannel methodChannel, EventChannel eventChannel) {
        mActivity = activity;
        methodChannel.setMethodCallHandler(this);
        eventChannel.setStreamHandler(this);
        UtouchPumpSessionManager.getInstance().init(activity.getApplicationContext(), event -> {
            if (mEventSink != null) {
                mEventSink.success(event);
            }
        });
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        UtouchPumpSessionManager mgr = UtouchPumpSessionManager.getInstance();
        switch (call.method) {
            case "startScan":
                Log.i(TAG, "method startScan");
                mgr.startScan();
                result.success(true);
                break;
            case "stopScan":
                Log.i(TAG, "method stopScan");
                mgr.stopScan();
                result.success(true);
                break;
            case "connect": {
                String mac = call.argument("mac");
                String sn = call.argument("sn");
                Integer pairingCode = call.argument("pairingCode");
                try {
                    mgr.connect(mac, sn, pairingCode);
                    result.success(true);
                } catch (SecurityException e) {
                    Log.e(TAG, "connect security: " + e.getMessage());
                    result.success(false);
                }
                break;
            }
            case "submitPairingCode": {
                Integer code = call.argument("code");
                if (code == null) {
                    result.error("invalid", "pairing code required", null);
                    return;
                }
                mgr.submitPairingCode(code);
                result.success(true);
                break;
            }
            case "disconnect":
                mgr.disconnect();
                result.success(true);
                break;
            case "resetAfterUnbind":
                Log.i(TAG, "method resetAfterUnbind");
                mgr.resetAfterUnbind();
                result.success(true);
                break;
            case "ensureConnected": {
                String mac = call.argument("mac");
                String sn = call.argument("sn");
                Integer pairingCode = call.argument("pairingCode");
                try {
                    mgr.ensureConnected(mac, sn, pairingCode);
                    result.success(mgr.isSessionReady());
                } catch (SecurityException e) {
                    Log.e(TAG, "ensureConnected security: " + e.getMessage());
                    result.success(false);
                }
                break;
            }
            case "isSessionReady":
                result.success(mgr.isSessionReady());
                break;
            case "sendCommand": {
                Integer cmd = call.argument("cmd");
                String payloadHex = call.argument("payloadHex");
                if (cmd == null) {
                    result.error("invalid", "cmd required", null);
                    return;
                }
                mgr.sendCommand(cmd, payloadHex);
                result.success(true);
                break;
            }
            case "clearPendingHostCommands":
                mgr.clearPendingHostCommands();
                result.success(true);
                break;
            default:
                result.notImplemented();
                break;
        }
    }

    @Override
    public void onListen(Object arguments, EventChannel.EventSink events) {
        mEventSink = events;
        Log.i(TAG, "event channel listen");
    }

    @Override
    public void onCancel(Object arguments) {
        mEventSink = null;
        Log.i(TAG, "event channel cancel");
    }
}
