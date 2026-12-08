package com.hesi.care.ble.base;

import android.Manifest;
import android.annotation.SuppressLint;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothGattCharacteristic;
import android.bluetooth.BluetoothGattDescriptor;
import android.bluetooth.BluetoothGattService;
import android.bluetooth.le.BluetoothLeScanner;
import android.bluetooth.le.ScanCallback;
import android.bluetooth.le.ScanResult;
import android.bluetooth.le.ScanSettings;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageManager;
import android.os.Bundle;
import android.os.Handler;
import android.os.Message;
import android.text.TextUtils;
import android.util.SparseArray;

import androidx.annotation.NonNull;
import androidx.annotation.RequiresPermission;

import com.google.gson.Gson;
import com.google.gson.GsonBuilder;
import com.hesi.care.ble.BleChannel;
import com.hesi.care.ble.pump.PumpScanListener;
import com.hesi.care.logcat.LogUtils;
import com.hesi.care.utils.ByteUtil;
import com.hs.librex.CalibrationInfo;
import com.imedpower.gplus.customer.libre.GlucoseValue;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.regex.Pattern;
import java.util.concurrent.CopyOnWriteArrayList;

public class BluetoothManager {
    private static final String TAG = "BluetoothManager";

    private enum ActiveScanKind {
        NONE,
        LEGACY,
        PUMP
    }

    private Context mContext;
    private static BleChannel mBleChannel;

    public static final int SEND_MSG = 1;
    public static final int RESULT_MSG = 2;
    private MainHandler mMainHandler;

    private BluetoothAdapter mBluetoothAdapter;
    private BluetoothLeScanner mBleScanner;
    private ActiveScanKind mActiveScanKind = ActiveScanKind.NONE;
    private boolean mIsScanning;
    private final CopyOnWriteArrayList<PumpScanListener> mPumpScanListeners = new CopyOnWriteArrayList<>();

    private final List<DeviceAdapter> mBleDeviceAdapters = new ArrayList<>();

