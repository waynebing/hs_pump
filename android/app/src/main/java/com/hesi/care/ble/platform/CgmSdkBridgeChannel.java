package com.hesi.care.ble.platform;

import android.app.Activity;

import com.google.gson.Gson;
import com.google.gson.GsonBuilder;
import com.google.gson.JsonSyntaxException;
import com.hesi.care.ble.base.BluetoothManager;
import com.hs.librex.CalibrationInfo;

import java.util.List;
import java.util.Map;

import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

/**
 * Unified CGM native SDK bridge (Libre2 librex / Eaglenos). GATT remains on legacy BleChannel.
 */
public final class CgmSdkBridgeChannel implements MethodChannel.MethodCallHandler {
    public static final String METHOD_CHANNEL = "com.hesi.care/cgm_sdk_bridge";

    public CgmSdkBridgeChannel(MethodChannel methodChannel) {
        methodChannel.setMethodCallHandler(this);
    }

    @Override
    public void onMethodCall(MethodCall call, MethodChannel.Result result) {
        BluetoothManager manager = BluetoothManager.getInstance();
        switch (call.method) {
            case "authenticateStream": {
                String name = call.argument("bluetoothName");
                String dataHex = call.argument("value");
                String tagId = call.argument("tagId");
                String sensorAuthKey = call.argument("sensorAuthKey");
                Integer contactInt = call.argument("contactInt");
                manager.authenticateStream(
                        name,
                        dataHex,
                        tagId,
                        sensorAuthKey,
                        contactInt == null ? 0 : contactInt);
                result.success(true);
                break;
            }
            case "checkContactInt": {
                String name = call.argument("bluetoothName");
                String dataHex = call.argument("value");
                Integer contactInt = call.argument("contactInt");
                manager.checkContactInt(name, dataHex, contactInt == null ? 0 : contactInt);
                result.success(true);
                break;
            }
            case "parseGluData": {
                String name = call.argument("bluetoothName");
                String dataHex = call.argument("value");
                Integer contactInt = call.argument("contactInt");
                Integer sensorType = call.argument("sensorType");
                Integer activeTimeSeconds = call.argument("activeTimeSeconds");
                Double lastMeasureValue = call.argument("lastMeasureValue");
                String calibration = call.argument("calibration");
                CalibrationInfo calibrationInfo = parseCalibration(calibration);
                manager.parseGluData(
                        name,
                        dataHex,
                        contactInt == null ? 0 : contactInt,
                        calibrationInfo,
                        sensorType == null ? 0 : sensorType,
                        activeTimeSeconds == null ? 0 : activeTimeSeconds,
                        lastMeasureValue == null ? 0d : lastMeasureValue);
                result.success(true);
                break;
            }
            case "correctGlucose": {
                String name = call.argument("bluetoothName");
                List<?> originalValuesList = call.argument("originalValues");
                List<?> prevOriginalValuesList = call.argument("prevOriginalValues");
                Double prevGlucoseVal = call.argument("prevGlucoseVal");
                Double mK2 = call.argument("mK2");
                Integer preIndex = call.argument("preIndex");
                String addition = call.argument("addition");
                manager.correctGluCose(
                        name,
                        toDoubleArray(originalValuesList),
                        toDoubleArray(prevOriginalValuesList),
                        prevGlucoseVal == null ? 0d : prevGlucoseVal,
                        mK2 == null ? 0d : mK2,
                        preIndex == null ? 0 : preIndex,
                        addition == null ? "" : addition);
                result.success(true);
                break;
            }
            default:
                result.notImplemented();
                break;
        }
    }

    private static CalibrationInfo parseCalibration(String calibration) {
        if (calibration == null || calibration.isEmpty()) {
            return null;
        }
        try {
            return new Gson().fromJson(calibration, CalibrationInfo.class);
        } catch (JsonSyntaxException ignored) {
            return null;
        }
    }

    private static double[] toDoubleArray(List<?> list) {
        if (list == null || list.isEmpty()) {
            return new double[0];
        }
        double[] out = new double[list.size()];
        for (int i = 0; i < list.size(); i++) {
            Object item = list.get(i);
            if (item instanceof Map) {
                Map<?, ?> itemMap = (Map<?, ?>) item;
                Object v = itemMap.get("originalValue");
                out[i] = v == null ? 0d : ((Number) v).doubleValue();
            } else {
                out[i] = ((Number) item).doubleValue();
            }
        }
        return out;
    }
}
