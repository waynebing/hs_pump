# EaglenosCMP SDK Integration and Interaction Guide

## 1. Overview

- SDK is designed for iOS platform, minimum support iOS 12.0 and above.
- This document applies to CMP (CGM/CLM continuous monitoring) device integration and interaction.

---

## 2. Project Integration (Link)

### 2.1 Import Framework
1. Drag EaglenosCore.xcframework and EaglenosCMP.xcframework into your project.
2. In files where you need to use them:
```swift
import EaglenosCore
import EaglenosCMP
```

### 2.2 System/Permission Configuration
Add the following key-value pairs in Info.plist (at least one):
- NSBluetoothAlwaysUsageDescription: Explain why your App needs to use Bluetooth.

## 3. EgBLEManager Basic Usage

### 3.1 Bluetooth State Monitoring

- Monitor Bluetooth state changes (enum: CBManagerState)
```swift
// Returns current Bluetooth state (enum: CBManagerState)
EgBLEManager.shared.setBluetoothStateCallback { [weak self] (state: CBManagerState) in
    switch state {
    case .poweredOn:
        // Bluetooth is enabled, can start scanning
        EgBLEManager.shared.startScan(options: nil)
    case .poweredOff:
        // Bluetooth is disabled, pause scanning
        EgBLEManager.shared.stopScan()
    default:
        break
    }
}
```

### 3.2 Device Discovery and Monitoring
- Start searching for nearby devices
```swift
// Start scanning devices (can configure scan options)
// EgScanOptions scan options (optional)
// serviceUUIDs: Specify service String list to scan (optional) For background scanning, you can set the following two UUIDs
// var options = EgScanOptions()
// options.serviceUUIDs = [CBUUID(string: "0000000a-0000-1000-8000-00805f9b34fb"), CBUUID(string: "00001822-0000-1000-8000-00805f9b34fb")]
// protocolTypeFilter: Specify protocol type list to scan (optional)
// deviceNameFilter: Specify device name list to scan (optional)
EgBLEManager.shared.startScan(options: nil)
```

- Stop searching for nearby devices
```swift
EgBLEManager.shared.stopScan()
```

- Monitor discovered devices
```swift
// Register scan result callback (called for each discovered device)
EgBLEManager.shared.setScanCallback { device, error in
    if let err = error {
        return
    }
    guard let dev = device else { return }
    if dev.protocolType == .eaglenosCMP {
        // CMP device EgCmpDevice
        let cmpDevice = dev as! EgCmpDevice
        print("CMP device discovered:", cmpDevice.name ?? "-")
    }
}
```

- Global device connection state monitoring
```swift
// Returns device with state changes
EgBLEManager.shared.setConnectionStatusCallback { [weak self] (device: EgDevice, error: EgError?) in
    if let err = error {
        return
    }
    // Handle device connection state changes (e.g., connection successful)
    print("Device connection state:", device.connectionState)
}
```

## 4. CGM/CLM Device Interaction

Note: The following operations need to be called on the EgCmpDevice instance obtained after device discovery.

- Set authentication credentials
```swift
// Set authentication credentials
// If you need to get algorithm Code and compensation coefficient K2 from Eaglenos server, this is required
// If you save algorithm Code and compensation coefficient K2 yourself, this is not required
EgBLEManager.shared.configAuthKey(apiSecret: "apiSecret", apiKey: "apiKey")
```

- Connect device
```swift
// Connect device
// sn: Device serial number (optional)
// If using Eaglenos server to get algorithm Code, SN is required
// If you save algorithm Code yourself, SN is not required, can pass nil
// autoReconnect: Whether to auto-reconnect (default true)
cmpDevice.connect(sn: sn, autoReconnect: true)
```

- Disconnect device
```swift
// Disconnect device
cmpDevice.disconnect()
```

- Monitor connection state changes
```swift
// Monitor connection state changes
cmpDevice.setConnectionStateChangedCallback { [weak self] state, error in
    switch state {
    case .connected:
        // Connected
        break
    case .disconnected:
        // Disconnected
        break
    default:
        break
    }
}
```

