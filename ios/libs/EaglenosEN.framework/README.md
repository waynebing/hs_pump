# EaglenosEN SDK 集成与交互指南

## 1. 概述

- SDK 适用于 iOS 平台，最低支持 iOS 12.0 及以上版本。
- 本文档适用于 EN（试纸）设备的集成与交互。

---

## 2. 工程集成（Link）

### 2.1 导入Framework
1. 将 EaglenosCore.xcframework 和 EaglenosEN.xcframework 拖入到项目中。
2. 在需要使用的文件中：
```swift
import EaglenosCore
import EaglenosEN
```

### 2.2 系统/权限配置
在 Info.plist 中添加以下键值（至少一种）：
- NSBluetoothAlwaysUsageDescription：说明 App 需要使用蓝牙的理由。

## 3. EgBLEManager 基础用法

### 3.1 蓝牙状态监听

- 监听蓝牙状态变化（枚举：CBManagerState）
```swift
// 返回当前蓝牙状态（枚举：CBManagerState）
EgBLEManager.shared.setBluetoothStateCallback { [weak self] (state: CBManagerState) in
    switch state {
    case .poweredOn:
        // 蓝牙已开启，可开始扫描
        EgBLEManager.shared.startScan(options: nil)
    case .poweredOff:
        // 蓝牙已关闭，暂停扫描
        EgBLEManager.shared.stopScan()
    default:
        break
    }
}
```

### 3.2 设备搜索与监听
- 开始搜索周边设备
```swift
// 开始扫描设备（可配置扫描选项）
// EgScanOptions 扫描选项（可选）
// serviceUUIDs：指定要扫描的服务 String 列表（可选） 如需后台扫描可设置如下两个UDID
// var options = EgScanOptions()
// options.serviceUUIDs = [CBUUID(string: "0000000a-0000-1000-8000-00805f9b34fb"), CBUUID(string: "00001822-0000-1000-8000-00805f9b34fb")]
// protocolTypeFilter：指定要扫描的协议类型列表（可选）
// deviceNameFilter：指定要扫描的设备名称列表（可选）
EgBLEManager.shared.startScan(options: nil)
```

- 停止搜索周边设备
```swift
EgBLEManager.shared.stopScan()
```

- 搜索到设备的监听
```swift
// 注册扫描结果回调（发现设备时逐个回调）
EgBLEManager.shared.setScanCallback { device, error in
    if let err = error {
        return
    }
    guard let dev = device else { return }
    if dev.protocolType == .eaglenosEN {
        // EN 设备 EgENDevice
        let enDevice = dev as! EgENDevice
        print("发现EN设备:", enDevice.name ?? "-")
    }
}
```

- 全局设备连接状态监听
```swift
// 返回有状态变化的设备
EgBLEManager.shared.setConnectionStatusCallback { [weak self] (device: EgDevice, error: EgError?) in
    if let err = error {
        return
    }
    // 处理设备连接状态变化（如连接成功）
    print("设备连接状态:", device.connectionState)
}
```

## 4. EN 设备交互

注意：以下操作需在设备发现后获取的 EgENDevice 实例调用

- 连接设备
```swift
// 连接设备
// autoReconnect：是否自动重连（默认 true）
enDevice.connect(autoReconnect: true)
```

- 断开设备
```swift
// 断开设备
enDevice.disconnect()
```

- 监听连接状态变化
```swift
// 监听连接状态变化
enDevice.setConnectionStateChangedCallback { [weak self] state, error in
    switch state {
    case .connected:
        // 已连接
        break
    case .disconnected:
        // 已断开
        break
    default:
        break
    }
}
```

- 订阅实时数据
```swift
// 订阅 EN 设备的主动上报（实时数据）
enDevice.onActiveReportBlock = { [weak self] report in
    // 遍历本次上报的多条测量记录
    for m in report.measurementData {
        // 时间戳（设备侧 7 字节时间），可转为 Date 再格式化
        if let d = m.timestamp?.date {
            let fmt = DateFormatter(); fmt.dateFormat = "yyyy-MM-dd HH:mm:ss"; fmt.timeZone = .current
            print("时间=\(fmt.string(from: d)) ID=\(m.id) 序号=\(m.dataNumber)")
        }
        // 每条记录可能包含多个指标读数（如葡萄糖/乳酸等）
        for r in m.readings {
            let typeCN = EnumCNDescription.description(for: r.type)
            let unitCN = EnumCNDescription.description(for: r.unit)
            // 读取解析值（已按指标默认小数位处理）
            let value = r.getValue()
            print("\(typeCN): \(value) \(unitCN) 进食状态=\(r.mealStatus.map { EnumCNDescription.description(for: $0) } ?? "-")")
        }
    }
}
```

