package com.hesi.care.ble.platform;

import android.Manifest;
import android.annotation.SuppressLint;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.le.ScanCallback;
import android.bluetooth.le.ScanFilter;
import android.bluetooth.le.ScanRecord;
import android.bluetooth.le.ScanResult;
import android.bluetooth.le.ScanSettings;
import android.content.Context;
import android.content.pm.PackageManager;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.os.ParcelUuid;
import android.text.TextUtils;
import android.util.Log;
import android.util.SparseArray;

import androidx.core.content.ContextCompat;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

@SuppressLint("MissingPermission")
public final class BleGattEngine {
    private static final String TAG = "BleGattEngine";

    public interface EventSink {
        void emit(Map<String, Object> event);
    }

    private static volatile BleGattEngine sInstance;

    private Context mAppContext;
    private EventSink mEventSink;
    private BluetoothAdapter mAdapter;
    private boolean mScanning;
    private final Handler mMainHandler = new Handler(Looper.getMainLooper());
    private final Map<String, BleGattSession> mSessions = new HashMap<>();

    private final ScanCallback mScanCallback = new ScanCallback() {
        @Override
        public void onScanResult(int callbackType, ScanResult result) {
            emitScanResult(result);
        }

        @Override
        public void onScanFailed(int errorCode) {
            emitError("scan failed " + errorCode);
        }
    };

    private BleGattEngine() {
    }

    public static BleGattEngine getInstance() {
        if (sInstance == null) {
            synchronized (BleGattEngine.class) {
                if (sInstance == null) {
                    sInstance = new BleGattEngine();
                }
            }
        }
        return sInstance;
    }

    public void init(Context context, EventSink sink) {
        if (context != null) {
            mAppContext = context.getApplicationContext();
        }
        mEventSink = sink;
        mAdapter = BluetoothAdapter.getDefaultAdapter();
    }

    public boolean startScan(List<String> serviceUuids) {
        if (!hasScanPermission()) {
            emitError("missing bluetooth scan permission");
            return false;
        }
        if (mAdapter == null || !mAdapter.isEnabled()) {
            emitError("bluetooth off");
            return false;
        }
        stopScan();
        ScanSettings settings = new ScanSettings.Builder().setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build();
        List<ScanFilter> filters = new ArrayList<>();
        if (serviceUuids != null) {
            for (String uuid : serviceUuids) {
                if (TextUtils.isEmpty(uuid)) {
                    continue;
                }
                filters.add(new ScanFilter.Builder().setServiceUuid(
                        new ParcelUuid(UUID.fromString(BleGattSession.normalizeUuid(uuid)))).build());
            }
        }
        mAdapter.getBluetoothLeScanner().startScan(filters, settings, mScanCallback);
        mScanning = true;
        return true;
    }

    public boolean stopScan() {
        if (!mScanning || mAdapter == null) {
            mScanning = false;
            return true;
        }
        try {
            mAdapter.getBluetoothLeScanner().stopScan(mScanCallback);
        } catch (Exception e) {
            Log.w(TAG, "stopScan", e);
        }
        mScanning = false;
        emitSimple("scanStopped");
        return true;
    }

    public boolean connect(String sessionId, String deviceKind, String mac, String serviceUuid, String notifyUuid,
            String writeUuid) {
        return connect(sessionId, deviceKind, mac, serviceUuid, notifyUuid, writeUuid, true);
    }

    public boolean connect(String sessionId, String deviceKind, String mac, String serviceUuid, String notifyUuid,
            String writeUuid, boolean autoEnableNotify) {
        if (TextUtils.isEmpty(sessionId) || TextUtils.isEmpty(mac)) {
            emitError("sessionId or mac empty");
            return false;
        }
        if (!hasConnectPermission()) {
            emitError("missing bluetooth connect permission");
            return false;
        }
        if (mAdapter == null || !mAdapter.isEnabled()) {
            emitError("bluetooth off");
            return false;
        }
        stopScan();
        disconnect(sessionId);
        BluetoothDevice device = mAdapter.getRemoteDevice(mac.toUpperCase(Locale.US));
        BleGattSession session = new BleGattSession(mAppContext, sessionId, deviceKind);
        session.setPreferredCharacteristics(serviceUuid, notifyUuid, writeUuid);
        session.setAutoEnableNotify(autoEnableNotify);
        session.setListener(new SessionListener(sessionId, deviceKind, mac));
        mSessions.put(sessionId, session);
        session.connect(device);
        return true;
    }

