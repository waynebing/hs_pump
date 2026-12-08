package com.hesi.care.ble;

import android.content.Context;
import android.text.TextUtils;
import android.util.Log;

import com.google.gson.Gson;
import com.google.gson.GsonBuilder;
import com.google.gson.JsonSyntaxException;
import com.hesi.care.basechannel.BaseChannel;
import com.hesi.care.ble.base.BluetoothManager;
import com.hesi.care.logcat.LogUtils;
import com.hs.librex.CalibrationInfo;

import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;

import io.flutter.plugin.common.BasicMessageChannel;
import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.StringCodec;

// 原生与Flutter蓝牙交互通道类
public class BleChannel extends BaseChannel {
    private static final String TAG = BleChannel.class.getSimpleName();

    private final String startScanFuncName = "ble_startScan"; // 开始扫描
    private final String stopScanFuncName = "ble_stopScan"; // 结束扫描
    private final String connectFuncName = "ble_connect"; // 连接设备
    private final String disconnectFuncName = "ble_disconnect"; // 断开连接
    private final String discoverServicesFuncName = "ble_discoverServices"; // 发现当前已连接的设备服务
    private final String notificationFuncName = "ble_enableNotification"; // 启用蓝牙通知
    private final String readFuncName = "ble_readCharacteristic"; // 读取蓝牙设备
    private final String writeFuncName = "ble_writeCharacteristic"; // 写入命令
    private final String bleAuthenticateStream = "ble_authenticateStream"; // Libre2鉴权
    private final String bleCheckContactInt = "ble_checkContactInt"; // Libre2验证鉴权结果
    private final String bleParseGluData = "ble_parseGluData"; // Libre2解析血糖
    private final String bleCorrectGluData = "ble_correctGluData"; // Eaglenos修正血糖值
    private final String bleRequestMtu = "ble_requestMtu"; //request mtu
    private final String releaseFuncName = "releaseBle"; // 释放蓝牙资源
    private final String isConnecting = "isConnecting"; // 蓝牙是否正在连接中
    private final String isConnected = "isConnected"; // 蓝牙是否正在连接中
    private final String isScanning = "isScanning"; // 蓝牙是否正在扫描

    private MethodChannel.Result methodResult;
    private BinaryMessenger binaryMessenger;

    public BleChannel(BinaryMessenger binaryMessenger, Context applicationContext) {
        super(binaryMessenger, "ble_communication");
        this.binaryMessenger = binaryMessenger;
    }