- Subscribe to real-time/historical data
```swift
// Subscribe to real-time and historical data (device must be connected first)
// opCode: Operation code (real-time data: streamRealtimeData, historical data: streamHistoricalData)
// resultList: [EgCmpRawResultModel] Data list
// EgCmpRawResultModel    originalValue: Raw data value timeOffset: Time offset (can get latest offset interval via requestMeasurementInterval)  status: Current value status
// Data time = startTime(device startup time) + timeOffset * intervalSeconds(sampling interval)
cmpDevice.onActiveReportBlock = { [weak self] opCode, resultList in
    switch opCode {
      case .streamRealtimeData:
        // Real-time data
        for result in resultList {
          print("Real-time data: \(result.originalValue), time offset: \(result.timeOffset) status: \(result.status?.description ?? "")")
        }
        break
      case .streamHistoricalData:
        // Historical data
        for result in resultList {
          print("Historical data: \(result.originalValue), time offset: \(result.timeOffset) status: \(result.status?.description ?? "")")
        }
        break
      default:
        break
    }
}
```

- Get device status
```swift
// Get device status
// Success: EgCmpDeviceStatusModel
// timeOffset: Current latest data offset point
// firstMeasurementAfterReset: First measurement offset after last reset (default 0)
// resetSource: Activation method
cmpDevice.requestDeviceStatus { [weak self] status, error in
    if let err = error {
        print("Failed to get device status:", err)
        return
    }
    guard let status = status else { return }
    // Handle device status (e.g., battery level, connection state, etc.)
    print("offset=\(status.timeOffset) resetFirst=\(status.firstMeasurementAfterReset) src=\(status.resetSource)")
}
```

- Get device start time (for mapping historical data absolute time)
```swift
// Get device start time (with timezone info), used to map timeOffset to specific time:
cmpDevice.requestStartTime(timeZone: .current) { timeModel, error in
    if let err = error {
        print("Failed to get start time:", err)
        return
    }
    guard let timeModel = timeModel else { return }
    let fmt = DateFormatter()
    fmt.dateFormat = "yyyy-MM-dd HH:mm:ss"
    fmt.timeZone = .current
    print("Device start time=\(fmt.string(from: timeModel.startTime))")
    // Please call requestMeasurementInterval to get sampling interval
}
```

- Get device runtime (seconds)
```swift
// Get device runtime (seconds)
cmpDevice.requestRuntime { seconds, error in
    if let err = error {
        print("Failed to get runtime:", err)
        return
    }
    let minutes = Int(seconds) / 60
    print("Device runtime: \(Int(seconds)) seconds (approximately \(minutes) minutes)")
}
```

- Get sampling interval (seconds)
```swift
// Get sampling interval (seconds)
cmpDevice.requestMeasurementInterval { interval, error in
    if let err = error {
        print("Failed to get sampling interval:", err)
        return
    }
    print("Sampling interval: \(interval) seconds")
}
```

- Read current algorithm parameters
```swift
// Read current algorithm parameters
// Success: EgCmpAlgorithmModel: k1/b1/t1/kv/bo/tc/e1/k1Flag
cmpDevice.requestAlgorithmStruct { algo, error in
    if let err = error {
        print("Failed to read algorithm parameters:", err)
        return
    }
    guard let algo = algo else { return }
    print("Device algorithm parameters: \(algo)")
}
```

- Write algorithm parameters
```swift
// Write algorithm parameters
// Prerequisite: If algorithm comes from Eaglenos server, please call EgCGMUtil.getAlgorithmCode first
// If algorithm Code comes from other sources, please get it yourself and write it on first connection
cmpDevice.writeAlgorithmStruct(algo) { isOK, error in
    if let err = error {
        print("Failed to write algorithm parameters:", err)
        return
    }
    print(isOK ? "Algorithm parameters written successfully" : "Failed to write algorithm parameters")
}
```

- Request firmware version
```swift
// Request firmware version
// Success: Version string (e.g., "1.0.2.0")
cmpDevice.requestFirmwareVersion { versionStr, error in
    if let err = error {
        print("Failed to get firmware version:", err)
        return
    }
    guard let versionStr = versionStr else { return }
    print("Firmware version: \(versionStr)")
}
```