- 读取硬件版本
```swift
// 成功：返回硬件版本字符串（例如 "1.0.0"）
enDevice.requestHardwareVersion { hw, err in
    if let err = err {
        print("读取硬件版本失败:", err)
        return
    }
    guard let hw = hw else { return }
    print("硬件版本=\(hw)")
}
```

- 读取固件版本
```swift
// 成功：返回固件版本字符串（例如 "1.0.2.0"）
enDevice.requestSoftwareVersion { sw, err in
    if let err = err {
        print("读取固件版本失败:", err)
        return
    }
    guard let sw = sw else { return }
    print("固件版本=\(sw)")
}
```

- 读取设备时间
```swift
// 返回 Date 
enDevice.requestDeviceTime { date, err in
    if let err = err {
        print("读取设备时间失败:", err)
        return
    }
    guard let date = date else { return }
    let fmt = DateFormatter()
    fmt.dateFormat = "yyyy-MM-dd HH:mm:ss"
    fmt.timeZone = .current
    print("设备时间=\(fmt.string(from: date))")
}
```

- 设置设备时间
```swift
// 使用当前系统时间设置设备时间（也可传入特定 Date）
enDevice.setDeviceTime(Date()) { isOK, err in
    if let err = err {
        print("设置设备时间失败:", err)
        return
    }
    print(isOK ? "设备时间设置成功" : "设备时间设置失败")
}
```

- 读取序列号
```swift
// 部分设备不支持
// 成功：返回设备序列号字符串
enDevice.requestSerialNumber { sn, err in
    if let err = err {
        print("读取序列号失败:", err)
        return
    }
    guard let sn = sn else { return }
    print("序列号=\(sn)")
}
```

- 查询该指标总记录数
```swift
// 参数说明：
// indicator 指标类型（glucose=葡萄糖、lactate=乳酸、ketone=酮体、cho、hb、hct、cre、egfr、nu）
// model 数据模式（默认 .test_model，视设备固件定义）
// userId 用户 ID 范围 0..2000（0 表示设备不区分用户档案）
enDevice.requestTotalDataCount(for: .glucose, model: .test_model, userId: 0) { count, err in
    if let err = err {
        print("查询总条数失败:", err)
        return
    }
    print("总条数=\(count)")
}
```

- 查询指定 ID 的数据
```swift
// 参数说明：
// indicator 指标类型（glucose=葡萄糖、lactate=乳酸、ketone=酮体、cho、hb、hct、cre、egfr、nu）
// model 数据模式（默认 .test_model，视设备固件定义）
// userId 用户 ID 范围 0..2000（0 表示设备不区分用户档案）
// id 从 1 开始；部分旧固件 id=0 代表"最新"
enDevice.requestSpecificIdData(for: .glucose, id: 1, model: .test_model, userId: 0) { report, err in
    if let err = err {
        print("查询指定ID失败:", err)
        return
    }
    guard let r = report else { print("无数据"); return }
    print("指定ID数据：起始=\(r.startId) 结束=\(r.endId) 条数=\(r.measurementData.count)")
}
```

- 查询最新一条记录
```swift
// 参数说明：
// indicator 指标类型（glucose=葡萄糖、lactate=乳酸、ketone=酮体、cho、hb、hct、cre、egfr、nu）
// model 数据模式（默认 .test_model）
// userId 用户 ID 范围 0..2000（0 表示设备不区分用户档案）
enDevice.requestLatestRecord(for: .glucose, model: .test_model, userId: 0) { report, err in
    if let err = err {
        print("查询最新记录失败:", err)
        return
    }
    guard let r = report else { print("暂无最新记录"); return }
    print("最新记录：起始=\(r.startId) 结束=\(r.endId) 条数=\(r.measurementData.count)")
}
```