    @Override
    public void onMethodCall(MethodCall call, MethodChannel.Result result) {
        methodResult = result;
        if (!Objects.equals(call.method, isConnecting) && !Objects.equals(call.method, isConnected)) {
            LogUtils.getInstance().log(TAG, "onMethodCall=>" + call.method);
        } else {
            Log.e(TAG, "onMethodCall=>" + call.method);
        }

        switch (call.method) {
            case startScanFuncName:
                startScanDevice();
                result.success(null); // 扫描启动是异步的，立即回告 Flutter 请求已受理
                break;
            case stopScanFuncName:
                stopScanDevice();
                result.success(null); // 扫描停止是同步的，立即回告 Flutter 完成
                break;
            case connectFuncName:
                Map<String, String> params = (Map<String, String>) call.arguments;
                String bluetoothName = params.get("bluetoothName");
                String macAddress = params.get("macAddress");
                connectDevice(bluetoothName, macAddress);
                break;
            case disconnectFuncName:
                Map<String, String> disconnectParams = (Map<String, String>) call.arguments;
                String name = disconnectParams.get("bluetoothName");
                String address = disconnectParams.get("macAddress");
                disConnectDevice(name, address);
                break;
            case discoverServicesFuncName:
                Map<String, String> discoverParams = (Map<String, String>) call.arguments;
                String discoverName = discoverParams.get("bluetoothName");
                String discoverAddress = discoverParams.get("macAddress");
                discoverServices(discoverName, discoverAddress);
                break;
            case notificationFuncName:
                Map<String, Object> notificationParams = (Map<String, Object>) call.arguments;
                String notificationName = (String) notificationParams.get("bluetoothName");
                String serviceUUID = (String) notificationParams.get("serviceUUID");
                String characteristicUUID = (String) notificationParams.get("characteristicUUID");
                String descriptorUUID = (String) notificationParams.get("descriptorUUID");
                int property = (int) notificationParams.get("property");
                boolean enable = (boolean) notificationParams.get("enable");
                enableNotification(notificationName, serviceUUID,characteristicUUID,descriptorUUID,property == 1,enable);
                break;
            case readFuncName:
                Map<String, Object> readParams = (Map<String, Object>) call.arguments;
                String readName = (String) readParams.get("bluetoothName");
                String readServiceUUID = (String) readParams.get("serviceUUID");
                String readCharacteristicUUID = (String) readParams.get("characteristicUUID");
                readCharacteristic(readName, readServiceUUID,readCharacteristicUUID);
                break;
            case writeFuncName:
                Map<String, Object> writeParams = (Map<String, Object>) call.arguments;
                String writeName = (String) writeParams.get("bluetoothName");
                String writeServiceUUID = (String) writeParams.get("serviceUUID");
                String writeCharacteristicUUID = (String) writeParams.get("characteristicUUID");
                String commandHex = (String) writeParams.get("command");
                writeCharacteristic(writeName, writeServiceUUID,writeCharacteristicUUID,commandHex);
                break;
            case bleAuthenticateStream:
                Map<String, Object> authParams = (Map<String, Object>) call.arguments;
                String authBleName = (String) authParams.get("bluetoothName");
                String value = (String) authParams.get("value");
                String tagId = (String) authParams.get("tagId");
                String sensorAuthKey = (String) authParams.get("sensorAuthKey");
                Integer contactInt = (Integer) authParams.get("contactInt");
                authenticateStream(authBleName,value,tagId,sensorAuthKey,contactInt);
                break;
            case bleCheckContactInt:
                Map<String, Object> contactParams = (Map<String, Object>) call.arguments;
                String deviceName = (String) contactParams.get("bluetoothName");
                String valueData = (String) contactParams.get("value");
                Integer contact = (Integer) contactParams.get("contactInt");
                checkContactInt(deviceName,valueData,contact);
                break;
            case bleParseGluData:
                Map<String, Object> gluParams = (Map<String, Object>) call.arguments;
                String bleName = (String) gluParams.get("bluetoothName");
                String gluData = (String) gluParams.get("value");
                Integer tovalue = (Integer) gluParams.get("contactInt");
                Integer sensorType = (Integer) gluParams.get("sensorType");
                String calibration = (String) gluParams.get("calibration");
                Integer activeTimeSeconds = (Integer) gluParams.get("activeTimeSeconds");
                Double lastMeasureValue = (Double) gluParams.get("lastMeasureValue");
                CalibrationInfo calibrationInfo = null;
                if(!TextUtils.isEmpty(calibration)) {
                    try {
                        Gson gson = new Gson();
                        calibrationInfo = gson.fromJson(calibration,CalibrationInfo.class);
                    } catch (JsonSyntaxException e) {
                        LogUtils.getInstance().log(TAG, "calibrationInfo  ex = " + e.getMessage());
                    }
                }
                parseGluData(bleName,gluData,tovalue,calibrationInfo,sensorType,activeTimeSeconds,lastMeasureValue);
                break;
            case bleRequestMtu:
                Map<String, Object> mtuParams = (Map<String, Object>) call.arguments;
                String mtuName = (String)mtuParams.get("bluetoothName");
                String mtuAddress = (String)mtuParams.get("macAddress");
                Integer mtu = (Integer) mtuParams.get("mtu");
                bleRequestMtu(mtuName, mtuAddress,mtu);
                break;
            case bleCorrectGluData:
                Map<String, Object> correctParams = (Map<String, Object>) call.arguments;
                String correctName = (String) correctParams.get("bluetoothName");
                // originalValues: List<Map>，每项: { originalValue: number, timeOffset: number }
                List<?> originalValuesList = (List<?>) correctParams.get("originalValues");
                double[] originalArray = new double[originalValuesList.size()];
                for (int i = 0; i < originalValuesList.size(); i++) {
                    Object item = originalValuesList.get(i);
                    Map<?, ?> itemMap = (Map<?, ?>) item;
                    Object v = itemMap.get("originalValue");
                    originalArray[i] = ((Number) v).doubleValue();
                }

                // prevOriginalValues: List<double>（Flutter 内部一般为 List<double?>，methodChannel 后会是 Number 列表）
                List<?> prevOriginalValuesList = (List<?>) correctParams.get("prevOriginalValues");
                double[] prevOriginalArray = new double[prevOriginalValuesList.size()];
                for (int i = 0; i < prevOriginalValuesList.size(); i++) {
                    prevOriginalArray[i] = ((Number) prevOriginalValuesList.get(i)).doubleValue();
                }

                Double prevGlucoseVal = (Double) correctParams.get("prevGlucoseVal");
                Double mK2 = (Double) correctParams.get("mK2");
                Integer preIndex = (Integer) correctParams.get("preIndex");
                String addition = (String) correctParams.get("addition");

                correctGluCose(correctName, originalArray, prevOriginalArray, prevGlucoseVal, mK2, preIndex, addition);
                break;
            case releaseFuncName:
                Map<String, String> releaseParams = (Map<String, String>) call.arguments;
                String releaseName = releaseParams.get("bluetoothName");
                String releaseAddress = releaseParams.get("macAddress");
                releaseBle(releaseName, releaseAddress);
                break;
            case isConnecting:
                Map<String, String> connectingParams = (Map<String, String>) call.arguments;
                String connectingName = connectingParams.get("bluetoothName");
                String connectingAddress = connectingParams.get("macAddress");
                boolean isConnecting = bleIsConnecting(connectingName, connectingAddress);
                Map<String, Object> dataMap = new HashMap<>();
                dataMap.put("bluetoothName",connectingName);
                dataMap.put("macAddress",connectingAddress);
                dataMap.put("connecting",isConnecting ? 1 : 0);
                Gson gson = new GsonBuilder().disableHtmlEscaping().create();
                Map<String, Object> map = new HashMap<>();
                map.put("data", gson.toJson(dataMap));
                String sendData = gson.toJson(map);
                result.success(sendData);
                break;
            case isConnected:
                Map<String, String> connectedParams = (Map<String, String>) call.arguments;
                String connectedName = connectedParams.get("bluetoothName");
                String connectedAddress = connectedParams.get("macAddress");
                boolean isConnected = bleIsConnected(connectedName, connectedAddress);
                Map<String, Object> connectedDataMap = new HashMap<>();
                connectedDataMap.put("bluetoothName",connectedName);
                connectedDataMap.put("macAddress",connectedAddress);
                connectedDataMap.put("connected",isConnected ? 1 : 0);
                Gson connectedGson = new GsonBuilder().disableHtmlEscaping().create();
                Map<String, Object> connectedMap = new HashMap<>();
                connectedMap.put("data", connectedGson.toJson(connectedDataMap));
                String connectedData = connectedGson.toJson(connectedMap);
                result.success(connectedData);
                break;
            case isScanning:
                Map<String, String> scanningParams = (Map<String, String>) call.arguments;
                boolean isScanning = bleIsScanning();
                Map<String, Object> scanningDataMap = new HashMap<>();
                scanningDataMap.put("scanning",isScanning ? 1: 0);
                Gson scanningGson = new GsonBuilder().disableHtmlEscaping().create();
                Map<String, Object> scanningMap = new HashMap<>();
                scanningMap.put("data", scanningGson.toJson(scanningDataMap));
                String scanningData = scanningGson.toJson(scanningMap);
                result.success(scanningData);
                break;
            default:
                break;
        }
    }

