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

import com.hesi.care.ble.base.BleDeviceState;
import com.hesi.care.ble.base.BluetoothManager;
import com.hesi.care.ble.base.DeviceAdapter;
import com.hesi.care.ble.bean.NotificationBean;
import com.hesi.care.logcat.LogUtils;
import com.hesi.care.serialport.YaPeiMeasureManager;
import com.hesi.care.utils.ByteUtil;
import com.hs.cgm.jni.Natives;
import com.hs.librex.CalibrationInfo;
import com.hs.librex.LibreConst;
import com.hs.librex.LibreParser;
import com.hs.librex.nfc.Gen2;
import com.imedpower.gplus.customer.libre.GlucoseValue;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;

/**
 * Libre2适配
 */
public class Libre2Adapter implements DeviceAdapter {
    private static final String TAG = "Libre2Adapter";

    private final BluetoothManager mBluetoothManager;

    private final List<NotificationBean> mNotificationBeans = new ArrayList<>();
    private final List<BluetoothGattService> mServiceList = new ArrayList<>();
    private BluetoothDevice mDevice;
    private BluetoothGatt mBluetoothGatt;
    private final AtomicBoolean mConnecting = new AtomicBoolean(false);
    private final AtomicBoolean mConnected = new AtomicBoolean(false);
    private final ExecutorService mThreadPools =
            new ThreadPoolExecutor(5, 10, 60L, TimeUnit.SECONDS, new LinkedBlockingQueue<>());

    Libre2Adapter(BluetoothManager bluetoothManager) {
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
                //todo 将设备连接状态回传给Flutter
                notifyStateChange(gatt.getDevice(), BleDeviceState.STATE_CONNECTED, status,
                                  newState);

//                YaPeiMeasureManager.getInstance().setConnected(true);
//                gatt.discoverServices();
            } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                LogUtils.getInstance()
                        .log(TAG, gatt.getDevice().getName() + "(" + gatt.getDevice() + ") disconnected, status=" + status);
                mConnected.set(false);
                mConnecting.set(false);
                //todo 将设备连接状态回传给Flutter
                notifyStateChange(gatt.getDevice(), BleDeviceState.STATE_DISCONNECTED, status,
                                  newState);

//                YaPeiMeasureManager.getInstance().setConnected(false);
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

            Log.d(TAG, "onServicesDiscovered success");