- 查询 ID 范围数据
```swift
// 参数说明：
// indicator 指标类型（glucose=葡萄糖、lactate=乳酸、ketone=酮体、cho、hb、hct、cre、egfr、nu）
// model 数据模式（默认 .test_model）
// userId 用户 ID 范围 0..2000（0 表示设备不区分用户档案）
enDevice.requestIdRangeData(for: .glucose, startId: 1, endId: 100, model: .test_model, userId: 0) { report, err in
    if let err = err {
        print("范围查询失败:", err)
        return
    }
    if let r = report {
        print("范围数据：起始=\(r.startId) 结束=\(r.endId) 条数=\(r.measurementData.count)")
    } else {
        print("等待历史数据完整包…")
    }
}
```

- 查询全量历史
```swift
// 参数说明：
// indicator 指标类型（glucose=葡萄糖、lactate=乳酸、ketone=酮体、cho、hb、hct、cre、egfr、nu）
// model 数据模式（默认 .test_model）
// userId 用户 ID 范围 0..2000（0 表示设备不区分用户档案）
enDevice.requestAllHistoricalData(for: .glucose, model: .test_model, userId: 0) { report, err in
    if let err = err {
        print("全量历史查询失败:", err)
        return
    }
    if let r = report {
        print("全量历史：起始=\(r.startId) 结束=\(r.endId) 条数=\(r.measurementData.count)")
    } else {
        print("设备无历史或等待历史数据…")
    }
}
```

- 删除某指标数据类型（多功能设备）
```swift
// 参数说明：
// 仅限多功能设备调用    enDevice.deviceType == .multiFunctional
// indicator 指标类型（glucose=葡萄糖、lactate=乳酸、ketone=酮体、cho、hb、hct、cre、egfr、nu）
// model 数据模式（默认 .test_model）
// userId 用户 ID 范围 0..2000（0 表示设备不区分用户档案）
enDevice.deleteDataType(.glucose, model: .test_model, userId: 0) { isOK, error in
    if let error = error {
        print("删除数据类型失败:", error)
        return
    }
    print(isOK ? "删除数据类型成功" : "删除数据类型失败")
}
```

- 删除所有历史数据（一机二用设备）
```swift
// 参数说明：
// 仅限非多功能设备调用    enDevice.deviceType != .multiFunctional
enDevice.deleteAllData { isOk, error in
    if let error = error {
        print("删除数据失败:", error.message)
    } else {
        print("删除数据成功")
    }
}
```

- EgENReportData 字段说明（EN 设备批量上报的数据容器）：
```swift
 deviceId: String
   - 设备唯一标识（与 EgDevice.identifier 对应）。

 source: EgENDataSource
   - 数据来源：.realtime（实时）/.history（历史）/.unknown（未知）。

 userId: Int
   - 用户 ID（0..2000；0 表示设备不区分用户档案）。

 startId / endId: Int
   - 本次上报包含的记录 ID 范围；实时通常 startId == endId；历史为一段范围。

 model: EgENDataModel?
   - 数据模式（例如 .test_model），部分协议可能为空。

 type: EgENIndicatorType?
   - 顶层指标类型（如 .glucose/.lactate 等）；部分协议可能为空。

 isNewProtocol: Bool
   - 协议标记（新协议 0xFF 时为 true）。

 measurementData: [EgEnMeasurementModel]
   - 本次上报的多条测量记录列表。每条 EgEnMeasurementModel 包含：
     • id: Int                记录 ID（递增）。
     • dataNumber: Int        序号/包序（用于排序或去重）。
     • timestamp: EgENDeviceTimestamp? 设备侧 7 字节时间，可通过 `timestamp?.date` 转换为 Date。
     • readings: [EgENIndicatorReading] 指标读数列表（如葡萄糖/乳酸等）。

   - EgENIndicatorReading（指标读数）主要字段：
     • type: EgENIndicatorType 指标类型（glucose/lactate/ketone/cho/hb/hct/cre/egfr/nu）。
     • rawValue: Double        原始值（未按小数位解析）。
     • resultValue: Double 解析后数值（显示数据建议取该值）。
     • unit: EgENIndicatorUnit 单位（如 mmol/L、mg/dL、g/dL、g/L、μmol/L 等）。
     • mealStatus: EgENMealStatus? 进食状态（如 .beforeMeal/.afterMeal）。
     • 常用方法：`getValue()`（按默认小数位解析值）、`getFormattedValue(_:)`（格式化输出）。
```