- Request historical data
```swift
// Note: This does not directly return historical data list, but reports through onActiveReportBlock(.streamHistoricalData, ...)
// Get all historical data from specified offset onwards (including the offset)
let offset = 120 // For example, get history starting from the 120th sample
cmpDevice.requestHistoricalData(from: offset) { isOK, error in
    if let err = error {
        print("Failed to write historical offset:", err)
        return
    }
    print(isOK ? "Historical offset written, waiting for historical stream report and aggregation result…" : "Failed to write historical offset")
}
```

- Calculate glucose value
```swift
// Prerequisite: EgBLEManager.shared.configAuthKey(apiSecret:apiKey:) has been called to set API credentials, and device is connected successfully
// currentValues is the current batch raw values (with timeOffset)
// previousValues is the raw values of up to 6 time points before the first point offset of current batch
// If the first point offset of currentValues is less than 7, previousValues can have less than 6 points; if greater than or equal to 7, previousValues must have 6 time points
// preGluValue is the glucose value of the previous time point
// timeIndex is the Index of the data point before the input data (required)
// Note: This method automatically fetches compCoeff (compensation coefficient) and addition (algorithm additional parameter) from the server internally
let currentValues: [EgCmpRawResultModel] = [
    EgCmpRawResultModel(originalValue: 1.23, timeOffset: 100),
    EgCmpRawResultModel(originalValue: 1.26, timeOffset: 101),
    EgCmpRawResultModel(originalValue: 1.28, timeOffset: 102)
]
let previousValues: [Double] = [5.6, 5.7, 5.5, 5.4, 5.6, 5.8]
let preGluValue: Double = 5.7
let timeIndex: Int = 99

cmpDevice.convertGlucoseValues(currentValues: currentValues,
                               previousValues: previousValues,
                               preGluValue: preGluValue,
                               timeIndex: timeIndex) { gluList, error in
    if let err = error {
        print("Failed to calculate glucose value:", err)
        return
    }
    guard let gluList = gluList else { return }
    for g in gluList {
        print("Glucose: \(g.gluValue) mmol/L, offset=\(g.timeOffset)")
    }
}
```

## 5. CGM Utility Methods (No Device Connection Required)

EgCGMUtil provides local utility methods related to glucose, suitable for trend calculation or converting raw values to glucose values on the application side (without directly calling device interfaces).

- Calculate glucose trend
```swift
// Calculate glucose trend slope and type
// Input: valueList is glucose value list (unit mmol/L), at least 4 values;
// Logic: When count is greater than 4, calculate one trend result for every 4 values using sliding window;
// Returns: Result<[EgGluTrendResult], EgError>
// EgGluTrendResult: { slope: Double? Slope (mmol/L per minute), trendType: EgGlucoseTrend }
let values: [Double] = [6.1, 6.3, 6.6, 6.9, 7.2, 7.4] // Example glucose sequence (unit mmol/L)
EgCGMUtil.getGluTrendSlopeAndType(valueList: values) { results, error in
    if let error = error {
        print("Trend calculation failed:", error)
        return
    }
    guard let results = results else { return }
    for (idx, r) in results.enumerated() {
        print("Trend[\(idx)] slope=\(r.slope ?? 0) mmol/L/min, type=\(r.trendType)")
    }
}
```

- Convert raw value to glucose value
```swift
// Convert raw value to glucose value
// currentValues is the current batch raw values (with timeOffset)
// previousValues is the raw values of up to 6 time points before the first point offset of current batch
// If the first point offset of currentValues is less than 7, previousValues can have less than 6 points; if greater than or equal to 7, previousValues must have 6 time points
// preGluValue is the glucose value of the previous time point
// compCoeff is the compensation coefficient, default 1.0
// timeIndex is the Index of the data point before the input data (required)
// addition is the algorithm additional parameter (optional, mainly used by algorithm 2, ineffective for algorithm 1)
let currentValues: [EgCmpRawResultModel] = [
    EgCmpRawResultModel(originalValue: 1.23, timeOffset: 100),
    EgCmpRawResultModel(originalValue: 1.26, timeOffset: 101),
    EgCmpRawResultModel(originalValue: 1.28, timeOffset: 102)
]
let previousRawValues: [Double] = [5.6, 5.7, 5.5, 5.4, 5.6, 5.8] // Raw values of first 6 points, not glucose values
let lastGluValue: Double = 5.7 // Glucose value of previous time point
let timeIndex: Int = 99 // Index of the data point before the input data (required)

if let gluList = EgCGMUtil.convertGlucoseValues(currentValues: currentValues,
                                                previousValues: previousRawValues,
                                                preGluValue: lastGluValue,
                                                compCoeff: 1.0,
                                                timeIndex: timeIndex,
                                                addition: nil) {
    for g in gluList {
        print("Glucose: \(g.gluValue) mmol/L, offset=\(g.timeOffset)")
    }
} else {
    print("Raw value conversion failed: previousValues count insufficient or invalid input")
}

// Tip: Glucose time point can be mapped to absolute time via: start time(startTime) + timeOffset * sampling interval(seconds).
// Can combine with requestStartTime/timeZone and requestMeasurementInterval mentioned above to get mapping parameters.
```

