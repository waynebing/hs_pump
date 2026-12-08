package com.hesi.care.ble.pump;

import android.annotation.SuppressLint;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.le.ScanResult;
import android.content.Context;
import android.content.pm.PackageManager;
import android.Manifest;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.text.TextUtils;
import android.util.Log;

import androidx.core.content.ContextCompat;

import com.hesi.care.ble.base.BluetoothManager;
import com.hesi.care.ble.pump.model.PumpPairingResult;
import com.hesi.care.ble.pump.util.PumpByteUtil;

import java.util.HashMap;
import java.util.Locale;
import java.util.Map;

/**
 * 联影泵 BLE 传输层：扫描/连接/GATT/加解密/指令串行发送。
 */
@SuppressLint("MissingPermission")
public final class UtouchPumpSessionManager implements UTouchPumpGattClient.Listener {

    private static final String TAG = "UtouchPumpSession";

    public interface EventSink {
        void emit(Map<String, Object> event);
    }

    private static volatile UtouchPumpSessionManager sInstance;

    private static final long CONNECT_STALL_TIMEOUT_MS = 45_000L;

    private Context mAppContext;
    private EventSink mEventSink;
    private UTouchPumpGattClient mGattClient;
    private boolean mScanning;
    private boolean mPumpScanListenerRegistered;
    private String mPumpSn = "";
    private String mPumpMac = "";
    private int mSavedPairingCode = -1;
    private final Handler mMainHandler = new Handler(Looper.getMainLooper());
    private final PumpScanListener mPumpScanListener = new PumpScanListener() {
        @Override
        public void onPumpScanResult(ScanResult result) {
            handlePumpScanResult(result);
        }

        @Override
        public void onPumpScanStopped() {
            mScanning = false;
        }
    };

    private UtouchPumpSessionManager() {
    }