## 5. EN 工具方法（无需设备连接）

EN 工具方法适用于 EN 相关数据的本地处理，无需连接设备即可使用。当前提供通用单位换算工具 EgENUtil：

- 单位转换
```swift
// 将数值在不同单位间转换，仅进行单位换算，不做小数位格式化。
// 参数说明：
// value      原始或已解析的数值（按你的业务选择传 rawValue 或 getValue() 的结果）
// type       指标类型（glucose=葡萄糖、lactate=乳酸、ketone=酮体、cho=胆固醇、hb=血红蛋白、hct=红细胞比容、cre=肌酐、egfr=肾小球滤过率、nu=尿酸）
// fromUnit   原始单位（如 .mmolL/.mgdL/.gDl/.gL/.umolL 等）
// targetUnit 目标单位（与 fromUnit 不同时进行转换）
// 返回：转换到目标单位后的数值；若单位相同或该指标不支持转换，则返回原值。

// 使用示例：葡萄糖 mg/dL -> mmol/L
let glucoseMgdl: Double = 90
let glucoseMmol = EgENUtil.convertValue(glucoseMgdl,
                                        type: .glucose,
                                        fromUnit: .mgdL,
                                        to: .mmolL)
print("葡萄糖=\(glucoseMmol) mmol/L") 
```

## 6. 公开类、结构体与字段释义

说明：本节列出公开类、结构体的属性释义
 
 - 类 EgBLEManager（蓝牙管理器，单例）
```swift
  discoveredDevices: [EgDevice]（private set）当前扫描到的设备列表。
  bluetoothState: CBManagerState 当前蓝牙状态。
```

 - 类 EgDevice（设备基类）
```swift
  identifier: String 设备唯一标识（iOS专属）。
  name: String? 设备名称。
  rssi: Int 信号强度。
  protocolType: EgProtocolType 协议类型。
  deviceType: EgDeviceType 设备类型。
  autoReconnect: Bool 是否自动重连（仅针对异常断开时）。
  connectionState: EgDeviceConnectionState（private set）当前连接状态。
  isConnected: Bool 是否已连接（计算属性）。
  connectionCode: String? 连接码。
```

 - 类 EgENDevice（EN 设备，继承 EgDevice）
```swift
  onActiveReportBlock: ((EgENReportData) -> Void)? 主动上报回调（实时）。
```

 - 结构体 EgScanOptions（扫描选项）
```swift
  serviceUUIDs: [String]? 指定扫描的服务 String 列表（nil 表示不限）。
  protocolTypeFilter: EgProtocolType? 协议类型过滤（nil 表示不限）。
  deviceNameFilter: [String]? 设备名称关键字过滤（nil 表示不限）。
```

 - 结构体 EgENReportData（EN 批量上报数据）
```swift
  deviceId: String 设备唯一标识。
  source: EgENDataSource 数据来源（realtime/history/unknown）。
  userId: Int 用户 ID。
  startId: Int 数据起始 ID。
  endId: Int 数据结束 ID。
  model: EgENDataModel? 数据模式。
  type: EgENIndicatorType? 顶层指标类型。
  isNewProtocol: Bool 新协议标记。
  measurementData: [EgEnMeasurementModel] 测量记录列表。
```

 - 结构体 EgEnMeasurementModel（EN 测量记录）
```swift
  id: Int 记录 ID。
  dataNumber: Int 记录序号/包序。
  timestamp: EgENDeviceTimestamp? 设备时间戳（7 字节）。
  readings: [EgENIndicatorReading] 指标读数列表。
```

 - 结构体 EgENDeviceTimestamp（EN 设备时间戳）
```swift
  year: Int 年。
  month: Int 月。
  day: Int 日。
  hour: Int 时。
  minute: Int 分。
  second: Int 秒。
  date: Date? 便捷转换为系统时区的 Date。
```

 - 结构体 EgENIndicatorReading（EN 指标读数）
