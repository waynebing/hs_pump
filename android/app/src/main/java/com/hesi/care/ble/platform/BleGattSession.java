package com.hesi.care.ble.platform;

import android.annotation.SuppressLint;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothGatt;
import android.bluetooth.BluetoothGattCallback;
import android.bluetooth.BluetoothGattCharacteristic;
import android.bluetooth.BluetoothGattDescriptor;
import android.bluetooth.BluetoothGattService;
import android.bluetooth.BluetoothProfile;
import android.content.Context;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import java.util.ArrayDeque;
import java.util.Queue;
import java.util.UUID;

/**
 * Single GATT session: connect, MTU, discover, notify, write queue.
 * No protocol parsing — raw bytes only.
 */
@SuppressLint("MissingPermission")
public final class BleGattSession {
    private static final String TAG = "BleGattSession";
    private static final long WRITE_TIMEOUT_MS = 1500L;
    private static final UUID DESCRIPTOR_UUID =
            UUID.fromString("00002902-0000-1000-8000-00805f9b34fb");

    public interface Listener {
        void onConnectionState(String state);

        void onSessionReady();

        void onNotifyEnabled(String serviceUuid, String characteristicUuid);

        void onReadResult(String serviceUuid, String characteristicUuid, byte[] payload);

        void onGattDiscovered();

        void onMtuChanged(int mtu);

        void onNotify(String serviceUuid, String characteristicUuid, byte[] payload);

        void onWriteResult(String requestId, boolean success, String message);

        void onError(String message);
    }

    private static final class WriteRequest {
        final String requestId;
        final byte[] payload;
        final String serviceUuid;
        final String characteristicUuid;

        WriteRequest(String requestId, String serviceUuid, String characteristicUuid,
                byte[] payload) {
            this.requestId = requestId;
            this.serviceUuid = serviceUuid;
            this.characteristicUuid = characteristicUuid;
            this.payload = payload;
        }
    }

    private final Context mContext;
    private final String mSessionId;
    private final String mDeviceKind;
    private final Handler mHandler = new Handler(Looper.getMainLooper());
    private final Queue<WriteRequest> mWriteQueue = new ArrayDeque<>();

    private Listener mListener;
    private BluetoothGatt mGatt;
    private BluetoothGattCharacteristic mWriteChar;
    private BluetoothGattCharacteristic mNotifyChar;
    private String mWriteServiceUuid = "";
    private String mNotifyServiceUuid = "";
    private WriteRequest mWriting;
    private int mNegotiatedMtu = 23;
    private boolean mReady;
    private boolean mDiscoverStarted;
    private String mPreferredNotifyUuid = "";
    private String mPreferredWriteUuid = "";
    private String mPreferredServiceUuid = "";
    private boolean mNotifySwitchPending;
    private boolean mAutoEnableNotify = true;

    private final Runnable mWriteTimeout = () -> finishCurrentWrite(false, "gatt write timeout");

    public BleGattSession(Context context, String sessionId, String deviceKind) {
        mContext = context.getApplicationContext();
        mSessionId = sessionId;
        mDeviceKind = deviceKind == null ? "" : deviceKind;
    }

    public String getSessionId() {
        return mSessionId;
    }

    public void setListener(Listener listener) {
        mListener = listener;
    }

    public void setAutoEnableNotify(boolean autoEnableNotify) {
        mAutoEnableNotify = autoEnableNotify;
    }

    public void setPreferredCharacteristics(String serviceUuid, String notifyUuid,
            String writeUuid) {
        mPreferredServiceUuid = serviceUuid == null ? "" : serviceUuid;
        mPreferredNotifyUuid = notifyUuid == null ? "" : notifyUuid;
        mPreferredWriteUuid = writeUuid == null ? "" : writeUuid;
    }

    public void connect(BluetoothDevice device) {
        closeGattOnly();
        if (device == null) {
            onError("device null");
            return;
        }
        notifyConnection("CONNECTING");
        mGatt = device.connectGatt(mContext, false, mCallback, BluetoothDevice.TRANSPORT_LE);
    }

    public void disconnect() {
        if (mGatt != null) {
            try {
                mGatt.disconnect();
            } catch (Exception ignored) {
            }
        }
        close();
    }