    public static UtouchPumpSessionManager getInstance() {
        if (sInstance == null) {
            synchronized (UtouchPumpSessionManager.class) {
                if (sInstance == null) {
                    sInstance = new UtouchPumpSessionManager();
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
    }

    public void startScan() {
        Log.i(TAG, "startScan enter");
        if (mAppContext == null) {
            Log.e(TAG, "startScan: context null");
            return;
        }
        if (!hasBleScanPermission()) {
            Log.e(TAG, "startScan: missing BLUETOOTH_SCAN permission");
            emitError("missing BLUETOOTH_SCAN permission");
            return;
        }
        BluetoothAdapter adapter = BluetoothAdapter.getDefaultAdapter();
        if (adapter == null || !adapter.isEnabled()) {
            Log.e(TAG, "startScan: bluetooth off");
            emitError("bluetooth off");
            return;
        }
        BluetoothManager bleManager = BluetoothManager.getInstance();
        if (!mPumpScanListenerRegistered) {
            bleManager.registerPumpScanListener(mPumpScanListener);
            mPumpScanListenerRegistered = true;
        }
        try {
            bleManager.startPumpScan();
            mScanning = true;
            Log.i(TAG, "pump scan started via unified scanner");
        } catch (SecurityException e) {
            mScanning = false;
            Log.e(TAG, "startScan security: " + e.getMessage());
            emitError("missing BLUETOOTH_SCAN permission");
        } catch (IllegalStateException e) {
            mScanning = false;
            Log.e(TAG, "startScan failed: " + e.getMessage());
            emitError("scan failed: " + e.getMessage());
        }
    }

    private void handlePumpScanResult(ScanResult result) {
        if (result == null || result.getDevice() == null) {
            return;
        }
        if (!UTouchPumpAdvertisementParser.isLikelyUtouchPump(result)) {
            String filteredName = result.getDevice().getName();
            if (filteredName != null && !filteredName.isEmpty()) {
                Log.d(TAG, "scan filtered: name=" + filteredName
                        + " mac=" + result.getDevice().getAddress());
            }
            return;
        }
        String mac = result.getDevice().getAddress();
        if (TextUtils.isEmpty(mac)) {
            return;
        }
        String sn = UTouchPumpAdvertisementParser.parseDisplaySn(result);
        if (!UTouchPumpAdvertisementParser.isValidDisplaySn(sn)) {
            Log.d(TAG, "scan skip: no valid SN mac=" + mac
                    + " name=" + result.getDevice().getName());
            return;
        }
        String name = result.getDevice().getName();
        Map<String, Object> event = new HashMap<>();
        event.put("type", "scanResult");
        event.put("mac", mac.toUpperCase(Locale.US));
        event.put("sn", sn);
        event.put("name", name == null ? "" : name);
        event.put("rssi", result.getRssi());
        emit(event);
    }

    private boolean hasBleScanPermission() {
        if (mAppContext == null) {
            return false;
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            return ContextCompat.checkSelfPermission(mAppContext, Manifest.permission.BLUETOOTH_SCAN)
                    == PackageManager.PERMISSION_GRANTED;
        }
        return ContextCompat.checkSelfPermission(mAppContext, Manifest.permission.ACCESS_FINE_LOCATION)
                == PackageManager.PERMISSION_GRANTED;
    }

    public void stopScan() {
        BluetoothManager bleManager = BluetoothManager.getInstance();
        bleManager.stopPumpScan();
        if (mPumpScanListenerRegistered) {
            bleManager.unregisterPumpScanListener(mPumpScanListener);
            mPumpScanListenerRegistered = false;
        }
        mScanning = false;
        Map<String, Object> event = new HashMap<>();
        event.put("type", "scanStopped");
        emit(event);
    }

    private boolean hasBleConnectPermission() {
        if (mAppContext == null) {
            return false;
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            return ContextCompat.checkSelfPermission(mAppContext, Manifest.permission.BLUETOOTH_CONNECT)
                    == PackageManager.PERMISSION_GRANTED;
        }
        return true;
    }

    public void connect(String mac, String sn, Integer pairingCode) {
        stopScan();
        if (TextUtils.isEmpty(mac)) {
            emitError("mac empty");
            return;
        }
        if (!hasBleConnectPermission()) {
            Log.e(TAG, "connect: missing BLUETOOTH_CONNECT permission");
            emitError("missing BLUETOOTH_CONNECT permission");
            return;
        }
        mPumpMac = mac;
        mPumpSn = sn == null ? "" : sn;
        mSavedPairingCode = pairingCode != null && pairingCode > 0 ? pairingCode : -1;
        BluetoothAdapter adapter = BluetoothAdapter.getDefaultAdapter();
        if (adapter == null || !adapter.isEnabled()) {
            emitError("bluetooth off");
            return;
        }
        if (mGattClient != null) {
            mGattClient.setListener(null);
            mGattClient.disconnectAndClose();
        }
        mGattClient = new UTouchPumpGattClient(mAppContext);
        mGattClient.setListener(this);
        BluetoothDevice device = adapter.getRemoteDevice(mac);
        Integer code = mSavedPairingCode > 0 ? mSavedPairingCode : null;
        try {
            mGattClient.connect(device, code);
        } catch (SecurityException e) {
            Log.e(TAG, "connect security: " + e.getMessage());
            emitError("missing BLUETOOTH_CONNECT permission");
        }
    }

    public void submitPairingCode(int code) {
        mSavedPairingCode = code;
        if (mGattClient != null) {
            mGattClient.submitPairingCode(code);
        }
    }

    public void disconnect() {
        final String mac = mPumpMac == null ? "" : mPumpMac;
        if (mGattClient != null) {
            mGattClient.setListener(null);
            mGattClient.disconnectAndClose();
            mGattClient = null;
        }
        // 关系统蓝牙时 GATT 回调常丢失；主动上报以便 Flutter 刷新 UI / 停同步。
        onConnectionState(PumpConnectionState.DISCONNECTED, mac);
    }

    public void resetAfterUnbind() {
        stopScan();
        disconnect();
        mPumpSn = "";
        mPumpMac = "";
        mSavedPairingCode = -1;
        Log.i(TAG, "reset after pump unbind");
    }

    public void ensureConnected(String mac, String sn, Integer pairingCode) {
        if (mGattClient != null && mGattClient.isReady()) {
            return;
        }
        if (mGattClient != null && mGattClient.isConnecting()) {
            if (mGattClient.isConnectStalled(CONNECT_STALL_TIMEOUT_MS)) {
                Log.w(TAG, "ensureConnected: connect stalled, recovering");
                recoverStalledConnect();
            } else {
                return;
            }
        }
        connect(mac, sn, pairingCode);
    }

    private void recoverStalledConnect() {
        if (mGattClient != null) {
            mGattClient.setListener(null);
            mGattClient.disconnectAndClose();
            mGattClient = null;
        }
    }

    public boolean isSessionReady() {
        return mGattClient != null && mGattClient.isReady();
    }

    /**
     * Flutter 下发主机指令（明文 payload 十六进制，可为空）。
     */
    public void sendCommand(int cmd16, String payloadHex) {
        if (mGattClient == null || !mGattClient.isReady()) {
            Log.w(TAG, "sendCommand skipped: session not ready cmd=0x"
                    + PumpTransportUtil.formatCmdHex(cmd16));
            return;
        }
        byte[] payload = null;
        if (!TextUtils.isEmpty(payloadHex)) {
            payload = PumpByteUtil.hexStringToBytes(payloadHex);
        }
        Log.i(TAG, "sendCommand cmd=0x" + PumpTransportUtil.formatCmdHex(cmd16)
                + " payloadLen=" + (payload == null ? 0 : payload.length));
        mGattClient.sendHostCommand(cmd16, payload);
    }

    public void clearPendingHostCommands() {
        if (mGattClient != null && mGattClient.isReady()) {
            mGattClient.clearPendingHostCommands();
        }
    }

    @Override
    public void onConnectionState(PumpConnectionState state, String address) {
        Map<String, Object> event = new HashMap<>();
        event.put("type", "connectionState");
        event.put("state", state.name());
        event.put("mac", address == null ? "" : address);
        emit(event);
    }

    @Override
    public void onSessionKeyDerived(byte[] sessionKey16) {
        Map<String, Object> event = new HashMap<>();
        event.put("type", "sessionKey");
        event.put("hex", sessionKey16 == null ? "" : PumpByteUtil.bytesToHexString(sessionKey16));
        emit(event);
    }

    @Override
    public void onPairingCodeRequired() {
        Map<String, Object> event = new HashMap<>();
        event.put("type", "pairingCodeRequired");
        emit(event);
    }

    @Override
    public void onPairingCodeResult(int result) {
        if (PumpPairingResult.canRetry(result) && mGattClient != null) {
            mSavedPairingCode = -1;
            mGattClient.prepareForPairingRetry();
        }
        Map<String, Object> event = new HashMap<>();
        event.put("type", "pairingCodeResult");
        event.put("result", result);
        emit(event);
    }

    @Override
    public void onSessionReady() {
        Map<String, Object> event = new HashMap<>();
        event.put("type", "sessionReady");
        event.put("mac", mPumpMac);
        event.put("sn", mPumpSn);
        event.put("pairingCode", mSavedPairingCode > 0 ? mSavedPairingCode : 0);
        emit(event);
    }

    @Override
    public void onHostCommandFinished(int completedCmd16) {
        Map<String, Object> event = new HashMap<>();
        event.put("type", "hostCommandFinished");
        event.put("cmd", completedCmd16);
        event.put("pumpSN", mPumpSn);
        event.put("pumpMac", mPumpMac);
        emit(event);
    }

    @Override
    public void onPlainFrame(byte[] frame) {
        if (frame == null || frame.length == 0) {
            return;
        }
        int cmd = UTouchPumpFrame.readCommand(frame);
        byte[] payload = UTouchPumpFrame.readPayload(frame);
        Map<String, Object> event = new HashMap<>();
        event.put("type", "plainFrame");
        event.put("cmd", cmd);
        event.put("frameHex", PumpByteUtil.bytesToHexString(frame));
        if (payload != null && payload.length > 0) {
            event.put("payloadHex", PumpByteUtil.bytesToHexString(payload));
        }
        event.put("pumpSN", mPumpSn);
        event.put("pumpMac", mPumpMac);
        emit(event);
    }

    @Override
    public void onError(String message) {
        emitError(message);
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
        mMainHandler.post(() -> mEventSink.emit(event));
    }
}