    //扫描设备
    private void startScanDevice() {
        BluetoothManager.getInstance().startBleScan();
    }

    //停止扫描
    private void stopScanDevice() {
        BluetoothManager.getInstance().stopBleScan();
    }

    //连接蓝牙
    private void connectDevice(String bluetoothName, String macAddress) {
        BluetoothManager.getInstance().connectBle(bluetoothName, macAddress);
    }

    //断开连接
    private void disConnectDevice(String bluetoothName, String macAddress) {
        BluetoothManager.getInstance().disconnectBle(bluetoothName);
    }

    //发现蓝牙设备服务
    private void discoverServices(String bluetoothName, String macAddress) {
        BluetoothManager.getInstance().discoverServices(bluetoothName);
    }

    //启用蓝牙通知
    private void enableNotification(String bluetoothName, String serviceUuid, String characteristicUuid,
                                    String descriptorUuid, boolean enable, boolean isNotify) {
        BluetoothManager.getInstance().enableNotification(bluetoothName,serviceUuid,characteristicUuid, descriptorUuid, enable, isNotify);
    }

    //蓝牙读取命令
    private void readCharacteristic(String bluetoothName, String serviceUuid, String characteristicUuid) {
        BluetoothManager.getInstance().readCharacteristic(bluetoothName,serviceUuid,characteristicUuid);
    }