    public boolean isReady() {
        return mReady && mGatt != null && mWriteChar != null && mNotifyChar != null;
    }

    public int getNegotiatedMtu() {
        return mNegotiatedMtu;
    }

    public void requestMtu(int mtu) {
        if (mGatt != null && mtu >= 23) {
            mGatt.requestMtu(mtu);
        }
    }

    public boolean readCharacteristic(String serviceUuid, String characteristicUuid) {
        if (mGatt == null) {
            return false;
        }
        BluetoothGattCharacteristic target = findCharacteristic(serviceUuid, characteristicUuid);
        if (target == null) {
            onError("read characteristic not found");
            return false;
        }
        return mGatt.readCharacteristic(target);
    }

    public boolean enableNotify(String serviceUuid, String characteristicUuid) {
        if (mGatt == null) {
            return false;
        }
        BluetoothGattCharacteristic target = findCharacteristic(serviceUuid, characteristicUuid);
        if (target == null) {
            onError("enable notify characteristic not found");
            return false;
        }
        if (mNotifyChar != null && !mNotifyChar.getUuid().equals(target.getUuid())) {
            try {
                mGatt.setCharacteristicNotification(mNotifyChar, false);
            } catch (Exception ignored) {
            }
        }
        mNotifyChar = target;
        mNotifyServiceUuid = findServiceUuidForCharacteristic(target);
        mNotifySwitchPending = true;
        mGatt.setCharacteristicNotification(mNotifyChar, true);
        BluetoothGattDescriptor descriptor = mNotifyChar.getDescriptor(DESCRIPTOR_UUID);
        if (descriptor == null) {
            onError("notify descriptor 2902 missing");
            return false;
        }
        int properties = mNotifyChar.getProperties();
        byte[] enableValue = (properties & BluetoothGattCharacteristic.PROPERTY_INDICATE) != 0 &&
                (properties & BluetoothGattCharacteristic.PROPERTY_NOTIFY) ==
                        0 ? BluetoothGattDescriptor.ENABLE_INDICATION_VALUE : BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE;
        descriptor.setValue(enableValue);
        return mGatt.writeDescriptor(descriptor);
    }

    public boolean writeCharacteristic(String serviceUuid, String characteristicUuid,
            byte[] payload, String requestId) {
        if (!isReady()) {
            return false;
        }
        int maxAttributeValue = Math.max(20, mNegotiatedMtu - 3);
        if (payload != null && payload.length > maxAttributeValue) {
            onError("payload length " + payload.length + " exceeds ATT payload " +
                    maxAttributeValue);
            return false;
        }
        mWriteQueue.offer(new WriteRequest(requestId == null ? "" : requestId, serviceUuid,
                characteristicUuid, payload == null ? new byte[0] : payload));
        mHandler.post(this::writeNext);
        return true;
    }

    private synchronized void writeNext() {
        if (mWriting != null || mWriteQueue.isEmpty() || !isReady()) {
            return;
        }
        WriteRequest request = mWriteQueue.poll();
        if (request == null) {
            return;
        }
        BluetoothGattCharacteristic target = resolveWriteCharacteristic(request);
        if (target == null) {
            finishWriteImmediately(request, false, "write characteristic not found");
            return;
        }
        mWriting = request;
        if (request.payload != null && request.payload.length > 0) {
            Log.i(TAG, mSessionId + " write len=" + request.payload.length + " hex=" +
                    BleHex.bytesToHex(request.payload));
        }
        target.setValue(request.payload);
        int properties = target.getProperties();
        // IP01 FFF2 is "Write Without Response"; prefer no-response when supported.
        boolean writeWithoutResponse =
                (properties & BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE) != 0;
        target.setWriteType(
                writeWithoutResponse ? BluetoothGattCharacteristic.WRITE_TYPE_NO_RESPONSE : BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT);
        boolean accepted = mGatt != null && mGatt.writeCharacteristic(target);
        if (!accepted) {
            finishCurrentWrite(false, "gatt rejected write");
            return;
        }
        mHandler.removeCallbacks(mWriteTimeout);
        if (writeWithoutResponse) {
            mHandler.postDelayed(() -> finishWriteIfCurrent(request, true, ""), 100L);
        } else {
            mHandler.postDelayed(mWriteTimeout, WRITE_TIMEOUT_MS);
        }
    }

