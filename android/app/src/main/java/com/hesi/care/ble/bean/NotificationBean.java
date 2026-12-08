package com.hesi.care.ble.bean;

import android.bluetooth.BluetoothGattCharacteristic;

import androidx.annotation.NonNull;

public class NotificationBean implements Cloneable {
    private BluetoothGattCharacteristic characteristic;

    private boolean isNotify;

    public NotificationBean(BluetoothGattCharacteristic characteristic, boolean isNotify) {
        this.characteristic = characteristic;
        this.isNotify = isNotify;
    }

    public BluetoothGattCharacteristic getCharacteristic() {
        return characteristic;
    }

    public boolean isNotify() {
        return isNotify;
    }

    @NonNull
    @Override
    protected NotificationBean clone() throws CloneNotSupportedException {
        return (NotificationBean) super.clone();
    }
}
