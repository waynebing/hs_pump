package com.hesi.care.ble.adapter;

import com.hesi.care.ble.base.BluetoothManager;
import com.hesi.care.ble.base.DeviceAdapter;

public class BiochemicalFactory extends DeviceAdapter.Factory {
    private BiochemicalFactory(BluetoothManager bleManager) {
        super(bleManager);
    }

    public static BiochemicalFactory create(BluetoothManager bleManager) {
        return new BiochemicalFactory(bleManager);
    }

    @Override
    public DeviceAdapter build() {
        return new BiochemicalAdapter(mBleManager);
    }
}