    public boolean disconnect(String sessionId) {
        BleGattSession session = mSessions.remove(sessionId);
        if (session != null) {
            session.setListener(null);
            session.disconnect();
        }
        return true;
    }

    public boolean isSessionReady(String sessionId) {
        BleGattSession session = mSessions.get(sessionId);
        return session != null && session.isReady();
    }

    public boolean requestMtu(String sessionId, int mtu) {
        BleGattSession session = mSessions.get(sessionId);
        if (session == null) {
            return false;
        }
        session.requestMtu(mtu);
        return true;
    }

    public boolean writeCharacteristic(String sessionId, String serviceUuid, String characteristicUuid, String payloadHex,
            String requestId) {
        BleGattSession session = mSessions.get(sessionId);
        if (session == null || !session.isReady()) {
            emitError("session not ready: " + sessionId);
            return false;
        }
        return session.writeCharacteristic(serviceUuid, characteristicUuid, BleHex.hexToBytes(payloadHex), requestId);
    }

    public boolean enableNotify(String sessionId, String serviceUuid, String characteristicUuid) {
        BleGattSession session = mSessions.get(sessionId);
        if (session == null) {
            emitError("session missing: " + sessionId);
            return false;
        }
        return session.enableNotify(serviceUuid, characteristicUuid);
    }

    public boolean readCharacteristic(String sessionId, String serviceUuid, String characteristicUuid) {
        BleGattSession session = mSessions.get(sessionId);
        if (session == null) {
            emitError("session missing: " + sessionId);
            return false;
        }
        return session.readCharacteristic(serviceUuid, characteristicUuid);
    }

    private final class SessionListener implements BleGattSession.Listener {
        private final String mSessionId;
        private final String mDeviceKind;
        private final String mMac;

        SessionListener(String sessionId, String deviceKind, String mac) {
            mSessionId = sessionId;
            mDeviceKind = deviceKind;
            mMac = mac.toUpperCase(Locale.US);
        }

        @Override
        public void onConnectionState(String state) {
            Map<String, Object> event = baseEvent("connectionState");
            event.put("state", state);
            emit(event);
        }

        @Override
        public void onSessionReady() {
            Map<String, Object> event = baseEvent("sessionReady");
            emit(event);
        }

        @Override
        public void onNotifyEnabled(String serviceUuid, String characteristicUuid) {
            Map<String, Object> event = baseEvent("notifyEnabled");
            event.put("serviceUuid", serviceUuid == null ? "" : serviceUuid);
            event.put("characteristicUuid", characteristicUuid == null ? "" : characteristicUuid);
            emit(event);
        }

        @Override
        public void onReadResult(String serviceUuid, String characteristicUuid, byte[] payload) {
            Map<String, Object> event = baseEvent("readResult");
            event.put("serviceUuid", serviceUuid == null ? "" : serviceUuid);
            event.put("characteristicUuid", characteristicUuid == null ? "" : characteristicUuid);
            event.put("payloadHex", BleHex.bytesToHex(payload));
            emit(event);
        }

        @Override
        public void onGattDiscovered() {
            Map<String, Object> event = baseEvent("gattDiscovered");
            emit(event);
        }

        @Override
        public void onMtuChanged(int mtu) {
            Map<String, Object> event = baseEvent("mtuChanged");
            event.put("mtu", mtu);
            emit(event);
        }

        @Override
        public void onNotify(String serviceUuid, String characteristicUuid, byte[] payload) {
            Map<String, Object> event = baseEvent("notify");
            event.put("serviceUuid", serviceUuid);
            event.put("characteristicUuid", characteristicUuid);
            event.put("payloadHex", BleHex.bytesToHex(payload));
            emit(event);
        }

