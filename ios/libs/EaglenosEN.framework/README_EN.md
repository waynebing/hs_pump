# EaglenosEN SDK Integration and Interaction Guide

## 1. Overview

- SDK is designed for iOS platform, minimum support iOS 12.0 and above.
- This document applies to EN (test strip) device integration and interaction.

---

## 2. Project Integration (Link)

### 2.1 Import Framework
1. Drag EaglenosCore.xcframework and EaglenosEN.xcframework into your project.
2. In files where you need to use them:
```swift
import EaglenosCore
import EaglenosEN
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
    if dev.protocolType == .eaglenosEN {
        // EN device EgENDevice
        let enDevice = dev as! EgENDevice
        print("EN device discovered:", enDevice.name ?? "-")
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

## 4. EN Device Interaction

Note: The following operations need to be called on the EgENDevice instance obtained after device discovery.

- Connect device
```swift
// Connect device
// autoReconnect: Whether to auto-reconnect (default true)
enDevice.connect(autoReconnect: true)
```

- Disconnect device
```swift
// Disconnect device
enDevice.disconnect()
```

- Monitor connection state changes
```swift
// Monitor connection state changes
enDevice.setConnectionStateChangedCallback { [weak self] state, error in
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

- Subscribe to real-time data
```swift
// Subscribe to EN device active reports (real-time data)
enDevice.onActiveReportBlock = { [weak self] report in
    // Iterate through multiple measurement records in this report
    for m in report.measurementData {
        // Timestamp (device-side 7-byte time), can be converted to Date and formatted
        if let d = m.timestamp?.date {
            let fmt = DateFormatter(); fmt.dateFormat = "yyyy-MM-dd HH:mm:ss"; fmt.timeZone = .current
            print("Time=\(fmt.string(from: d)) ID=\(m.id) Sequence=\(m.dataNumber)")
        }
        // Each record may contain multiple indicator readings (e.g., glucose/lactate, etc.)
        for r in m.readings {
            // Read parsed value (already processed with default decimal places for indicator)
            let value = r.getValue()
            print("Indicator type: \(r.type), Value: \(value), Unit: \(r.unit), Meal status: \(r.mealStatus?.rawValue ?? 0xFF)")
        }
    }
}
```

- Read hardware version
```swift
// Success: Returns hardware version string (e.g., "1.0.0")
enDevice.requestHardwareVersion { hw, err in
    if let err = err {
        print("Failed to read hardware version:", err)
        return
    }
    guard let hw = hw else { return }
    print("Hardware version=\(hw)")
}
```

- Read firmware version
```swift
// Success: Returns firmware version string (e.g., "1.0.2.0")
enDevice.requestSoftwareVersion { sw, err in
    if let err = err {
        print("Failed to read firmware version:", err)
        return
    }
    guard let sw = sw else { return }
    print("Firmware version=\(sw)")
}
```

- Read device time
```swift
// Returns Date 
enDevice.requestDeviceTime { date, err in
    if let err = err {
        print("Failed to read device time:", err)
        return
    }
    guard let date = date else { return }
    let fmt = DateFormatter()
    fmt.dateFormat = "yyyy-MM-dd HH:mm:ss"
    fmt.timeZone = .current
    print("Device time=\(fmt.string(from: date))")
}
```

- Set device time
```swift
// Use current system time to set device time (can also pass specific Date)
enDevice.setDeviceTime(Date()) { isOK, err in
    if let err = err {
        print("Failed to set device time:", err)
        return
    }
    print(isOK ? "Device time set successfully" : "Failed to set device time")
}
```

- Read serial number
```swift
// Some devices do not support this
// Success: Returns device serial number string
enDevice.requestSerialNumber { sn, err in
    if let err = err {
        print("Failed to read serial number:", err)
        return
    }
    guard let sn = sn else { return }
    print("Serial number=\(sn)")
}
```

- Query total record count for indicator
```swift
// Parameter description:
// indicator Indicator type (glucose=glucose, lactate=lactate, ketone=ketone, cho, hb, hct, cre, egfr, nu)
// model Data mode (default .test_model, depends on device firmware)
// userId User ID range 0..2000 (0 means device does not distinguish user profiles)
enDevice.requestTotalDataCount(for: .glucose, model: .test_model, userId: 0) { count, err in
    if let err = err {
        print("Failed to query total count:", err)
        return
    }
    print("Total count=\(count)")
}
```

- Query data for specific ID
```swift
// Parameter description:
// indicator Indicator type (glucose=glucose, lactate=lactate, ketone=ketone, cho, hb, hct, cre, egfr, nu)
// model Data mode (default .test_model, depends on device firmware)
// userId User ID range 0..2000 (0 means device does not distinguish user profiles)
// id Starts from 1; some old firmware id=0 represents "latest"
enDevice.requestSpecificIdData(for: .glucose, id: 1, model: .test_model, userId: 0) { report, err in
    if let err = err {
        print("Failed to query specific ID:", err)
        return
    }
    guard let r = report else { print("No data"); return }
    print("Specific ID data: start=\(r.startId) end=\(r.endId) count=\(r.measurementData.count)")
}
```

- Query latest record
```swift
// Parameter description:
// indicator Indicator type (glucose=glucose, lactate=lactate, ketone=ketone, cho, hb, hct, cre, egfr, nu)
// model Data mode (default .test_model)
// userId User ID range 0..2000 (0 means device does not distinguish user profiles)
enDevice.requestLatestRecord(for: .glucose, model: .test_model, userId: 0) { report, err in
    if let err = err {
        print("Failed to query latest record:", err)
        return
    }
    guard let r = report else { print("No latest record"); return }
    print("Latest record: start=\(r.startId) end=\(r.endId) count=\(r.measurementData.count)")
}
```

- Query ID range data
```swift
// Parameter description:
// indicator Indicator type (glucose=glucose, lactate=lactate, ketone=ketone, cho, hb, hct, cre, egfr, nu)
// model Data mode (default .test_model)
// userId User ID range 0..2000 (0 means device does not distinguish user profiles)
enDevice.requestIdRangeData(for: .glucose, startId: 1, endId: 100, model: .test_model, userId: 0) { report, err in
    if let err = err {
        print("Failed to query range:", err)
        return
    }
    if let r = report {
        print("Range data: start=\(r.startId) end=\(r.endId) count=\(r.measurementData.count)")
    } else {
        print("Waiting for complete historical data packet…")
    }
}
```

- Query all historical data
```swift
// Parameter description:
// indicator Indicator type (glucose=glucose, lactate=lactate, ketone=ketone, cho, hb, hct, cre, egfr, nu)
// model Data mode (default .test_model)
// userId User ID range 0..2000 (0 means device does not distinguish user profiles)
enDevice.requestAllHistoricalData(for: .glucose, model: .test_model, userId: 0) { report, err in
    if let err = err {
        print("Failed to query all historical data:", err)
        return
    }
    if let r = report {
        print("All historical data: start=\(r.startId) end=\(r.endId) count=\(r.measurementData.count)")
    } else {
        print("Device has no history or waiting for historical data…")
    }
}
```

- Delete indicator data type (multi-functional device)
```swift
// Parameter description:
// Only for multi-functional devices    enDevice.deviceType == .multiFunctional
// indicator Indicator type (glucose=glucose, lactate=lactate, ketone=ketone, cho, hb, hct, cre, egfr, nu)
// model Data mode (default .test_model)
// userId User ID range 0..2000 (0 means device does not distinguish user profiles)
enDevice.deleteDataType(.glucose, model: .test_model, userId: 0) { isOK, error in
    if let error = error {
        print("Failed to delete data type:", error)
        return
    }
    print(isOK ? "Data type deleted successfully" : "Failed to delete data type")
}
```

- Delete all historical data (dual-purpose device)
```swift
// Parameter description:
// Only for non-multi-functional devices    enDevice.deviceType != .multiFunctional
enDevice.deleteAllData { isOk, error in
    if let error = error {
        print("Failed to delete data:", error.message)
    } else {
        print("Data deleted successfully")
    }
}
```

- EgENReportData field description (EN device batch report data container):
```swift
 deviceId: String
   - Device unique identifier (corresponds to EgDevice.identifier).

 source: EgENDataSource
   - Data source: .realtime (real-time) /.history (historical) /.unknown (unknown).

 userId: Int
   - User ID (0..2000; 0 means device does not distinguish user profiles).

 startId / endId: Int
   - Record ID range included in this report; real-time usually startId == endId; historical is a range.

 model: EgENDataModel?
   - Data mode (e.g., .test_model), may be empty for some protocols.

 type: EgENIndicatorType?
   - Top-level indicator type (e.g., .glucose/.lactate, etc.); may be empty for some protocols.

 isNewProtocol: Bool
   - Protocol flag (true when new protocol is 0xFF).

 measurementData: [EgEnMeasurementModel]
   - List of multiple measurement records in this report. Each EgEnMeasurementModel contains:
     • id: Int                Record ID (incremental).
     • dataNumber: Int        Sequence number/packet order (for sorting or deduplication).
     • timestamp: EgENDeviceTimestamp? Device-side 7-byte time, can be converted to Date via `timestamp?.date`.
     • readings: [EgENIndicatorReading] Indicator reading list (e.g., glucose/lactate, etc.).

   - EgENIndicatorReading (indicator reading) main fields:
     • type: EgENIndicatorType Indicator type (glucose/lactate/ketone/cho/hb/hct/cre/egfr/nu).
     • rawValue: Double        Raw value (not parsed by decimal places).
     • resultValue: Double Parsed value (recommended for display data).
     • unit: EgENIndicatorUnit Indicator unit (e.g., mmol/L, mg/dL, g/dL, g/L, μmol/L, etc.).
     • mealStatus: EgENMealStatus? Meal status (e.g., .beforeMeal/.afterMeal).
     • Common methods: `getValue()` (parse value with default decimal places), `getFormattedValue(_:)` (format output).
```

## 5. EN Utility Methods (No Device Connection Required)

EN utility methods are suitable for local processing of EN-related data, can be used without connecting to device. Currently provides general unit conversion tool EgENUtil:

- Unit conversion
```swift
// Convert values between different units, only performs unit conversion, does not format decimal places.
// Parameter description:
// value      Raw or parsed value (choose rawValue or getValue() result based on your business)
// type       Indicator type (glucose=glucose, lactate=lactate, ketone=ketone, cho=cholesterol, hb=hemoglobin, hct=hematocrit, cre=creatinine, egfr=estimated glomerular filtration rate, nu=uric acid)
// fromUnit   Original unit (e.g., .mmolL/.mgdL/.gDl/.gL/.umolL, etc.)
// targetUnit Target unit (converts when different from fromUnit)
// Returns: Value converted to target unit; if units are same or indicator does not support conversion, returns original value.

// Usage example: Glucose mg/dL -> mmol/L
let glucoseMgdl: Double = 90
let glucoseMmol = EgENUtil.convertValue(glucoseMgdl,
                                        type: .glucose,
                                        fromUnit: .mgdL,
                                        to: .mmolL)
print("Glucose=\(glucoseMmol) mmol/L") 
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

 - Class EgENDevice (EN device, inherits EgDevice)
```swift
  onActiveReportBlock: ((EgENReportData) -> Void)? Active report callback (real-time).
```

 - Structure EgScanOptions (Scan options)
```swift
  serviceUUIDs: [String]? Specify service String list to scan (nil means unlimited).
  protocolTypeFilter: EgProtocolType? Protocol type filter (nil means unlimited).
  deviceNameFilter: [String]? Device name keyword filter (nil means unlimited).
```

 - Structure EgENReportData (EN batch report data)
```swift
  deviceId: String Device unique identifier.
  source: EgENDataSource Data source (realtime/history/unknown).
  userId: Int User ID.
  startId: Int Data start ID.
  endId: Int Data end ID.
  model: EgENDataModel? Data mode.
  type: EgENIndicatorType? Top-level indicator type.
  isNewProtocol: Bool New protocol flag.
  measurementData: [EgEnMeasurementModel] Measurement record list.
```

 - Structure EgEnMeasurementModel (EN measurement record)
```swift
  id: Int Record ID.
  dataNumber: Int Record sequence/packet order.
  timestamp: EgENDeviceTimestamp? Device timestamp (7 bytes).
  readings: [EgENIndicatorReading] Indicator reading list.
```

 - Structure EgENDeviceTimestamp (EN device timestamp)
```swift
  year: Int Year.
  month: Int Month.
  day: Int Day.
  hour: Int Hour.
  minute: Int Minute.
  second: Int Second.
  date: Date? Convenient conversion to system timezone Date.
```

 - Structure EgENIndicatorReading (EN indicator reading)
```swift
  type: EgENIndicatorType Indicator type.
  rawValue: Double Raw value.
  resultValue: Double Parsed value (recommended for display data).
  unit: EgENIndicatorUnit Indicator unit.
  mealStatus: EgENMealStatus? Meal status (optional, only valid for glucose indicator).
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
  glucoseSingle: Single glucose (EN2xx / MG).
  glucoseAndLactate: Glucose and lactate (EN31x / M22x).
  lactate: Lactate meter (EN30x / M11x).
  sportLactate: Sport lactate meter (M113x).
  glucoseAndUricAcid: Glucose and uric acid (BTM2x / EN40x / EN410 / EN411).
  glucoseAndKetone: Glucose and ketone (M21x / EN5xx).
  multiFunctional: Multi-functional (M51x / EN60x).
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

 - Enum EgENDataSource (EN data source, RawValue: String)
```swift
  realtime: Real-time data (device active report).
  historical: Historical data (batch query result).
  unknown: Unknown/not set.
```

 - Enum EgENDataModel (EN data mode, RawValue: UInt8)
```swift
  test_model = 0x00: Normal test data (NORMAL_TEST).
  qc_model = 0x01: Quality control data (QC_TEST).
```

 - Enum EgENIndicatorType (EN indicator type, RawValue: UInt8)
```swift
  cho = 0x01: Total cholesterol (CHO).
  glucose = 0x02: Glucose (GLU).
  ketone = 0x03: Ketone (KET).
  nu = 0x04: Uric acid (UA/NU).
  hct = 0x05: Hematocrit (HCT).
  hb = 0x06: Hemoglobin (HB).
  lactate = 0x07: Lactate (LAC).
  cre = 0x08: Creatinine (CRE).
  egfr = 0x09: Estimated glomerular filtration rate (eGFR).
  unknown = 0xFF: Unknown/reserved.
```

 - Enum EgENIndicatorUnit (EN indicator unit, RawValue: UInt8)
```swift
  mmolL = 0x00: Millimole per liter (mmol/L).
  umolL = 0x01: Micromole per liter (μmol/L).
  percent = 0x02: Percentage (%).
  gDl = 0x03: Gram per deciliter (g/dL).
  gL = 0x04: Gram per liter (g/L).
  mlMin173m2 = 0x05: Milliliter per minute per 1.73m² (mL/min/1.73m²).
  mgdL = 0x06: Milligram per deciliter (mg/dL).
  unknown = 0xFF: Unknown/reserved.
```

 - Enum EgENMealStatus (Meal status, RawValue: UInt8)
```swift
  beforeMeal = 0x00: Before meal.
  afterMeal = 0x01: After meal.
  unknown = 0xFF: Unknown/reserved.
```

## 8. Reference Example Entries

- Scan and connect: `EaglenosBLE/EaglenosBLE/ViewController.swift`
- EN device demo: `EaglenosBLE/EaglenosBLE/ENDeviceViewController.swift`

The above examples include complete UI, interaction and log output, which can help you quickly understand the full process from scanning to interaction. You can directly copy relevant snippets to your own project and modify them according to your business logic.

---

