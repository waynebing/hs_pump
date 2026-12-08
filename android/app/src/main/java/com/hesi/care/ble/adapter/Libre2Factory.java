package com.hesi.care.ble.adapter;

import com.hesi.care.ble.base.BluetoothManager;
import com.hesi.care.ble.base.DeviceAdapter;

public class Libre2Factory extends DeviceAdapter.Factory {
    private Libre2Factory(BluetoothManager bleManager) {
        super(bleManager);
    }

    public static Libre2Factory create(BluetoothManager bleManager) {
        return new Libre2Factory(bleManager);
    }

    @Override
    public DeviceAdapter build() {
        return new Libre2Adapter(mBleManager);
    }
}