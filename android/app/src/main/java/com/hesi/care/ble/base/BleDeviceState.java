package com.hesi.care.ble.base;

public enum BleDeviceState {
    STATE_DISCONNECTED(0), STATE_CONNECTING(1), STATE_CONNECTED(2), STATE_DISCONNECTING(3);

    private int mState;

    BleDeviceState(int state) {
        mState = state;
    }
}