    //蓝牙写入命令
    private void writeCharacteristic(String bluetoothName, String serviceUuid, String characteristicUuid, String commandHex) {
        BluetoothManager.getInstance().writeCharacteristic(bluetoothName,serviceUuid,characteristicUuid,commandHex);
    }

    //Libre2鉴权
    private void authenticateStream(String bluetoothName, String dataHex, String tagId, String sensorAuthKey, int contactInt) {
        BluetoothManager.getInstance().authenticateStream(bluetoothName,dataHex,tagId,sensorAuthKey,contactInt);
    }

    //Libre2验证鉴权结果
    private void checkContactInt(String bluetoothName, String dataHex, int contactInt) {
        BluetoothManager.getInstance().checkContactInt(bluetoothName,dataHex,contactInt);
    }

    //Libre2解析结果
    private void parseGluData(String bluetoothName, String dataHex, Integer contactInt, CalibrationInfo calibrationInfo, Integer sensorType, Integer activeTimeSeconds, double lastMeasureValue) {
        BluetoothManager.getInstance().parseGluData(bluetoothName,dataHex,contactInt,calibrationInfo,sensorType,activeTimeSeconds,lastMeasureValue);
    }

    private void bleRequestMtu(String bluetoothName, String macAddress, int mtu) {
        BluetoothManager.getInstance().bleRequestMtu(bluetoothName,macAddress,mtu);
    }

    //修正血糖数据
    private void correctGluCose(String bluetoothName, double[] originalValues,double[] prevOriginalValues,double prevGlucoseVal,double mK2,int preIndex,String addition) {
        BluetoothManager.getInstance().correctGluCose(bluetoothName,originalValues,prevOriginalValues,prevGlucoseVal,mK2,preIndex,addition);
    }

    //释放蓝牙资源
    private void releaseBle(String bluetoothName, String macAddress) {
        BluetoothManager.getInstance().releaseBle(bluetoothName,macAddress);
    }

    //蓝牙设备是否正在连接
    private boolean bleIsConnecting(String bluetoothName, String macAddress) {
        return BluetoothManager.getInstance().isConnecting(bluetoothName, macAddress);
    }

    //蓝牙设备是否已连接
    private boolean bleIsConnected(String bluetoothName, String macAddress) {
        return  BluetoothManager.getInstance().isConnected(bluetoothName, macAddress);
    }

    //蓝牙设备是否正在扫描
    private boolean bleIsScanning() {
//        return  BluetoothManager.getInstance().isBleScanning();
        return  false;
    }

    // 发送异步结果给flutter
    public void send(String msg) {
        BasicMessageChannel basicMessageChannel = new BasicMessageChannel(
                binaryMessenger, "ble_response_data", StringCodec.INSTANCE);
        basicMessageChannel.send(msg);
    }

    // 发送同步结果给flutter
    public void result(String msg) {
        try {
            if (methodResult != null) {
                methodResult.success(msg);
            }
        } catch (Exception e) {
            Log.e(TAG, "methodResult error = " + e);
        }
    }
}