    private BluetoothGattCharacteristic resolveWriteCharacteristic(WriteRequest request) {
        if (mWriteChar != null) {
            return mWriteChar;
        }
        return findCharacteristic(request.serviceUuid, request.characteristicUuid);
    }

    private synchronized void finishWriteIfCurrent(WriteRequest request, boolean success,
            String message) {
        if (mWriting != request) {
            return;
        }
        finishCurrentWrite(success, message);
    }

    private synchronized void finishCurrentWrite(boolean success, String message) {
        WriteRequest finished = mWriting;
        if (finished == null) {
            return;
        }
        mHandler.removeCallbacks(mWriteTimeout);
        mWriting = null;
        if (mListener != null) {
            mListener.onWriteResult(finished.requestId, success, message == null ? "" : message);
        }
        mHandler.post(this::writeNext);
    }

    private void finishWriteImmediately(WriteRequest request, boolean success, String message) {
        if (mListener != null) {
            mListener.onWriteResult(request.requestId, success, message);
        }
    }

    private synchronized void close() {
        mHandler.removeCallbacks(mWriteTimeout);
        mReady = false;
        mNegotiatedMtu = 23;
        mWriteChar = null;
        mNotifyChar = null;
        mWriteServiceUuid = "";
        mNotifyServiceUuid = "";
        mDiscoverStarted = false;
        mNotifySwitchPending = false;
        mWriting = null;
        mWriteQueue.clear();
        closeGattOnly();
    }

    private synchronized void closeGattOnly() {
        if (mGatt != null) {
            try {
                mGatt.close();
            } catch (Exception ignored) {
            }
            mGatt = null;
        }
    }

    private void notifyConnection(String state) {
        if (mListener != null) {
            mListener.onConnectionState(state);
        }
    }

    private void onError(String message) {
        Log.e(TAG, mSessionId + ": " + message);
        if (mListener != null) {
            mListener.onError(message);
        }
    }

    private void writeNotifyDescriptor(BluetoothGatt gatt, BluetoothGattDescriptor descriptor,
            int attempt) {
        if (gatt == null || descriptor == null || mNotifyChar == null) {
            return;
        }
        boolean accepted = gatt.writeDescriptor(descriptor);
        Log.i(TAG, mSessionId + " writeDescriptor attempt=" + attempt + " accepted=" + accepted);
        if (!accepted && attempt < 3) {
            mHandler.postDelayed(() -> writeNotifyDescriptor(gatt, descriptor, attempt + 1), 250);
        } else if (!accepted) {
            onError("writeDescriptor rejected after retries");
        }
    }