            mServiceList.clear();
            mServiceList.addAll(gatt.getServices());
            mNotificationBeans.clear();
            //TODO 将发现的蓝牙服务发送给Flutter
            mBluetoothManager.sendDiscoveredServices(mServiceList);

//            mThreadPools.execute(() -> {
//                enableNotification(LibreConst.UUID_LOGIN,
//                                   UUID.fromString("00002902-0000-1000-8000-00805F9B34FB"), true,
//                                   true);
//            });
        }

        @Override
        public void onCharacteristicRead(BluetoothGatt gatt,
                                         BluetoothGattCharacteristic characteristic, int status) {
            LogUtils.getInstance()
                    .log(TAG, "onCharacteristicRead: " + characteristic.getUuid() + ", status=" +
                            status);
            //TODO 读取数据
        }

        @Override
        public void onCharacteristicWrite(BluetoothGatt gatt,
                                          BluetoothGattCharacteristic characteristic, int status) {
            byte[] value = characteristic.getValue();
            String valueStr = ByteUtil.bytesToHexString(value);
            Log.d(TAG,
                  "onCharacteristicWrite: " + characteristic.getUuid() + ", valueStr=" + valueStr);
        }

        @Override
        public void onCharacteristicChanged(BluetoothGatt gatt,
                                            BluetoothGattCharacteristic characteristic) {
            processData(characteristic.getUuid(), characteristic.getValue());
        }

        @Override
        public void onDescriptorRead(BluetoothGatt gatt, BluetoothGattDescriptor descriptor,
                                     int status) {
            if (status == BluetoothGatt.GATT_SUCCESS) {
                LogUtils.getInstance().log(TAG, "onDescriptorRead success");
            } else {
                LogUtils.getInstance().log(TAG, "onDescriptorRead fail: " + status);
            }
        }

        @SuppressLint("MissingPermission")
        @Override
        public void onDescriptorWrite(BluetoothGatt gatt, BluetoothGattDescriptor descriptor,
                                      int status) {
            UUID uuid = descriptor.getCharacteristic().getUuid();
            if (status != BluetoothGatt.GATT_SUCCESS) {
                Log.d(TAG, "onDescriptorWrite " + uuid + " fail: " + status);
                return;
            }
            Log.d(TAG, "onDescriptorWrite " + uuid + " success");
            //TODO 将描述符写入结果返回给Flutter
            mBluetoothManager.sendDescriptorWriteResult(descriptor,status);

//            if (LibreConst.UUID_LOGIN.equals(uuid)) {
//                writeBleLogin();
//            }
        }

        @Override
        public void onMtuChanged(BluetoothGatt gatt, int mtu, int status) {
            LogUtils.getInstance().log(TAG, "onMtuChanged mtu=" + mtu + ", status=" + status);
        }
    };

    @Override
    public String[] supportedNameRegex() {
        return new String[]{".*ABBOTT.*"};
    }

    @SuppressLint("MissingPermission")
    @Override
    public void enableNotification(UUID characteristicUUID, UUID descriptorUUID, boolean enabled,
                                   boolean isNotify) {
        if (characteristicUUID == null) {
            return;
        }

        if (mBluetoothGatt == null) {
            LogUtils.getInstance().log(TAG, "enableNotification error: bluetoothGatt can't null");
            return;
        }

        mThreadPools.execute(() -> {
            BluetoothGattCharacteristic characteristic = null;
            for (BluetoothGattService service : mServiceList) {
                characteristic = service.getCharacteristic(characteristicUUID);
                if (characteristic != null && characteristic.getDescriptor(descriptorUUID) != null) {
                    break;
                }
            }

            if (characteristic != null && mBluetoothGatt != null) {
                boolean success = mBluetoothGatt.setCharacteristicNotification(characteristic, enabled);
                LogUtils.getInstance()
                        .log(TAG, "enableNotification: " + characteristic.getUuid() + " " + success);

                BluetoothGattDescriptor descriptor = characteristic.getDescriptor(descriptorUUID);
                if (descriptor != null) {
                    byte[] value;
                    if (enabled) {
                        if (isNotify) {
                            value = BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE;
                        } else {
                            value = BluetoothGattDescriptor.ENABLE_INDICATION_VALUE;
                        }
                    } else {
                        value = BluetoothGattDescriptor.DISABLE_NOTIFICATION_VALUE;
                    }
                    descriptor.setValue(value);
                    if(mBluetoothGatt != null) {
                        boolean flag = mBluetoothGatt.writeDescriptor(descriptor);
                        Log.d(TAG, "enableNotification writeDescriptor result = " + flag);
                    }
                    return;
                }

                Log.d(TAG, "enableNotification descriptor is null");
            }
        });
    }

    @SuppressLint("MissingPermission")
    @Override
    public void connect(BluetoothDevice device, boolean autoConnect) {
        if (mConnecting.compareAndSet(false, true)) {
            conphase = 1;
            mDevice = device;
            mBluetoothGatt =
                    device.connectGatt(mBluetoothManager.getContext(), autoConnect, mGattCallback, BluetoothDevice.TRANSPORT_LE);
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
        //TODO 向指定的characteristic写数据
        if (mBluetoothGatt == null) {
            Log.e(TAG, "writeCharacteristic fail, bluetoothGatt is null");
            return;
        }

        BluetoothGattService service = mBluetoothGatt.getService(serviceUuid);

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
        if (mBluetoothGatt != null) {
            mBluetoothGatt.writeCharacteristic(characteristic);
        }
    }

    @Override
    public void processData(UUID uuid, byte[] values) {
        LogUtils.getInstance()
                .log(TAG, "uuid=" + uuid + ", rawData:" + ByteUtil.bytesToHexString(values));

        StringBuilder rawDataTemp = new StringBuilder();
        for (byte item : values) {
            String temp = Integer.toHexString(item & 0xFF);
            if (temp.length() == 1) {
                temp = "0" + temp;
            }
            rawDataTemp.append(temp);
        }

        //todo 回传数据给Flutter
        mBluetoothManager.sendBluetoothData(uuid.toString(), rawDataTemp.toString());

//        if (LibreConst.UUID_LOGIN.equals(uuid)) {
//            if (conphase == 2) {
//                phase2(values);
//            } else if (conphase == 3) {
//                phase3(values);
//            }
//        } else if (LibreConst.UUID_GLU_DATA.equals(uuid)) {
//            int length = values.length;
//            if (length == 20) {
//                System.arraycopy(values, 0, packet, 0, 20);
//                pack1 = true;
//                pack2 = false;
//            } else if (length == 18) {
//                if (pack1) {
//                    System.arraycopy(values, 0, packet, 20, 18);
//                    pack2 = true;
//                }
//            } else if (length == 8) {
//                if (pack1 && pack2) {
//                    pack1 = false;
//                    pack2 = false;
//                    System.arraycopy(values, 0, packet, 38, 8);
//                    byte[] newPacket =
//                            Natives.V2(Gen2.GEN2_CMD_DECRYPT_BLE_DATA, tovalue, packet, null);
//
//                    if (newPacket != null) {
//                        Log.d(TAG, "ble data:  " + ByteUtil.bytesToHexString(newPacket));
//                        LibreParser.parseBleData(newPacket,
//                                                 YaPeiMeasureManager.getInstance().mCalibration);
//                    }
//                }
//            }
//        }
    }

    @Override
    public void notifyStateChange(BluetoothDevice device, BleDeviceState state, int status,
                                  int newState) {
        //todo
        mBluetoothManager.connectionStateChange(device, state, status, newState);
    }

    private int conphase = 0;
    private final long[] wrotepass = {0L, 0L};

    @SuppressLint("MissingPermission")
    private void writeBleLogin() {
        conphase = 2;
        byte[] bArr = new byte[1];
        bArr[0] = 32;
        Log.i(TAG, "write ble login");
        writeCharacteristic(LibreConst.UUID_SERVICE, LibreConst.UUID_LOGIN, bArr);
    }

//    @SuppressLint("MissingPermission")
//    private byte[] authenticateStream(byte[] bArr) {
//        int i = contactInt;
//        if (i > 0) {
//            Natives.V1(Gen2.GEN2_CMD_END_SESSION, i, null, null);
//            contactInt = 0;
//        }
//
////        String sensorUid = YaPeiMeasureManager.getInstance().getTagId();
////        String sensorAuth = mSnsr.getAuthCode();
//
////        byte[] Ew = ByteUtil.hexStringToBytes(sensorUid); //uid sensorident
//        byte[] Ew = YaPeiMeasureManager.getInstance().getTagId();
//        if (Ew == null) {
//            if (mBluetoothGatt != null) {
//                mBluetoothGatt.disconnect();
//            }
//            Log.e(TAG, " No tag id");
//            return null;
//        }
//        Log.i(TAG, "authenticateStream: tag id = " + ByteUtil.bytesToHexString(Ew));
//
//        String sensorAuth = YaPeiMeasureManager.getInstance().getLibre2Auth();
//        byte[] auth = ByteUtil.hexStringToBytes(sensorAuth);
//        if (auth == null) {
//            Log.e(TAG, "no auth");
//            if (mBluetoothGatt != null) {
//                mBluetoothGatt.disconnect();
//            }
//            return null;
//        }
//
//        Log.i(TAG, "authenticateStream: longKey = " + ByteUtil.bytesToHexString(auth));
//        int numb;
//        if (Gen2.newVersion) {
//            Log.d(TAG, "longKey len=" + auth.length);
//            if (auth.length == 12) {
//                numb = ((auth[11] << 8) | auth[10]) & 0xFFFF;
//            } else {
//                if (auth.length < 10) {
//                    wrotepass[1] = System.currentTimeMillis();
//                    if (mBluetoothGatt != null) {
//                        mBluetoothGatt.disconnect();
//                    }
//                    return null;
//                } else {
//                    numb = -1;
//                }
//            }
//        } else {
//            numb = 0;
//        }
//
//        byte[] bArr2 = new byte[bArr.length + 10];
//        System.arraycopy(auth, 0, bArr2, 0, 10);
//        System.arraycopy(bArr, 0, bArr2, 10, bArr.length);
//        byte[] bArr3 = new byte[19];
//        contactInt = authLastv1v2(31, Ew, bArr2, bArr3, numb);
//        Log.d(TAG, "authLastv1v2 contactInt = " + contactInt);
//        if (contactInt > 0) {
//            return bArr3;
//        }
//
//        wrotepass[1] = System.currentTimeMillis();
//        if (mBluetoothGatt != null) {
//            mBluetoothGatt.disconnect();
//        }
//        return null;
//    }

    //Libre2 鉴权
    public void authenticateStream(String data, String tagId, String sensorAuthKey,int contactInt) {
        if (contactInt > 0) {
            Natives.V1(Gen2.GEN2_CMD_END_SESSION, contactInt, null, null);
            contactInt = 0;
        }

        byte[] Ew = ByteUtil.hexStringToBytes(tagId);
        byte[] bArr = ByteUtil.hexStringToBytes(data);
        byte[] auth = ByteUtil.hexStringToBytes(sensorAuthKey);
        Log.e(TAG, "authenticateStream: tag id = " + ByteUtil.bytesToHexString(Ew));
        Log.e(TAG, "authenticateStream: longKey = " + ByteUtil.bytesToHexString(auth));
        int numb;
        if (Gen2.newVersion) {
            Log.d(TAG, "longKey len=" + auth.length);
            if (auth.length == 12) {
                numb = ((auth[11] << 8) | auth[10]) & 0xFFFF;
            } else {
                if (auth.length < 10) {
                    wrotepass[1] = System.currentTimeMillis();
                    mBluetoothManager.sendAuthenticateStreamResult(null,contactInt);
                    return;
                } else {
                    numb = -1;
                }
            }
        } else {
            numb = 0;
        }

        byte[] bArr2 = new byte[bArr.length + 10];
        System.arraycopy(auth, 0, bArr2, 0, 10);
        System.arraycopy(bArr, 0, bArr2, 10, bArr.length);
        byte[] bArr3 = new byte[19];
        contactInt = authLastv1v2(31, Ew, bArr2, bArr3, numb);
        Log.e(TAG, "authLastv1v2 contactInt = " + contactInt);
        if (contactInt > 0) {
            mBluetoothManager.sendAuthenticateStreamResult(bArr3,contactInt);
        } else {
            wrotepass[1] = System.currentTimeMillis();
            mBluetoothManager.sendAuthenticateStreamResult(null,contactInt);
        }
    }

    //Libre2 验证鉴权结果
    @Override
    public void checkContactInt(String data, int contactInt) {
        byte[] value = ByteUtil.hexStringToBytes(data);
        if (Gen2.v1check(contactInt, 1, value) != 0) {
            Natives.V1(Gen2.GEN2_CMD_END_SESSION, contactInt, null, null);
            contactInt = 0;
        }
        mBluetoothManager.sendCheckContactIntResult(contactInt);
    }

    @Override
    public void parseGluData(String data, int contactInt, CalibrationInfo calibrationInfo,int sensorType,int activeTimeSeconds, double lastMeasureValue) {
        byte[] value = ByteUtil.hexStringToBytes(data);
        byte[] newPacket = Natives.V2(Gen2.GEN2_CMD_DECRYPT_BLE_DATA, contactInt, value, null);

        if (newPacket != null && calibrationInfo != null) {
            Log.d(TAG, "ble data = " + ByteUtil.bytesToHexString(newPacket));
            List<GlucoseValue> glucoseValueList = LibreParser.parseBleDataCorrect(newPacket, calibrationInfo,activeTimeSeconds,lastMeasureValue);
            mBluetoothManager.sendParseGlucoseResult(glucoseValueList,sensorType);
        }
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
    public void correctGluCose(double[] originalValues, double[] prevOriginalValues, double prevGlucoseVal,double mK2,int preIndex,String addition) {
    }

    private int authLastv1v2(int i, byte[] bArr, byte[] bArr2, byte[] bArr3, int numb) {
        int P1res = Natives.V1(Gen2.GEN2_CMD_GET_AUTH_CONTEXT, numb, bArr, null);
        if (P1res < 0) {
            return P1res;
        }

        byte[] bArr4 = new byte[2];
        bArr4[0] = 1;
        bArr4[1] = (byte) i;
        byte[] P2res = Natives.V2(Gen2.GEN2_CMD_GET_BLE_AUTHENTICATED_CMD, P1res, bArr4, bArr2);
        if (P2res == null) {
            Gen2.errorP1(P1res);
            return -99;
        }
        System.arraycopy(P2res, 0, bArr3, 0, P2res.length);
        return P1res;
    }

    @SuppressLint("MissingPermission")
    public final void phase2(byte[] value) {
//        if (value.length != 14) {
//            Log.e(TAG, " phase2 wrong " + Arrays.toString(value));
//            if (mBluetoothGatt != null) {
//                mBluetoothGatt.disconnect();
//            }
//            return;
//        }
//
//        try {
//            byte[] a = authenticateStream(value);
//            if (a == null) {
//                Log.e(TAG, " phase2 wrong (a == null)");
//                if (mBluetoothGatt != null) {
//                    mBluetoothGatt.disconnect();
//                }
//                return;
//            }
//
//            Log.i(TAG, "phase2 write " + ByteUtil.bytesToHexString(a));
//            writeCharacteristic(LibreConst.UUID_SERVICE, LibreConst.UUID_LOGIN, a);
//            conphase = 3;
//        } catch (Exception e) {
//            Log.e(TAG, "streamingUnlock failed");
//            wrotepass[1] = System.currentTimeMillis();
//            if (mBluetoothGatt != null) {
//                mBluetoothGatt.disconnect();
//            }
//        }
    }

    private void contactIntZero(int i) {
//        Natives.V1(Gen2.GEN2_CMD_END_SESSION, i, null, null);
//        contactInt = 0;
    }

    @SuppressLint("MissingPermission")
    public final void phase3(byte[] value) {
//        int i;
//        if (value.length == 7) {
//            System.arraycopy(value, 0, buf25, 0, value.length);
//        } else {
//            if (value.length == 18) {
//                System.arraycopy(value, 0, buf25, 7, value.length);
//                if (Gen2.v1check(contactInt, 1, buf25) != 0) {
//                    contactIntZero(contactInt);
//                    i = 0;
//                } else {
//                    i = contactInt;
//                }
//
//                tovalue = i;
//                if (i <= 0) {
//                    wrotepass[1] = System.currentTimeMillis();
//                    Log.e(TAG, " Error creating session context");
//                    if (mBluetoothGatt != null) {
//                        mBluetoothGatt.disconnect();
//                    }
//                    return;
//                }
//                Log.i(TAG, "phase3 Gen2 session " + i);
//                conphase = 4;
//
//                enableNotification(LibreConst.UUID_GLU_DATA, LibreConst.UUID_DESCRIPTOR, true,
//                                   true);
//            } else {
//                wrotepass[1] = System.currentTimeMillis();
//                Log.e(TAG, " Erroneous response length " + value.length);
//                if (mBluetoothGatt != null) {
//                    mBluetoothGatt.disconnect();
//                }
//            }
//        }
    }
}