- Get compensation coefficient
```swift
// Get device compensation coefficient (compCoeff) and algorithm additional parameter (addition)
// Prerequisite: EgBLEManager.shared.configAuthKey(apiSecret:apiKey:) has been called to set API credentials
// Input: connCode Device connection code (string)
// Returns: ApiCompCoeffData { gluK: Double compensation coefficient, addition: String? algorithm additional parameter }
EgCGMUtil.getCompCoeff(connCode: "YOUR_CONN_CODE") { result, error in
    if let error = error {
        print("Failed to get compensation coefficient:", error)
        return
    }
    print("Compensation coefficient=\(result.gluK), addition=\(result.addition ?? "")")
}
```

- Get algorithm code
```swift
// Get device algorithm parameter Code (fetched by SN from Eaglenos server) includes connCode: String? Connection code
// Prerequisite: EgBLEManager.shared.configAuthKey(apiSecret:apiKey:) has been called to set API credentials
// If you save algorithm parameters yourself, you can skip this method
EgCGMUtil.getAlgorithmCode(snCode: "YOUR_SN_CODE") { algo, err in
    if let err = err {
        print("Failed to get algorithm parameters: \(err)")
        return
    }
    if let algo = algo {
        // Output parameter details
        print("k1=\(algo.k1), b1=\(algo.b1), t1=\(algo.t1), kv=\(algo.kv), bo=\(algo.bo), tc=\(algo.tc), e1=\(algo.e1), k1Flag=\(algo.k1Flag)")
    } else {
        print("No algorithm parameters returned")
    }
}
```

- Convert algorithm code
```swift
// Convert server-provided algorithm code to format writable to device
// connCode can be nil
let apiAlgo = ApiAlgorithmData(k1: k1, b1: b1, t1: t1, kv: kv, b0: bo, tc: tc, e1: e1)
let algo = EgCGMUtil.convertApiDataToAlgorithmCode(apiAlgo)
```
- Get device connection code
```swift
// Get device connection code Code (fetched by SN from Eaglenos server)
// Prerequisite: EgBLEManager.shared.configAuthKey(apiSecret:apiKey:) has been called to set API credentials
// If you save connection code yourself, you can skip this method
EgCGMUtil.getConnCode(snCode: "YOUR_SN_CODE") { connCode, err in
    if let err = err {
        print("Failed to get connection code: \(err)")
        return
    }
    print("Connection code retrieved successfully: \(connCode)")
}
```

## 6. Public Classes, Structures and Field Descriptions

Description: This section lists property descriptions of public classes and structures
 
 - Class EgBLEManager (Bluetooth manager, singleton)
```swift
  discoveredDevices: [EgDevice] (private set) Currently scanned device list.
  bluetoothState: CBManagerState Current Bluetooth state.
```

 - Class EgDevice (Device base class)
```swift
  identifier: String Device unique identifier (iOS-specific).
  name: String? Device name.
  rssi: Int Signal strength.
  protocolType: EgProtocolType Protocol type.
  deviceType: EgDeviceType Device type.
  autoReconnect: Bool Whether to auto-reconnect (only for abnormal disconnection).
  connectionState: EgDeviceConnectionState (private set) Current connection state.
  isConnected: Bool Whether connected (computed property).
  connectionCode: String? Connection code.
```

 - Class EgCmpDevice (CMP device, inherits EgDevice)
