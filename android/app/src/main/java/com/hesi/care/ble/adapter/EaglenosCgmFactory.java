package com.hesi.care.ble.adapter;

import com.hesi.care.ble.base.BluetoothManager;
import com.hesi.care.ble.base.DeviceAdapter;

public class EaglenosCgmFactory extends DeviceAdapter.Factory {
    private EaglenosCgmFactory(BluetoothManager bleManager) {
        super(bleManager);
    }

    public static EaglenosCgmFactory create(BluetoothManager bleManager) {
        return new EaglenosCgmFactory(bleManager);
    }

    @Override
    public DeviceAdapter build() {
        return new EaglenosCgmAdapter(mBleManager);
    }
}