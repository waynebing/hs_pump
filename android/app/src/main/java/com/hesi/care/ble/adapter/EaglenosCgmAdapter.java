package com.hesi.care.ble.adapter;

import android.annotation.SuppressLint;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothGatt;
import android.bluetooth.BluetoothGattCallback;
import android.bluetooth.BluetoothGattCharacteristic;
import android.bluetooth.BluetoothGattDescriptor;
import android.bluetooth.BluetoothGattService;
import android.bluetooth.BluetoothProfile;
import android.util.Log;

import com.hesi.care.eaglenos.CgmDataParser;
import com.hesi.care.ble.base.BleDeviceState;
import com.hesi.care.ble.base.BluetoothManager;
import com.hesi.care.ble.base.DeviceAdapter;
import com.hesi.care.ble.bean.NotificationBean;
import com.hesi.care.logcat.LogUtils;
import com.hesi.care.utils.ByteUtil;
import com.hs.librex.CalibrationInfo;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;

public class EaglenosCgmAdapter implements DeviceAdapter {
    private static final String TAG = "EaglenosCgmAdapter";

    private final BluetoothManager mBluetoothManager;

    private final List<NotificationBean> mNotificationBeans = new ArrayList<>();
    private final List<BluetoothGattService> mServiceList = new ArrayList<>();
    private BluetoothDevice mDevice;
    private BluetoothGatt mBluetoothGatt;
    private final AtomicBoolean mConnecting = new AtomicBoolean(false);
    private final AtomicBoolean mConnected = new AtomicBoolean(false);
    private final ExecutorService mThreadPools =
            new ThreadPoolExecutor(5, 10, 60L, TimeUnit.SECONDS, new LinkedBlockingQueue<>());

    EaglenosCgmAdapter(BluetoothManager bluetoothManager) {
        mBluetoothManager = bluetoothManager;
    }

    private final BluetoothGattCallback mGattCallback = new BluetoothGattCallback() {

        @SuppressLint("MissingPermission")
        @Override
        public void onConnectionStateChange(BluetoothGatt gatt, int status, int newState) {
            if (newState == BluetoothProfile.STATE_CONNECTED) {
                LogUtils.getInstance().log(TAG, gatt.getDevice().getName() + "(" + gatt.getDevice() + ") connected");
                if (mDevice == null) {
                    mDevice = gatt.getDevice();
                }
                mConnected.set(true);
                mConnecting.set(false);
                //将设备连接状态回传给Flutter
                notifyStateChange(gatt.getDevice(), BleDeviceState.STATE_CONNECTED, status, newState);
            } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                LogUtils.getInstance()
                        .log(TAG, gatt.getDevice().getName() + "(" + gatt.getDevice() + ") disconnected, status=" + status);
                mConnected.set(false);
                mConnecting.set(false);
                //将设备连接状态回传给Flutter
                notifyStateChange(gatt.getDevice(), BleDeviceState.STATE_DISCONNECTED, status, newState);
                //释放蓝牙资源
                release();
            } else {
                LogUtils.getInstance().log(TAG, "onConnectionStateChange status=" + status + ", newState=" + newState);
            }
        }

        @Override
        public void onServicesDiscovered(BluetoothGatt gatt, int status) {
            if (status != BluetoothGatt.GATT_SUCCESS) {
                LogUtils.getInstance().log(TAG, "onServicesDiscovered error: " + status);
                return;
            }

            LogUtils.getInstance().log(TAG, "onServicesDiscovered success, start enable notification and indication");

            mServiceList.clear();
            mServiceList.addAll(gatt.getServices());
            mNotificationBeans.clear();
            //将发现的蓝牙服务发送给Flutter
            mBluetoothManager.sendDiscoveredServices(mServiceList);
        }

        @Override
        public void onCharacteristicRead(BluetoothGatt gatt, BluetoothGattCharacteristic characteristic, int status) {
            LogUtils.getInstance().log(TAG, "onCharacteristicRead: " + characteristic.getUuid() + ", status=" + status);
            //TODO 读取数据
        }

        @Override
        public void onCharacteristicWrite(BluetoothGatt gatt, BluetoothGattCharacteristic characteristic, int status) {
            byte[] value = characteristic.getValue();
            String valueStr = ByteUtil.bytesToHexString(value);
            LogUtils.getInstance().log(TAG, "onCharacteristicWrite: " + characteristic.getUuid() + ", valueStr=" + valueStr);
        }