```swift
  serialNumber: String? Device serial number (set by user).
  onActiveReportBlock: ((EgCmpOpcode, [EgCmpRawResultModel]) -> Void)? Active report callback (real-time/historical).
```

 - Structure EgScanOptions (Scan options)
```swift
  serviceUUIDs: [String]? Specify service String list to scan (nil means unlimited).
  protocolTypeFilter: EgProtocolType? Protocol type filter (nil means unlimited).
  deviceNameFilter: [String]? Device name keyword filter (nil means unlimited).
```

 - Structure EgCmpAlgorithmModel (Algorithm parameters, 14 bytes)
```swift
  k1: Int
  b1: Int
  t1: Int
  kv: Int
  bo: Int
  tc: Int
  e1: Int
  k1Flag: Int
```

 - Structure EgCmpRawResultModel (CMP raw data item)
```swift
  originalValue: Double Raw value.
  timeOffset: Int Data time offset (point sequence).
  status: EgCmpMeasurementStatus? Current value status.
```

 - Structure EgCmpDeviceStatusModel (CMP device status)
```swift
  timeOffset: UInt16 Current latest data offset point.
  firstMeasurementAfterReset: UInt16 First measurement offset after last reset.
  resetSource: EgCmpResetSource Device activation/reset source.
```

 - Structure EgCgmGluResultModel (CMP glucose result)
```swift
  gluValue: Double Glucose value (mmol/L).
  timeOffset: Int Corresponding time offset point.
```

 - Structure EgCmpTimeModel (CMP device start time)
```swift
  startTime: Date Start time.
```

 - Structure EgGluTrendResult (Glucose trend result)
```swift
  slope: Double? Trend slope (mmol/L/min).
  trendType: EgGlucoseTrend Trend type.
```

---

## 7. Enumeration Types and Enumeration Value Descriptions

Description: The following are all SDK public enumeration types, listing all enumeration values and meanings
 
 - Enum EgDeviceConnectionState (Device connection state)
```swift
  disconnected: Disconnected.
  connecting: Connecting (physical connection or services not ready).
  connected: Connected (services ready, can communicate).
  disconnecting: Disconnecting.
```

 - Enum EgProtocolType (Protocol type)
```swift
  eaglenosCMP: CMP device (continuous monitoring).
  eaglenosEN: EN device (test strip).
  unknown: Unknown device type.
```

 - Enum EgDeviceType (Device type)
```swift
  eaglenosCGM: CGM device (glucose).
  eaglenosCLM: CLM device (lactate).
  unknown: Unknown device type.
```

 - Enum EgResponseStatus (Response status code, RawValue: Int)
```swift
  success = 0x00: Success.
  crcError = 0x01: CRC check error.
  repeatFrame = 0x02: Repeat frame.
  systemBusy = 0x03: System busy.
  dataFormatError = 0x04: Data format error.
  timeout = -2: Timeout.
  unknown = -1: Unknown/unmapped status.
```

 - Enum EgCmpResetSource (CGM reset source, RawValue: UInt8)
```swift
  none = 0x00: No reset occurred.
  hardwareWake = 0x01: Hardware/Hall wake.
  batteryWake = 0x02: Battery wake.
  softwareWake = 0x03: Software wake.
  unknown = 0xFF: Unknown/reserved.
```

 - Enum EgGlucoseTrend (Glucose trend type, RawValue: Int)
```swift
  stable = 0: Stable (rate of change < 0.06 mmol/L/min).
  rapidRise = 1: Rapid rise (> 0.11 mmol/L/min).
  rise = 2: Rise (0.06..0.11 mmol/L/min).
  decline = 3: Decline (-0.11..-0.06 mmol/L/min).
  rapidDecline = 4: Rapid decline (< -0.11 mmol/L/min).
  invalidOrHidden = 5: Invalid or cannot calculate.
```

## 8. Reference Example Entries

- Scan and connect: `EaglenosBLE/EaglenosBLE/ViewController.swift`
- CMP device demo: `EaglenosBLE/EaglenosBLE/CMPDeviceViewController.swift`
- Public API demo: `EaglenosBLE/EaglenosBLE/PublicAPIsTestViewController.swift`

The above examples include complete UI, interaction and log output, which can help you quickly understand the full process from scanning to interaction. You can directly copy relevant snippets to your own project and modify them according to your business logic.

---