    private final BroadcastReceiver mBluetoothReceiver = new BroadcastReceiver() {
        @SuppressLint("MissingPermission")
        @Override
        public void onReceive(Context context, Intent intent) {
            String action = intent.getAction();
            if (BluetoothAdapter.ACTION_STATE_CHANGED.equals(action)) {
                int state = intent.getIntExtra(BluetoothAdapter.EXTRA_STATE, -1);
                processBluetoothStateChange(state);
            } else if (BluetoothDevice.ACTION_PAIRING_REQUEST.equals(action)) {
                LogUtils.getInstance().log(TAG, "receive pairing request");
            } else if (BluetoothDevice.ACTION_FOUND.equals(action)) {
                BluetoothDevice device = intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE);
                //设备信息为空或无名称的不处理
                if (device == null || device.getName() == null) {
                    return;
                }
            }
        }
    };

    private final ScanCallback mBleScanCallback = new ScanCallback() {

        @SuppressLint("MissingPermission")
        @Override
        public void onScanResult(int callbackType, ScanResult result) {
            if (result == null || result.getDevice() == null) {
                return;
            }
            if (mActiveScanKind == ActiveScanKind.PUMP) {
                for (PumpScanListener listener : mPumpScanListeners) {
                    listener.onPumpScanResult(result);
                }
                return;
            }
            if (mActiveScanKind != ActiveScanKind.LEGACY) {
                return;
            }
            if (TextUtils.isEmpty(result.getDevice().getName())) {
                return;
            }

            //发送扫描的蓝牙信息
            notifyBleScanResult(result);
        }

        @Override
        public void onScanFailed(int errorCode) {
            ActiveScanKind failedKind = mActiveScanKind;
            LogUtils.getInstance().log(TAG, "scan failed: " + errorCode + ", kind=" + failedKind);
            mIsScanning = false;
            mActiveScanKind = ActiveScanKind.NONE;
            if (failedKind == ActiveScanKind.PUMP) {
                for (PumpScanListener listener : mPumpScanListeners) {
                    listener.onPumpScanFailed(errorCode);
                }
            }
        }
    };

    private static class MainHandler extends Handler {
        @Override
        public void handleMessage(@NonNull Message msg) {
            Bundle bundle = msg.getData();
            if (msg.what == SEND_MSG) {
                if (bundle != null) {
                    try {
                        String sendData = (String) bundle.getSerializable("sendData");
                        if (sendData != null) {
                            mBleChannel.send(sendData);
                        }
                    } catch (ClassCastException e) {
                        LogUtils.getInstance().log(TAG, "Failed basicMessage channel ex" + e);
                    }
                }
            } else if(msg.what == RESULT_MSG) {
                if (bundle != null) {
                    try {
                        String sendData = (String) bundle.getSerializable("sendData");
                        if (sendData != null) {
                            mBleChannel.result(sendData);
                        }
                    } catch (ClassCastException e) {
                        LogUtils.getInstance().log(TAG, "Failed method channel ex" + e);
                    }
                }
            }
        }
    }

    private static class SingletonHolder {
        private final static BluetoothManager instance = new BluetoothManager();
    }

    public BluetoothManager() {
        mBluetoothAdapter = BluetoothAdapter.getDefaultAdapter();
        mBleScanner = mBluetoothAdapter.getBluetoothLeScanner();
    }

    public static BluetoothManager getInstance() {
        return SingletonHolder.instance;
    }

    public void init(Context context, BleChannel bleChannel) {
        mContext = context;
        mBleDeviceAdapters.clear();
        mBleChannel = bleChannel;

        initHandler();
        registerReceiver();
    }

    public Context getContext() {
        return mContext;
    }

    private void initHandler() {
        mMainHandler = new MainHandler();
    }

    private void registerReceiver() {
        IntentFilter filter = new IntentFilter();
        filter.addAction(BluetoothAdapter.ACTION_STATE_CHANGED); //蓝牙状态变化
        filter.addAction(BluetoothDevice.ACTION_PAIRING_REQUEST); //配对请求
        filter.addAction(BluetoothDevice.ACTION_FOUND);//扫描结果
        mContext.registerReceiver(mBluetoothReceiver, filter);
    }

    public void addDeviceAdapter(DeviceAdapter adapter) {
        mBleDeviceAdapters.add(adapter);
    }

    public void clearDeviceAdapter() {
        mBleDeviceAdapters.clear();
    }

    public DeviceAdapter getSupportedDeviceAdapter(String deviceName) {
        if (TextUtils.isEmpty(deviceName)) {
            return null;
        }

        if (mBleDeviceAdapters.isEmpty()) {
            return null;
        }

        for (DeviceAdapter adapter : mBleDeviceAdapters) {
            String[] nameRegexList = adapter.supportedNameRegex();
            if (nameRegexList != null) {
                for (String nameRegExp : nameRegexList) {
                    if (Pattern.matches(nameRegExp, deviceName)) {
                        return adapter;
                    }
                }
            }
        }
        return null;
    }

    public boolean isSupportBle() {
        return mContext.getPackageManager().hasSystemFeature(PackageManager.FEATURE_BLUETOOTH_LE);
    }

    public void registerPumpScanListener(PumpScanListener listener) {
        if (listener != null && !mPumpScanListeners.contains(listener)) {
            mPumpScanListeners.add(listener);
        }
    }

    public void unregisterPumpScanListener(PumpScanListener listener) {
        if (listener != null) {
            mPumpScanListeners.remove(listener);
        }
    }

    @SuppressLint("MissingPermission")
    private void refreshScanner() {
        if (mBluetoothAdapter == null) {
            mBluetoothAdapter = BluetoothAdapter.getDefaultAdapter();
        }
        if (mBluetoothAdapter != null) {
            mBleScanner = mBluetoothAdapter.getBluetoothLeScanner();
        }
    }

    @SuppressLint("MissingPermission")
    private void stopScannerSilently() {
        ActiveScanKind previousKind = mActiveScanKind;
        refreshScanner();
        if (mBleScanner != null) {
            try {
                // 无论 mIsScanning 标志是否同步，都尝试释放扫描槽位，避免 status=128 / scan failed: 2
                mBleScanner.stopScan(mBleScanCallback);
            } catch (Exception e) {
                LogUtils.getInstance().log(TAG, "stop scan fail: " + e.getLocalizedMessage());
            }
        }
        mIsScanning = false;
        mActiveScanKind = ActiveScanKind.NONE;
        if (previousKind == ActiveScanKind.PUMP) {
            for (PumpScanListener listener : mPumpScanListeners) {
                listener.onPumpScanStopped();
            }
        }
    }

    private static final long SCAN_RESTART_DELAY_MS = 300;

    private void cancelPendingScanStarts() {
        if (mMainHandler != null) {
            mMainHandler.removeCallbacks(mStartLegacyScanRunnable);
            mMainHandler.removeCallbacks(mStartPumpScanRunnable);
        }
    }

    @SuppressLint("MissingPermission")
    public void startBleScan() {
        refreshScanner();
        if (mBleScanner == null) {
            LogUtils.getInstance().log(TAG, "start ble scan: scanner null");
            return;
        }
        if (mMainHandler == null) {
            initHandler();
        }
        cancelPendingScanStarts();
        if (mActiveScanKind == ActiveScanKind.LEGACY && mIsScanning) {
            LogUtils.getInstance().log(TAG, "start ble scan: already scanning");
            return;
        }
        if (mIsScanning) {
            // 从其他模式（PUMP）切换到 LEGACY：stop → 延迟 start
            LogUtils.getInstance().log(TAG, "start ble scan: switching mode, scheduled");
            stopScannerSilently();
            mMainHandler.postDelayed(mStartLegacyScanRunnable, SCAN_RESTART_DELAY_MS);
        } else {
            // 无活跃扫描，直接 start，不经过 stop
            LogUtils.getInstance().log(TAG, "start ble scan: direct start");
            mStartLegacyScanRunnable.run();
        }
    }

    private final Runnable mStartLegacyScanRunnable = new Runnable() {
        @SuppressLint("MissingPermission")
        @Override
        public void run() {
            refreshScanner();
            if (mBleScanner == null) {
                LogUtils.getInstance().log(TAG, "start ble scan: scanner null");
                return;
            }
            LogUtils.getInstance().log(TAG, "start ble scan");
            ScanSettings scanSettings = new ScanSettings.Builder()
                    .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY)
                    .build();
            mActiveScanKind = ActiveScanKind.LEGACY;
            mIsScanning = true;
            mBleScanner.startScan(null, scanSettings, mBleScanCallback);
        }
    };

    @SuppressLint("MissingPermission")
    public void startPumpScan() {
        refreshScanner();
        if (mBleScanner == null) {
            LogUtils.getInstance().log(TAG, "start pump scan: scanner null");
            return;
        }
        if (mMainHandler == null) {
            initHandler();
        }
        cancelPendingScanStarts();
        if (mActiveScanKind == ActiveScanKind.PUMP && mIsScanning) {
            LogUtils.getInstance().log(TAG, "start pump scan: already scanning");
            return;
        }
        if (mIsScanning) {
            // 从 LEGACY 切换到 PUMP：stop → 延迟 start
            LogUtils.getInstance().log(TAG, "start pump scan: switching mode, scheduled");
            stopScannerSilently();
            mMainHandler.postDelayed(mStartPumpScanRunnable, SCAN_RESTART_DELAY_MS);
        } else {
            LogUtils.getInstance().log(TAG, "start pump scan: direct start");
            mStartPumpScanRunnable.run();
        }
    }

    private final Runnable mStartPumpScanRunnable = new Runnable() {
        @SuppressLint("MissingPermission")
        @Override
        public void run() {
            refreshScanner();
            if (mBleScanner == null) {
                LogUtils.getInstance().log(TAG, "start pump scan: scanner null");
                return;
            }
            LogUtils.getInstance().log(TAG, "start pump scan");
            ScanSettings scanSettings = new ScanSettings.Builder()
                    .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY)
                    .build();
            mActiveScanKind = ActiveScanKind.PUMP;
            mIsScanning = true;
            mBleScanner.startScan(null, scanSettings, mBleScanCallback);
        }
    };

    @SuppressLint("MissingPermission")
    public void stopBleScan() {
        cancelPendingScanStarts();
        if (mActiveScanKind == ActiveScanKind.LEGACY && mIsScanning) {
            LogUtils.getInstance().log(TAG, "stop ble scan");
            stopScannerSilently();
        }
    }

    @SuppressLint("MissingPermission")
    public void stopPumpScan() {
        cancelPendingScanStarts();
        if (mActiveScanKind == ActiveScanKind.PUMP && mIsScanning) {
            LogUtils.getInstance().log(TAG, "stop pump scan");
            stopScannerSilently();
        }
    }

    //发送ble蓝牙扫描结果给Flutter
    @SuppressLint("MissingPermission")
    private void notifyBleScanResult(ScanResult scanResult) {
        try{
            Gson gson = new GsonBuilder().disableHtmlEscaping().create();
            Map<String, Object> map = new HashMap<>();

            map.put("status","Success");
            map.put("message","扫描蓝牙设备结果");
            map.put("method","deviceScanResult");

            String deviceName = scanResult.getDevice().getName();
            if(deviceName.startsWith("Eaglenos CGM")) {
                String[] parts = deviceName.split(" ");
                String sn = parts[parts.length - 1];
                if (parts.length > 1 && sn.length() == 8) {
                    deviceName = scanResult.getDevice().getName();
                } else {
                    String manufacturerData = "";
                    if (scanResult.getScanRecord() != null) {
                        SparseArray<byte[]> manufacturerDataMap = scanResult.getScanRecord().getManufacturerSpecificData();
                        if (manufacturerDataMap != null && manufacturerDataMap.size() == 1) {
                            int manufacturerId = manufacturerDataMap.keyAt(0);
                            byte[] manufacturerDataArray = (byte[])manufacturerDataMap.valueAt(0);
                            if (manufacturerDataArray != null) {
                                String dataString = new String(manufacturerDataArray, StandardCharsets.UTF_8);
                                manufacturerData = dataString;
                                deviceName = "Eaglenos CGM " + manufacturerData;
                            }
                        }
                    }
                }
            }

            Map<String, Object> dataMap = new HashMap<>();
            dataMap.put("bluetoothName",deviceName);
            dataMap.put("macAddress",scanResult.getDevice().getAddress());
            dataMap.put("rssi",scanResult.getRssi());

            map.put("data", gson.toJson(dataMap));

            String sendData = gson.toJson(map);

            Message msg = Message.obtain();
            msg.what = SEND_MSG;
            Bundle bundle = new Bundle();
            bundle.putSerializable("sendData", sendData);
            msg.setData(bundle);
            if (mMainHandler != null) {
                mMainHandler.sendMessage(msg);
            }
        } catch (Exception e) {
            LogUtils.getInstance().log(TAG, "notifyBleScanResult ex = " + e.getMessage());
        }
    }

    //连接蓝牙设备
    public void connectBle(String name, String address) {
        DeviceAdapter adapter = getSupportedDeviceAdapter(name);
        if (adapter == null) {
            LogUtils.getInstance().log(TAG, "connect ble: no adapter match " + name);
            return;
        }

        LogUtils.getInstance().log(TAG, "connect ble " + name + "(" + address + ")");
        adapter.connect(mBluetoothAdapter.getRemoteDevice(address.toUpperCase()), true);
    }

    //断开蓝牙连接
    public void disconnectBle(String name) {
        DeviceAdapter adapter = getSupportedDeviceAdapter(name);
        if (adapter == null) {
            LogUtils.getInstance().log(TAG, "disconnect ble: no adapter match " + name);
            return;
        }

        try {
            LogUtils.getInstance().log(TAG, "disconnect ble " + name);
            adapter.disconnect();
        } catch (NullPointerException e) {
            LogUtils.getInstance().log(TAG, "disconnect ble fail:" + e.getMessage());
        }
    }

    @SuppressLint("MissingPermission")
    public void connectionStateChange(BluetoothDevice device, BleDeviceState state, int status, int newState) {
        try{
            Gson gson = new GsonBuilder().disableHtmlEscaping().create();
            Map<String, Object> map = new HashMap<>();
            map.put("status","Success");
            map.put("message","蓝牙状态信息");
            map.put("method","connectionStateChange");

            Map<String, Object> dataMap = new HashMap<>();
            dataMap.put("bluetoothName",device.getName());
            dataMap.put("macAddress",device.getAddress());
            dataMap.put("state",newState);
            dataMap.put("gattStatus", status);

            map.put("data", gson.toJson(dataMap));

            String sendData = gson.toJson(map);
            Message msg = Message.obtain();
            msg.what = SEND_MSG;
            Bundle bundle = new Bundle();
            bundle.putSerializable("sendData", sendData);
            msg.setData(bundle);

            if (mMainHandler != null) {
                mMainHandler.sendMessage(msg);
            }
        } catch (Exception e) {
            LogUtils.getInstance().log(TAG, "connectionStateChange ex = " + e.getMessage());
        }
    }

    //当前蓝牙设备是否在连接
    public boolean isConnecting(String deviceName, String macAddress) {
        DeviceAdapter adapter = getSupportedDeviceAdapter(deviceName);
        boolean isConnecting = false;
        if (adapter == null) {
            LogUtils.getInstance().log(TAG, "check connecting: no adapter match " + deviceName);
        } else {
            try {
                isConnecting = adapter.isConnecting();
            } catch (NullPointerException e) {
                LogUtils.getInstance().log(TAG, "check connecting deviceName = " + deviceName + ", fail:" + e.getMessage());
            }
        }
        return isConnecting;
    }

    //当前蓝牙设备是否已连接
    public boolean isConnected(String deviceName, String macAddress) {
        DeviceAdapter adapter = getSupportedDeviceAdapter(deviceName);
        boolean isConnected = false;
        if (adapter == null) {
            LogUtils.getInstance().log(TAG, "check connected: no adapter match " + deviceName);
        } else {
            try {
                isConnected = adapter.isConnected();
            } catch (NullPointerException e) {
                LogUtils.getInstance().log(TAG, "check connected deviceName = " + deviceName + ", fail:" + e.getMessage());
            }
        }
        return  isConnected;
    }

    //发现当前已连接设备的服务
    public void discoverServices(String name) {
        DeviceAdapter adapter = getSupportedDeviceAdapter(name);
        if (adapter == null) {
            LogUtils.getInstance().log(TAG, "discoverServices ble: no adapter match " + name);
            return;
        }

        try {
            LogUtils.getInstance().log(TAG, "discoverServices ble " + name);
            adapter.discoverServices();
        } catch (NullPointerException e) {
            LogUtils.getInstance().log(TAG, "discoverServices ble fail:" + e.getMessage());
        }
    }

    //发送已发现的蓝牙设备服务给Flutter
    public void sendDiscoveredServices(List<BluetoothGattService> servicesList) {
        try{
            Gson gson = new GsonBuilder().disableHtmlEscaping().create();
            Map<String, Object> map = new HashMap<>();
            map.put("status","Success");
            map.put("message","获取信息成功");
            map.put("method","discoverServicesResult");
            List<Map<String, Object>> mapList = new ArrayList<>();
            for (BluetoothGattService service : servicesList) {
                for (BluetoothGattCharacteristic characteristic : service.getCharacteristics()) {
                    Map<String, Object> dataMap = new HashMap<>();
                    dataMap.put("serviceUUID",service.getUuid().toString());
                    dataMap.put("characteristicUUID",characteristic.getUuid().toString());

                    Map<String, Boolean> propertyMap = new HashMap<>();
                    propertyMap.put("readable", (characteristic.getProperties()&BluetoothGattCharacteristic.PROPERTY_READ) != 0);
                    propertyMap.put("writeable",(characteristic.getProperties() & BluetoothGattCharacteristic.PROPERTY_WRITE) != 0);
                    propertyMap.put("writeWithoutResponse",(characteristic.getProperties() & BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE) != 0);
                    propertyMap.put("notifiable",(characteristic.getProperties() & BluetoothGattCharacteristic.PROPERTY_NOTIFY) != 0);
                    propertyMap.put("indicatable",(characteristic.getProperties() & BluetoothGattCharacteristic.PROPERTY_INDICATE) != 0);
                    dataMap.put("property",propertyMap);
                    mapList.add(dataMap);
                }
            }
            map.put("data", gson.toJson(mapList));
            String sendData = gson.toJson(map);

            Message msg = Message.obtain();
            msg.what = SEND_MSG;
            Bundle bundle = new Bundle();
            bundle.putSerializable("sendData", sendData);
            msg.setData(bundle);

            if (mMainHandler != null) {
                mMainHandler.sendMessage(msg);
            }
        } catch (Exception e) {
            LogUtils.getInstance().log(TAG, "sendDiscoveredServices ex = " + e.getMessage());
        }
    }

    //启用服务
    public void enableNotification(String name, String serviceUuid, String characteristicUuid,
                                   String descriptorUuid, boolean enable, boolean isNotify) {
        DeviceAdapter adapter = getSupportedDeviceAdapter(name);
        if (adapter == null) {
            LogUtils.getInstance().log(TAG, "enableNotification ble: no adapter match " + name);
            return;
        }

        try {
            LogUtils.getInstance().log(TAG, "enableNotification ble " + name);
            adapter.enableNotification(UUID.fromString(characteristicUuid), UUID.fromString(descriptorUuid), enable, isNotify);
        } catch (NullPointerException e) {
            LogUtils.getInstance().log(TAG, "enableNotification ble fail:" + e.getMessage());
        }
    }

    //描述写入结果
    public void sendDescriptorWriteResult(BluetoothGattDescriptor descriptor, int status) {
        try{
            Gson gson = new GsonBuilder().disableHtmlEscaping().create();
            Map<String, Object> map = new HashMap<>();
            map.put("status","Success");
            map.put("message","描述符写入结果");
            map.put("method","descriptorWriteResult");

            Map<String, Object> dataMap = new HashMap<>();
            dataMap.put("characteristicUUID",descriptor.getCharacteristic().getUuid().toString());
            dataMap.put("state",status);

            map.put("data", gson.toJson(dataMap));

            String sendData = gson.toJson(map);
            Message msg = Message.obtain();
            msg.what = SEND_MSG;
            Bundle bundle = new Bundle();
            bundle.putSerializable("sendData", sendData);
            msg.setData(bundle);

            if (mMainHandler != null) {
                mMainHandler.sendMessage(msg);
            }
        } catch (Exception e) {
            LogUtils.getInstance().log(TAG, "sendDescriptorWriteResult ex = " + e.getMessage());
        }
    }

    //读取
    public void readCharacteristic(String name,String serviceUuid,String characteristicUuid) {
        DeviceAdapter adapter = getSupportedDeviceAdapter(name);
        if (adapter == null) {
            LogUtils.getInstance().log(TAG, "readCharacteristic ble: no adapter match " + name);
            return;
        }

        try {
            LogUtils.getInstance().log(TAG, "readCharacteristic ble " + name);
            adapter.readCharacteristic(UUID.fromString(serviceUuid), UUID.fromString(characteristicUuid));
        } catch (NullPointerException e) {
            LogUtils.getInstance().log(TAG, "readCharacteristic ble fail:" + e.getMessage());
        }
    }

    //写入
    public void writeCharacteristic(String name,String serviceUuid,String characteristicUuid,String commandHex) {
        DeviceAdapter adapter = getSupportedDeviceAdapter(name);
        if (adapter == null) {
            LogUtils.getInstance().log(TAG, "writeCharacteristic ble: no adapter match " + name);
            return;
        }

        try {
            byte[] data = ByteUtil.hexStringToBytes(commandHex);
            LogUtils.getInstance().log(TAG, "writeCharacteristic ble " + name + ", commandHex= "+commandHex);
            adapter.writeCharacteristic(UUID.fromString(serviceUuid), UUID.fromString(characteristicUuid),data);
        } catch (NullPointerException e) {
            LogUtils.getInstance().log(TAG, "writeCharacteristic ble fail:" + e.getMessage());
        }
    }

    //将蓝牙数据发送给Flutter
    public void sendBluetoothData(String uuid, String value) {
        try{
            Gson gson = new GsonBuilder().disableHtmlEscaping().create();
            Map<String, Object> map = new HashMap<>();

            map.put("status","Success");
            map.put("message","获取信息成功");
            map.put("method","characteristicChanged");

            Map<String, Object> dataMap = new HashMap<>();
            dataMap.put("characteristicUUID",uuid);
            dataMap.put("value",value);

            map.put("data", gson.toJson(dataMap));

            String sendData = gson.toJson(map);
            Message msg = Message.obtain();
            msg.what = SEND_MSG;
            Bundle bundle = new Bundle();
            bundle.putSerializable("sendData", sendData);
            msg.setData(bundle);

            if (mMainHandler != null) {
                mMainHandler.sendMessage(msg);
            }
        } catch (Exception e) {
            LogUtils.getInstance().log(TAG, "sendBluetoothData ex = " + e.getMessage());
        }
    }

    //Libre2 鉴权
    public void authenticateStream(String name,String data, String tagId, String sensorAuthKey, int contactInt) {
        DeviceAdapter adapter = getSupportedDeviceAdapter(name);
        if (adapter == null) {
            LogUtils.getInstance().log(TAG, "authenticateStream ble: no adapter match " + name);
            return;
        }

        try {
            LogUtils.getInstance().log(TAG, "authenticateStream ble " + name);
            adapter.authenticateStream(data,tagId,sensorAuthKey,contactInt);
        } catch (NullPointerException e) {
            LogUtils.getInstance().log(TAG, "authenticateStream ble fail:" + e.getMessage());
        }
    }

    //发送鉴权结果
    public void sendAuthenticateStreamResult(byte[] bArr3, int contactInt) {
        try{
            Gson gson = new GsonBuilder().disableHtmlEscaping().create();
            Map<String, Object> map = new HashMap<>();
            map.put("status","Success");
            map.put("message","鉴权结果");
            map.put("method","authenticateStreamResult");

            String bArr3Hex = "";
            if(bArr3 != null) {
                bArr3Hex = ByteUtil.bytesToHexString(bArr3);
            }
            Map<String, Object> dataMap = new HashMap<>();
            dataMap.put("bArr3Hex",bArr3Hex);
            dataMap.put("contactInt",contactInt);

            map.put("data", gson.toJson(dataMap));

            String sendData = gson.toJson(map);
            Message msg = Message.obtain();
            msg.what = SEND_MSG;
            Bundle bundle = new Bundle();
            bundle.putSerializable("sendData", sendData);
            msg.setData(bundle);

            if (mMainHandler != null) {
                mMainHandler.sendMessage(msg);
            }
        } catch (Exception e) {
            LogUtils.getInstance().log(TAG, "sendAuthenticateStreamResult ex = " + e.getMessage());
        }
    }

    //Libre2 验证鉴权结果
    public void checkContactInt(String name,String data, int contactInt) {
        DeviceAdapter adapter = getSupportedDeviceAdapter(name);
        if (adapter == null) {
            LogUtils.getInstance().log(TAG, "checkContactInt ble: no adapter match " + name);
            return;
        }

        try {
            LogUtils.getInstance().log(TAG, "checkContactInt ble " + name);
            adapter.checkContactInt(data,contactInt);
        } catch (NullPointerException e) {
            LogUtils.getInstance().log(TAG, "checkContactInt ble fail:" + e.getMessage());
        }
    }

    //返回验证结果
    public void sendCheckContactIntResult(int contactInt) {
        try{
            Gson gson = new GsonBuilder().disableHtmlEscaping().create();
            Map<String, Object> map = new HashMap<>();
            map.put("status","Success");
            map.put("message","验证结果");
            map.put("method","checkContactIntResult");

            Map<String, Object> dataMap = new HashMap<>();
            dataMap.put("contactInt",contactInt);

            map.put("data", gson.toJson(dataMap));

            String sendData = gson.toJson(map);
            Message msg = Message.obtain();
            msg.what = SEND_MSG;
            Bundle bundle = new Bundle();
            bundle.putSerializable("sendData", sendData);
            msg.setData(bundle);

            if (mMainHandler != null) {
                mMainHandler.sendMessage(msg);
            }
        } catch (Exception e) {
            LogUtils.getInstance().log(TAG, "sendCheckContactIntResult ex = " + e.getMessage());
        }
    }

    //Libre2解析血糖结果
    public void parseGluData(String name, String data, int contactInt, CalibrationInfo calibrationInfo,int sensorType,int activeTimeSeconds, double lastMeasureValue) {
        DeviceAdapter adapter = getSupportedDeviceAdapter(name);
        if (adapter == null) {
            LogUtils.getInstance().log(TAG, "parseGluData ble: no adapter match " + name);
            return;
        }

        try {
            LogUtils.getInstance().log(TAG, "parseGluData ble " + name);
            adapter.parseGluData(data,contactInt,calibrationInfo,sensorType,activeTimeSeconds,lastMeasureValue);
        } catch (NullPointerException e) {
            LogUtils.getInstance().log(TAG, "parseGluData ble fail:" + e.getMessage());
        }
    }

    //Libre2返回血糖结果
    public void sendParseGlucoseResult(List<GlucoseValue> glucoseValueList, int sensorType) {
        try{
            Gson gson = new GsonBuilder().disableHtmlEscaping().create();
            Map<String, Object> map = new HashMap<>();
            Map<String, Object> dataMap = new HashMap<>();
            map.put("status", "Success");
            map.put("message", "获取血糖成功");
            map.put("method","parseGlucoseResult");
            dataMap.put("sensorType", sensorType);
            if(glucoseValueList != null && !glucoseValueList.isEmpty()) {
                dataMap.put("sensorTime", glucoseValueList.get(0).wearTimeMinutes);
            }
            dataMap.put("historicGlucose", glucoseValueList);
            map.put("data", gson.toJson(dataMap));

            String sendData = gson.toJson(map);
            Message msg = Message.obtain();
            msg.what = SEND_MSG;
            Bundle bundle = new Bundle();
            bundle.putSerializable("sendData", sendData);
            msg.setData(bundle);

            if (mMainHandler != null) {
                mMainHandler.sendMessage(msg);
            }
        } catch (Exception e) {
            LogUtils.getInstance().log(TAG, "sendParseGlucoseResult ex = " + e.getMessage());
        }
    }

    public void bleRequestMtu(String bluetoothName, String macAddress,int mtu) {
        DeviceAdapter adapter = getSupportedDeviceAdapter(bluetoothName);
        if (adapter == null) {
            LogUtils.getInstance().log(TAG, "bleRequestMtu : no adapter match " + bluetoothName);
            return;
        }
        adapter.bleRequestMtu(mtu);
    }

    @SuppressLint("MissingPermission")
    public void sendMtuChanged(BluetoothDevice device, int mtuValue, int status) {
        try{
            Gson gson = new GsonBuilder().disableHtmlEscaping().create();
            Map<String, Object> map = new HashMap<>();
            if (status == 0) {
                map.put("status","Success");
            } else {
                map.put("status","Fail");
            }
            map.put("message","MTU设置结果");
            map.put("method","onMtuChanged");

            Map<String, Object> dataMap = new HashMap<>();
            dataMap.put("bluetoothName",device.getName());
            dataMap.put("macAddress",device.getAddress());
            dataMap.put("mtu",mtuValue);

            map.put("data", gson.toJson(dataMap));

            String sendData = gson.toJson(map);
            Message msg = Message.obtain();
            msg.what = SEND_MSG;
            Bundle bundle = new Bundle();
            bundle.putSerializable("sendData", sendData);
            msg.setData(bundle);

            if (mMainHandler != null) {
                mMainHandler.sendMessage(msg);
            }
        } catch (Exception e) {
            LogUtils.getInstance().log(TAG, "sendMtuChanged ex = " + e.getMessage());
        }
    }

    //修正血糖数据
    public void correctGluCose(String bluetoothName, double[] originalValues,double[] prevOriginalValues,double prevGlucoseVal,double mK2,int preIndex,String addition) {
        DeviceAdapter adapter = getSupportedDeviceAdapter(bluetoothName);
        if (adapter == null) {
            LogUtils.getInstance().log(TAG, "correctGluCose : no adapter match " + bluetoothName);
            return;
        }
        adapter.correctGluCose(originalValues,prevOriginalValues,prevGlucoseVal,mK2,preIndex,addition);
    }

    //释放资源
    public void releaseBle(String bluetoothName, String macAddress) {
//        mBleScanning.set(false);
        DeviceAdapter adapter = getSupportedDeviceAdapter(bluetoothName);
        if (adapter == null) {
            LogUtils.getInstance().log(TAG, "releaseBle : no adapter match " + bluetoothName);
            return;
        }
        adapter.release();
    }

    @RequiresPermission(Manifest.permission.BLUETOOTH_SCAN)
    private void processBluetoothStateChange(int state) {
        if (BluetoothAdapter.STATE_ON == state) {
            //todo 打开蓝牙：需要重新扫描
            LogUtils.getInstance().log(TAG, "bluetooth change to on");
            mBluetoothAdapter = BluetoothAdapter.getDefaultAdapter();
            mBleScanner = mBluetoothAdapter.getBluetoothLeScanner();

        } else if (BluetoothAdapter.STATE_OFF == state) {
            //todo 关闭蓝牙： 停止扫描，连接断开，界面状态刷新；
            LogUtils.getInstance().log(TAG, "bluetooth change to off");
//            mBleScanning.set(false);
            stopBleScan();

            for (DeviceAdapter adapter : mBleDeviceAdapters) {
                BluetoothDevice connected = adapter.getConnectedDevice();
                if (connected != null) {
                    connectionStateChange(connected, BleDeviceState.STATE_DISCONNECTED, 0, 0);
                }
                adapter.release();
            }
        }
    }

    //将修正后的血糖数据发送给Flutter
    public void returnGlucoseData(double[] result) {
        try{
            Gson gson = new GsonBuilder().disableHtmlEscaping().create();
            Map<String, Object> map = new HashMap<>();

            map.put("status","Success");
            map.put("message","血糖数据修正完成");
            Map<String, Object> dataMap = new HashMap<>();
            dataMap.put("glucoseValue",result);
            map.put("data", gson.toJson(dataMap));

            String sendData = gson.toJson(map);
            Message msg = Message.obtain();
            msg.what = RESULT_MSG;
            Bundle bundle = new Bundle();
            bundle.putSerializable("sendData", sendData);
            msg.setData(bundle);

            if (mMainHandler != null) {
                mMainHandler.sendMessage(msg);
            }
        } catch (Exception e) {
            LogUtils.getInstance().log(TAG, "sendBluetoothData ex = " + e.getMessage());
        }
    }
}