        @Override
        public void onWriteResult(String requestId, boolean success, String message) {
            Map<String, Object> event = baseEvent("writeResult");
            event.put("requestId", requestId == null ? "" : requestId);
            event.put("success", success);
            event.put("message", message == null ? "" : message);
            emit(event);
        }

        @Override
        public void onError(String message) {
            Map<String, Object> event = baseEvent("error");
            event.put("message", message == null ? "" : message);
            emit(event);
        }

        private Map<String, Object> baseEvent(String type) {
            Map<String, Object> event = new HashMap<>();
            event.put("type", type);
            event.put("sessionId", mSessionId);
            event.put("deviceKind", mDeviceKind);
            event.put("mac", mMac);
            return event;
        }
    }

    private void emitScanResult(ScanResult result) {
        if (result == null || result.getDevice() == null) {
            return;
        }
        BluetoothDevice device = result.getDevice();
        String platformName = device.getName() == null ? "" : device.getName();
        String remoteId = device.getAddress() == null ? "" : device.getAddress().toUpperCase(Locale.US);
        Map<String, Object> event = new HashMap<>();
        event.put("type", "scanResult");
        event.put("mac", remoteId);
        event.put("name", platformName);
        event.put("platformName", platformName);
        event.put("remoteId", remoteId);
        event.put("rssi", result.getRssi());
        ScanRecord record = result.getScanRecord();
        String advName = "";
        List<String> serviceUuids = new ArrayList<>();
        Map<String, String> manufacturerData = new HashMap<>();
        if (record != null) {
            if (record.getDeviceName() != null) {
                advName = record.getDeviceName();
            }
            event.put("advertisementHex", BleHex.bytesToHex(record.getBytes()));
            Map<String, String> serviceData = new HashMap<>();
            if (record.getServiceData() != null) {
                for (Map.Entry<ParcelUuid, byte[]> entry : record.getServiceData().entrySet()) {
                    if (entry.getKey() != null) {
                        serviceData.put(entry.getKey().getUuid().toString(), BleHex.bytesToHex(entry.getValue()));
                    }
                }
            }
            event.put("serviceData", serviceData);
            if (record.getServiceUuids() != null) {
                for (ParcelUuid uuid : record.getServiceUuids()) {
                    if (uuid != null) {
                        serviceUuids.add(uuid.getUuid().toString());
                    }
                }
            }
            SparseArray<byte[]> mfg = record.getManufacturerSpecificData();
            if (mfg != null) {
                for (int i = 0; i < mfg.size(); i++) {
                    manufacturerData.put(String.valueOf(mfg.keyAt(i)), BleHex.bytesToHex(mfg.valueAt(i)));
                }
            }
        }
        event.put("advName", advName);
        event.put("serviceUuids", serviceUuids);
        event.put("manufacturerData", manufacturerData);
        emit(event);
    }

    private boolean hasScanPermission() {
        if (mAppContext == null) {
            return false;
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            return ContextCompat.checkSelfPermission(mAppContext, Manifest.permission.BLUETOOTH_SCAN) ==
                    PackageManager.PERMISSION_GRANTED;
        }
        return ContextCompat.checkSelfPermission(mAppContext, Manifest.permission.ACCESS_FINE_LOCATION) ==
                PackageManager.PERMISSION_GRANTED;
    }

    private boolean hasConnectPermission() {
        if (mAppContext == null) {
            return false;
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            return ContextCompat.checkSelfPermission(mAppContext, Manifest.permission.BLUETOOTH_CONNECT) ==
                    PackageManager.PERMISSION_GRANTED;
        }
        return true;
    }

    private void emitSimple(String type) {
        Map<String, Object> event = new HashMap<>();
        event.put("type", type);
        emit(event);
    }

    private void emitError(String message) {
        Map<String, Object> event = new HashMap<>();
        event.put("type", "error");
        event.put("message", message == null ? "" : message);
        emit(event);
    }

    private void emit(Map<String, Object> event) {
        if (mEventSink == null || event == null) {
            return;
        }
        mMainHandler.post(() -> {
            try {
                mEventSink.emit(event);
            } catch (Exception e) {
                Log.e(TAG, "emit failed", e);
            }
        });
    }
}