```swift
  type: EgENIndicatorType 指标类型。
  rawValue: Double 原始值。
  resultValue: Double 解析后数值（显示数据建议取该值）。
  unit: EgENIndicatorUnit 指标单位。
  mealStatus: EgENMealStatus? 进食状态（可选，仅血糖指标有效）。
```

---

## 7. 枚举类型与枚举值释义

说明：以下均为 SDK 对外公开的枚举类型，列出了全部枚举值及含义
 
 - 枚举 EgDeviceConnectionState（设备连接状态）
```swift
  disconnected：已断开。
  connecting：连接中（物理连接或服务尚未就绪）。
  connected：已连接（服务就绪，可通信）。
  disconnecting：正在断开。
```

 - 枚举 EgProtocolType（协议类型）
```swift
  eaglenosCMP ：CMP 设备（持续监测）。
  eaglenosEN ：EN 设备（试纸）。
  unknown ：未知设备类型。
```

 - 枚举 EgDeviceType（设备类型）
```swift
  glucoseSingle ：单血糖（EN2xx / MG）。
  glucoseAndLactate ：血糖乳酸（EN31x / M22x）。
  lactate ：乳酸测试仪（EN30x / M11x）。
  sportLactate ：运动乳酸仪（M113x）。
  glucoseAndUricAcid ：血糖尿酸（BTM2x / EN40x / EN410 / EN411）。
  glucoseAndKetone ：血糖血酮（M21x / EN5xx）。
  multiFunctional ：多功能（M51x / EN60x）。
  unknown ：未知设备类型。
```

 - 枚举 EgResponseStatus（响应状态码，RawValue: Int）
```swift
  success = 0x00：成功。
  crcError = 0x01：CRC 校验错误。
  repeatFrame = 0x02：重复帧。
  systemBusy = 0x03：系统忙。
  dataFormatError = 0x04：数据格式错误。
  timeout = -2：超时。
  unknown = -1：未知/未映射状态。
```

 - 枚举 EgENDataSource（EN 数据来源，RawValue: String）
```swift
  realtime：实时数据（设备主动上报）。
  historical：历史数据（批量查询的结果）。
  unknown：未知/未设置。
```

 - 枚举 EgENDataModel（EN 数据模式，RawValue: UInt8）
```swift
  test_model = 0x00：普通测试数据（NORMAL_TEST）。
  qc_model = 0x01：质检数据（QC_TEST）。
```

 - 枚举 EgENIndicatorType（EN 指标类型，RawValue: UInt8）
```swift
  cho = 0x01：总胆固醇（CHO）。
  glucose = 0x02：葡萄糖（GLU）。
  ketone = 0x03：酮体（KET）。
  nu = 0x04：尿酸（UA/NU）。
  hct = 0x05：红细胞压积（HCT）。
  hb = 0x06：血红蛋白（HB）。
  lactate = 0x07：乳酸（LAC）。
  cre = 0x08：肌酐（CRE）。
  egfr = 0x09：估算肾小球滤过率（eGFR）。
  unknown = 0xFF：未知/保留。
```

 - 枚举 EgENIndicatorUnit（EN 指标单位，RawValue: UInt8）
```swift
  mmolL = 0x00：毫摩尔/升（mmol/L）。
  umolL = 0x01：微摩尔/升（μmol/L）。
  percent = 0x02：百分比（%）。
  gDl = 0x03：克/分升（g/dL）。
  gL = 0x04：克/升（g/L）。
  mlMin173m2 = 0x05：毫升/分钟/1.73m²（mL/min/1.73m²）。
  mgdL = 0x06：毫克/分升（mg/dL）。
  unknown = 0xFF：未知/保留。
```

 - 枚举 EgENMealStatus（进食状态，RawValue: UInt8）
```swift
  beforeMeal = 0x00：餐前。
  afterMeal = 0x01：餐后。
  unknown = 0xFF：未知/保留。
```

## 8. 参考示例入口

- 扫描与连接：`EaglenosBLE/EaglenosBLE/ViewController.swift`
- EN 设备演示：`EaglenosBLE/EaglenosBLE/ENDeviceViewController.swift`

上述示例包含完整的 UI、交互与日志输出，能帮助你快速理解从扫描到交互的全流程。你可以直接拷贝相关片段到自己的工程中，结合业务逻辑进行修改。

---