        @Override
        public void onCharacteristicChanged(BluetoothGatt gatt, BluetoothGattCharacteristic characteristic) {
            processData(characteristic.getUuid(), characteristic.getValue());
        }

        @Override
        public void onDescriptorRead(BluetoothGatt gatt, BluetoothGattDescriptor descriptor, int status) {
            if (status == BluetoothGatt.GATT_SUCCESS) {
                LogUtils.getInstance().log(TAG, "onDescriptorRead success");
            } else {
                LogUtils.getInstance().log(TAG, "onDescriptorRead fail: " + status);
            }
        }

        @SuppressLint("MissingPermission")
        @Override
        public void onDescriptorWrite(BluetoothGatt gatt, BluetoothGattDescriptor descriptor, int status) {
            if (status != BluetoothGatt.GATT_SUCCESS) {
                LogUtils.getInstance()
                        .log(TAG, "onDescriptorWrite " + descriptor.getCharacteristic().getUuid() + " fail: " + status);
                return;
            }
            LogUtils.getInstance().log(TAG, "onDescriptorWrite " + descriptor.getCharacteristic().getUuid() + " success");
            mBluetoothManager.sendDescriptorWriteResult(descriptor,status);
        }

        @Override
        public void onMtuChanged(BluetoothGatt gatt, int mtu, int status) {
            LogUtils.getInstance().log(TAG, "onMtuChanged mtu=" + mtu + ", status=" + status);
            mBluetoothManager.sendMtuChanged(gatt.getDevice(), mtu, status);
        }
    };

    @Override
    public String[] supportedNameRegex() {
        return new String[]{".*Eaglenos CGM.*"};
    }

    @SuppressLint("MissingPermission")
    @Override
    public void enableNotification(UUID characteristicUUID, UUID descriptorUUID, boolean enabled, boolean isNotify) {
        if (characteristicUUID == null) {
            return;
        }

        if (mBluetoothGatt == null) {
            LogUtils.getInstance().log(TAG, "enableNotification error: bluetoothGatt can't null");
            return;
        }

        for (BluetoothGattService service : mServiceList) {
            BluetoothGattCharacteristic characteristic = service.getCharacteristic(characteristicUUID);
            if (characteristic != null && characteristic.getDescriptor(descriptorUUID) != null) {
                mNotificationBeans.add(new NotificationBean(characteristic, isNotify));
                break;
            }
        }

        LogUtils.getInstance().log(TAG, "notificationUUIDs size: " + mNotificationBeans.size());

        mThreadPools.execute(() -> {
            if (!mNotificationBeans.isEmpty()) {
                NotificationBean notificationBean = mNotificationBeans.get(0);
                boolean success = mBluetoothGatt.setCharacteristicNotification(notificationBean.getCharacteristic(), enabled);
                LogUtils.getInstance()
                        .log(TAG, "enableNotification: " + notificationBean.getCharacteristic().getUuid() + " " + success);

                BluetoothGattDescriptor descriptor = notificationBean.getCharacteristic().getDescriptor(descriptorUUID);
                if (descriptor != null) {
                    if (enabled) {
                        if (notificationBean.isNotify()) {
                            descriptor.setValue(BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE);
                        } else {
                            descriptor.setValue(BluetoothGattDescriptor.ENABLE_INDICATION_VALUE);
                        }
                    } else {
                        descriptor.setValue(BluetoothGattDescriptor.DISABLE_NOTIFICATION_VALUE);
                    }
                    boolean flag = mBluetoothGatt.writeDescriptor(descriptor);
                    LogUtils.getInstance().log(TAG, "enableNotification writeDescriptor success: " + flag);
                    return;
                }

                LogUtils.getInstance().log(TAG, "enableNotification descriptor is null");
            }
        });
    }

    @SuppressLint("MissingPermission")
    @Override
    public void connect(BluetoothDevice device, boolean autoConnect) {
        if (mConnecting.compareAndSet(false, true)) {
            mDevice = device;
            mBluetoothGatt =
                    device.connectGatt(mBluetoothManager.getContext(), false, mGattCallback, BluetoothDevice.TRANSPORT_LE);
        }
    }

    @Override
    public boolean isConnecting() {
        return mDevice != null && mConnecting.get();
    }

    @Override
    public boolean isConnected() {
        return mDevice != null && mConnected.get();
    }

    @Override
    public BluetoothDevice getConnectedDevice() {
        return mDevice;
    }

    @SuppressLint("MissingPermission")
    @Override
    public void disconnect() {
        if (mBluetoothGatt != null) {
            LogUtils.getInstance().log(TAG, "disconnect " + mBluetoothGatt.getDevice().getName());
            mBluetoothGatt.disconnect();

            if (isConnecting()) {
                mConnecting.set(false);
            }
        }
    }

    @SuppressLint("MissingPermission")
    @Override
    public void discoverServices() {
        if (mBluetoothGatt != null) {
            LogUtils.getInstance().log(TAG, "discoverServices " + mBluetoothGatt.getDevice().getName());
//            mBluetoothGatt.requestMtu(255);
            mBluetoothGatt.discoverServices();
        }
    }

    @SuppressLint("MissingPermission")
    @Override
    public void release() {
        releaseGatt();
        mConnected.set(false);
        mConnecting.set(false);
    }

    /**
     * 蓝牙连接断开后，关闭gatt，释放资源
     */
    @SuppressLint("MissingPermission")
    private void releaseGatt() {
        if (mBluetoothGatt != null) {
            LogUtils.getInstance().log(TAG, "release BluetoothGatt");
            mBluetoothGatt.close();
            mBluetoothGatt = null;
            mDevice = null;
        }
    }

    @Override
    public void readCharacteristic(UUID serviceUuid, UUID characteristicUuid) {
        //TODO 读指定的characteristic
    }

    @SuppressLint("MissingPermission")
    @Override
    public void writeCharacteristic(UUID serviceUuid, UUID characteristicUuid, byte[] data) {
        if (mBluetoothGatt == null) {
            Log.e(TAG, "writeCharacteristic fail, bluetoothGatt is null");
            return;
        }

        final BluetoothGatt gatt = mBluetoothGatt;
        BluetoothGattService service = gatt.getService(serviceUuid);
        if (service == null) {
            Log.e(TAG, "writeCharacteristic fail, no service " + serviceUuid.toString());
            return;
        }

        BluetoothGattCharacteristic characteristic = service.getCharacteristic(characteristicUuid);
        if (characteristic == null) {
            Log.e(TAG,
                  "writeCharacteristic fail, no characteristic " + characteristicUuid.toString());
            return;
        }

        characteristic.setValue(data);
        characteristic.setWriteType(BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT);
        gatt.writeCharacteristic(characteristic);
    }

    @Override
    public void processData(UUID uuid, byte[] rawData) {
        Log.d(TAG, "uuid=" + uuid + ", rawData:" + ByteUtil.bytesToHexString(rawData));

        StringBuilder rawDataTemp = new StringBuilder();
        for (byte item : rawData) {
            String temp = Integer.toHexString(item & 0xFF);
            if (temp.length() == 1) {
                temp = "0" + temp;
            }
            rawDataTemp.append(temp);
        }

        //回传数据给Flutter
        mBluetoothManager.sendBluetoothData(uuid.toString(), rawDataTemp.toString());
    }

    @Override
    public void notifyStateChange(BluetoothDevice device, BleDeviceState state, int status, int newState) {
        mBluetoothManager.connectionStateChange(device, state, status, newState);
    }

    @Override
    public void authenticateStream(String data, String tagId, String sensorAuthKey, int contactInt) {
    }

    @Override
    public void checkContactInt(String data, int contactInt) {
    }

    @Override
    public void parseGluData(String data, int contactInt, CalibrationInfo calibrationInfo, int sensorType,
                             int activeTimeSeconds, double lastMeasureValue) {
    }

    @SuppressLint("MissingPermission")
    @Override
    public void bleRequestMtu(int mtu) {
        if (mBluetoothGatt != null) {
            LogUtils.getInstance().log(TAG, "bleRequestMtu mtu = " + mtu);
            mBluetoothGatt.requestMtu(mtu);
        }
    }

    @Override
    public void correctGluCose(double[] originalValues, double[] prevOriginalValues, double prevGlucoseVal,double mK2,int preIndex, String addition) {
        double[] result = CgmDataParser.glucoseValueFilter(originalValues, prevOriginalValues, prevGlucoseVal,mK2,preIndex,addition);
        mBluetoothManager.returnGlucoseData(result);
    }
}