    private final BluetoothGattCallback mCallback = new BluetoothGattCallback() {
        @Override
        public void onConnectionStateChange(BluetoothGatt gatt, int status, int newState) {
            if (status != BluetoothGatt.GATT_SUCCESS) {
                onError("connection failed status=" + status + " state=" + newState);
            }
            if (newState == BluetoothProfile.STATE_CONNECTED &&
                    status == BluetoothGatt.GATT_SUCCESS) {
                notifyConnection("CONNECTED");
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                    gatt.requestConnectionPriority(BluetoothGatt.CONNECTION_PRIORITY_HIGH);
                }
                gatt.requestMtu(247);
                mHandler.postDelayed(() -> startDiscoverServices(gatt), 800);
            } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                notifyConnection("DISCONNECTED");
                close();
            }
        }

        @Override
        public void onMtuChanged(BluetoothGatt gatt, int mtu, int status) {
            if (status == BluetoothGatt.GATT_SUCCESS && mtu >= 23) {
                mNegotiatedMtu = mtu;
                if (mListener != null) {
                    mListener.onMtuChanged(mtu);
                }
            }
            startDiscoverServices(gatt);
        }

        @Override
        public void onServicesDiscovered(BluetoothGatt gatt, int status) {
            if (status != BluetoothGatt.GATT_SUCCESS) {
                onError("discover services failed " + status);
                return;
            }
            if (!selectCharacteristics(gatt)) {
                onError("notify/write characteristics not found");
                return;
            }
            if (!mAutoEnableNotify) {
                if (mListener != null) {
                    mListener.onGattDiscovered();
                }
                return;
            }
            enableNotifyOnSelectedCharacteristic(gatt);
        }

        @Override
        public void onCharacteristicRead(BluetoothGatt gatt,
                BluetoothGattCharacteristic characteristic, int status) {
            if (status != BluetoothGatt.GATT_SUCCESS || characteristic == null) {
                onError("read characteristic failed " + status);
                return;
            }
            byte[] value = characteristic.getValue();
            if (mListener != null) {
                mListener.onReadResult(findServiceUuidForCharacteristic(characteristic),
                        characteristic.getUuid().toString(), value == null ? new byte[0] : value);
            }
        }

        private void enableNotifyOnSelectedCharacteristic(BluetoothGatt gatt) {
            if (mNotifyChar == null) {
                onError("notify characteristic missing");
                return;
            }
            final boolean notificationSet = gatt.setCharacteristicNotification(mNotifyChar, true);
            Log.i(TAG, mSessionId + " setCharacteristicNotification=" + notificationSet);
            BluetoothGattDescriptor descriptor = mNotifyChar.getDescriptor(DESCRIPTOR_UUID);
            if (descriptor == null) {
                onError("notify descriptor 2902 missing");
                return;
            }
            int properties = mNotifyChar.getProperties();
            byte[] enableValue =
                    (properties & BluetoothGattCharacteristic.PROPERTY_INDICATE) != 0 &&
                            (properties & BluetoothGattCharacteristic.PROPERTY_NOTIFY) ==
                                    0 ? BluetoothGattDescriptor.ENABLE_INDICATION_VALUE : BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE;
            descriptor.setValue(enableValue);
            mHandler.post(() -> writeNotifyDescriptor(gatt, descriptor, 0));
        }

        @Override
        public void onDescriptorWrite(BluetoothGatt gatt, BluetoothGattDescriptor descriptor,
                int status) {
            Log.i(TAG, mSessionId + " onDescriptorWrite status=" + status);
            if (status != BluetoothGatt.GATT_SUCCESS) {
                onError("enable notify failed " + status);
                return;
            }
            mReady = true;
            if (mListener != null) {
                if (mNotifySwitchPending) {
                    mNotifySwitchPending = false;
                    mListener.onNotifyEnabled(mNotifyServiceUuid,
                            mNotifyChar == null ? "" : mNotifyChar.getUuid().toString());
                } else {
                    mListener.onSessionReady();
                }
            }
        }

        @Override
        public void onCharacteristicWrite(BluetoothGatt gatt,
                BluetoothGattCharacteristic characteristic, int status) {
            if (characteristic == null || mWriteChar == null) {
                return;
            }
            if (!characteristic.getUuid().equals(mWriteChar.getUuid())) {
                return;
            }
            finishCurrentWrite(status == BluetoothGatt.GATT_SUCCESS,
                    status == BluetoothGatt.GATT_SUCCESS ? "" : "gatt write failed " + status);
        }

        @Override
        public void onCharacteristicChanged(BluetoothGatt gatt,
                BluetoothGattCharacteristic characteristic) {
            if (characteristic == null || mNotifyChar == null) {
                return;
            }
            if (!characteristic.getUuid().equals(mNotifyChar.getUuid())) {
                return;
            }
            byte[] value = characteristic.getValue();
            if (value == null || value.length == 0) {
                return;
            }
            Log.i(TAG, mSessionId + " onNotify len=" + value.length + " hex=" +
                    BleHex.bytesToHex(value));
            if (mListener != null) {
                mListener.onNotify(mNotifyServiceUuid, characteristic.getUuid().toString(), value);
            }
        }
    };

    private synchronized void startDiscoverServices(BluetoothGatt gatt) {
        if (gatt == null || mDiscoverStarted) {
            return;
        }
        mDiscoverStarted = true;
        gatt.discoverServices();
    }

    private boolean selectCharacteristics(BluetoothGatt gatt) {
        mWriteChar = null;
        mNotifyChar = null;
        if (!mPreferredServiceUuid.isEmpty()) {
            BluetoothGattService service =
                    gatt.getService(UUID.fromString(normalizeUuid(mPreferredServiceUuid)));
            if (service != null) {
                assignFromService(service);
            }
        }
        if (mWriteChar == null || mNotifyChar == null) {
            for (BluetoothGattService service : gatt.getServices()) {
                assignFromService(service);
                if (mWriteChar != null && mNotifyChar != null) {
                    break;
                }
            }
        }
        return mWriteChar != null && mNotifyChar != null;
    }

    private void assignFromService(BluetoothGattService service) {
        for (BluetoothGattCharacteristic characteristic : service.getCharacteristics()) {
            UUID uuid = characteristic.getUuid();
            int properties = characteristic.getProperties();
            boolean canWrite = (properties & BluetoothGattCharacteristic.PROPERTY_WRITE) != 0 ||
                    (properties & BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE) != 0;
            boolean canNotify = (properties & BluetoothGattCharacteristic.PROPERTY_NOTIFY) != 0 ||
                    (properties & BluetoothGattCharacteristic.PROPERTY_INDICATE) != 0;
            if (canWrite && mWriteChar == null && matchesPreferred(uuid, mPreferredWriteUuid)) {
                mWriteChar = characteristic;
                mWriteServiceUuid = service.getUuid().toString();
            }
            if (canNotify && mNotifyChar == null && matchesPreferred(uuid, mPreferredNotifyUuid)) {
                mNotifyChar = characteristic;
                mNotifyServiceUuid = service.getUuid().toString();
            }
        }
        if (mWriteChar == null && !mPreferredWriteUuid.isEmpty()) {
            mWriteChar =
                    service.getCharacteristic(UUID.fromString(normalizeUuid(mPreferredWriteUuid)));
            if (mWriteChar != null) {
                mWriteServiceUuid = service.getUuid().toString();
            }
        }
        if (mNotifyChar == null && !mPreferredNotifyUuid.isEmpty()) {
            mNotifyChar =
                    service.getCharacteristic(UUID.fromString(normalizeUuid(mPreferredNotifyUuid)));
            if (mNotifyChar != null) {
                mNotifyServiceUuid = service.getUuid().toString();
            }
        }
    }

    private String findServiceUuidForCharacteristic(BluetoothGattCharacteristic characteristic) {
        if (mGatt == null || characteristic == null) {
            return "";
        }
        for (BluetoothGattService service : mGatt.getServices()) {
            for (BluetoothGattCharacteristic candidate : service.getCharacteristics()) {
                if (candidate.getUuid().equals(characteristic.getUuid())) {
                    return service.getUuid().toString();
                }
            }
        }
        return "";
    }

    private BluetoothGattCharacteristic findCharacteristic(String serviceUuid,
            String characteristicUuid) {
        if (mGatt == null || characteristicUuid == null || characteristicUuid.isEmpty()) {
            return null;
        }
        if (serviceUuid != null && !serviceUuid.isEmpty()) {
            BluetoothGattService service =
                    mGatt.getService(UUID.fromString(normalizeUuid(serviceUuid)));
            if (service != null) {
                return service.getCharacteristic(
                        UUID.fromString(normalizeUuid(characteristicUuid)));
            }
        }
        for (BluetoothGattService service : mGatt.getServices()) {
            BluetoothGattCharacteristic characteristic =
                    service.getCharacteristic(UUID.fromString(normalizeUuid(characteristicUuid)));
            if (characteristic != null) {
                return characteristic;
            }
        }
        return null;
    }

    private static boolean matchesPreferred(UUID uuid, String preferred) {
        if (preferred == null || preferred.isEmpty()) {
            return true;
        }
        return uuid.toString().equalsIgnoreCase(normalizeUuid(preferred));
    }

    static String normalizeUuid(String uuid) {
        String value = uuid.trim().toLowerCase();
        if (value.length() == 4) {
            return "0000" + value + "-0000-1000-8000-00805f9b34fb";
        }
        return value;
    }
}
