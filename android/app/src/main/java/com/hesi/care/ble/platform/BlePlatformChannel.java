package com.hesi.care.ble.platform;

import android.app.Activity;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;

import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

public final class BlePlatformChannel implements MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    public static final String METHOD_CHANNEL = "com.hesi.care/ble_platform";
    public static final String EVENT_CHANNEL = "com.hesi.care/ble_platform_events";

    private EventChannel.EventSink mEventSink;

    public BlePlatformChannel(Activity activity, MethodChannel methodChannel, EventChannel eventChannel) {
        BleGattEngine.getInstance().init(activity.getApplicationContext(), event -> {
            EventChannel.EventSink sink = mEventSink;
            if (sink != null) {
                sink.success(event);
            }
        });
        methodChannel.setMethodCallHandler(this);
        eventChannel.setStreamHandler(this);
    }

    @Override
    public void onMethodCall(MethodCall call, MethodChannel.Result result) {
        BleGattEngine engine = BleGattEngine.getInstance();
        switch (call.method) {
            case "startScan": {
                List<String> serviceUuids = call.argument("serviceUuids");
                result.success(engine.startScan(serviceUuids));
                break;
            }
            case "stopScan":
                result.success(engine.stopScan());
                break;
            case "connect": {
                String sessionId = call.argument("sessionId");
                String deviceKind = call.argument("deviceKind");
                String mac = call.argument("mac");
                String serviceUuid = call.argument("serviceUuid");
                String notifyUuid = call.argument("notifyUuid");
                String writeUuid = call.argument("writeUuid");
                Boolean autoEnableNotify = call.argument("autoEnableNotify");
                result.success(engine.connect(sessionId, deviceKind, mac, serviceUuid, notifyUuid, writeUuid,
                        autoEnableNotify == null || autoEnableNotify));
                break;
            }
            case "disconnect": {
                String sessionId = call.argument("sessionId");
                result.success(engine.disconnect(sessionId));
                break;
            }
            case "isSessionReady": {
                String sessionId = call.argument("sessionId");
                result.success(engine.isSessionReady(sessionId));
                break;
            }
            case "requestMtu": {
                String sessionId = call.argument("sessionId");
                Integer mtu = call.argument("mtu");
                result.success(engine.requestMtu(sessionId, mtu == null ? 247 : mtu));
                break;
            }
            case "writeCharacteristic": {
                String sessionId = call.argument("sessionId");
                String serviceUuid = call.argument("serviceUuid");
                String characteristicUuid = call.argument("characteristicUuid");
                String payloadHex = call.argument("payloadHex");
                String requestId = call.argument("requestId");
                result.success(engine.writeCharacteristic(sessionId, serviceUuid, characteristicUuid, payloadHex, requestId));
                break;
            }
            case "enableNotify": {
                String sessionId = call.argument("sessionId");
                String serviceUuid = call.argument("serviceUuid");
                String characteristicUuid = call.argument("characteristicUuid");
                result.success(engine.enableNotify(sessionId, serviceUuid, characteristicUuid));
                break;
            }
            case "readCharacteristic": {
                String sessionId = call.argument("sessionId");
                String serviceUuid = call.argument("serviceUuid");
                String characteristicUuid = call.argument("characteristicUuid");
                result.success(engine.readCharacteristic(sessionId, serviceUuid, characteristicUuid));
                break;
            }
            default:
                result.notImplemented();
                break;
        }
    }

    @Override
    public void onListen(Object arguments, EventChannel.EventSink events) {
        mEventSink = events;
    }

    @Override
    public void onCancel(Object arguments) {
        mEventSink = null;
    }
}
