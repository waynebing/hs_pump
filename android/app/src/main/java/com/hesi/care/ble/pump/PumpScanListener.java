package com.hesi.care.ble.pump;

import android.bluetooth.le.ScanResult;

/**
 * uAP_550S 泵扫描结果回调（由 {@link com.hesi.care.ble.base.BluetoothManager#startPumpScan()} 分发）。
 */
public interface PumpScanListener {

    void onPumpScanResult(ScanResult result);

    default void onPumpScanStopped() {}

    default void onPumpScanFailed(int errorCode) {}
}
