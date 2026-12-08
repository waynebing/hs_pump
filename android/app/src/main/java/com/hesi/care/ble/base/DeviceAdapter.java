package com.hesi.care.ble.base;

import android.bluetooth.BluetoothDevice;

import com.hs.librex.CalibrationInfo;

import java.util.List;
import java.util.UUID;

public interface DeviceAdapter {
    abstract class Factory {
        protected BluetoothManager mBleManager;

        public Factory(BluetoothManager bleManager) {
            mBleManager = bleManager;
        }

        public abstract DeviceAdapter build();
    }

    /**
     * 设备适配
     *
     * @return 适配规则
     */
    String[] supportedNameRegex();

    /**
     * 打开或关闭characteristic
     *
     * @param characteristicUUID 需要操作的characteristic UUID
     * @param descriptorUUID 需要操作的descriptor UUID
     * @param enabled          true--打开，false--关闭
     */
    void enableNotification(UUID characteristicUUID, UUID descriptorUUID, boolean enabled, boolean isNotify);

    /**
     * 连接指定的蓝牙设备
     *
     * @param device      需要连接的蓝牙设备
     * @param autoConnect true--自动连接
     */
    void connect(BluetoothDevice device, boolean autoConnect);

    /**
     * 判断当前设备正在连接中
     * @return true--正在连接中
     */
    boolean isConnecting();

    /**
     * 判断当前蓝牙设备是否是连接状态
     *
     * @return true--连接状态
     */
    boolean isConnected();

    /**
     * 返回当前已连接设备
     *
     * @return device
     */
    BluetoothDevice getConnectedDevice();

    /**
     * 断开当前连接
     */
    void disconnect();

    /**
     * 发现当前连接的设备服务
     */
    void discoverServices();

    /**
     * 释放资源
     */
    void release();

    /**
     * 读指定的characteristic
     *
     * @param serviceUuid        characteristic所属service的uuid
     * @param characteristicUuid characteristic的uuid
     */
    void readCharacteristic(UUID serviceUuid, UUID characteristicUuid);

    /**
     * 向指定的characteristic写数据
     *
     * @param serviceUuid        characteristic所属service的uuid
     * @param characteristicUuid characteristic的uuid
     * @param data               需要写入的数据
     */
    void writeCharacteristic(UUID serviceUuid, UUID characteristicUuid, byte[] data);

    /**
     * 处理对端蓝牙设备回传的数据
     *
     * @param uuid    回传数据characteristic的uuid
     * @param rawData 回传的数据
     */
    void processData(UUID uuid, byte[] rawData);

    /**
     * 通知连接状态变化
     *
     * @param device 设备
     * @param state  状态
     */
    void notifyStateChange(BluetoothDevice device, BleDeviceState state, int status, int newState);

    //Libre2 鉴权
    void authenticateStream(String data, String tagId, String sensorAuthKey,int contactInt);

    //Libre2 验证鉴权结果
    void checkContactInt(String data, int contactInt);

    //Libre2 解析血糖结果
    void parseGluData(String data, int contactInt, CalibrationInfo calibrationInfo,int sensorType, int activeTimeSeconds, double lastMeasureValue);

    void bleRequestMtu(int mtu);

    void correctGluCose(double[] originalValues, double[] prevOriginalValues, double prevGlucoseVal,double mK2,int preIndex, String addition);
}
