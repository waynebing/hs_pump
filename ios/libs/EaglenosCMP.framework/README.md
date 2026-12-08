# EaglenosCMP SDK 集成与交互指南

## 1. 概述

- SDK 适用于 iOS 平台，最低支持 iOS 12.0 及以上版本。
- 本文档适用于 CMP（CGM/CLM 持续监测）设备的集成与交互。

---

## 2. 工程集成（Link）

### 2.1 导入Framework
1. 将 EaglenosCore.xcframework 和 EaglenosCMP.xcframework 拖入到项目中。
2. 在需要使用的文件中：
```swift
import EaglenosCore
import EaglenosCMP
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
    if dev.protocolType == .eaglenosCMP {
        // CMP 设备 EgCmpDevice
        let cmpDevice = dev as! EgCmpDevice
        print("发现CMP设备:", cmpDevice.name ?? "-")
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

## 4. CGM/CLM 设备交互

注意：以下操作需在设备发现后获取的 EgCmpDevice 实例调用

- 设置身份密钥
```swift
// 设置身份秘钥
// 如需在晶捷服务器获取算法Code、补偿系数K2。则必须配置
// 如自行保存算法Code、补偿系数K2。 则无需配置
EgBLEManager.shared.configAuthKey(apiSecret: "apiSecret", apiKey: "apiKey")
```

- 连接设备
```swift
// 连接设备
// sn：设备序列号（非必填）
// 如果使用晶捷服务器 获取算法Code，需传SN。
// 如自行保存算法Code，可无需传SN，可传nil
// autoReconnect：是否自动重连（默认 true）
cmpDevice.connect(sn: sn, autoReconnect: true)
```

- 断开设备
```swift
// 断开设备
cmpDevice.disconnect()
```

- 监听连接状态变化
```swift
// 监听连接状态变化
cmpDevice.setConnectionStateChangedCallback { [weak self] state, error in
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

- 订阅实时/历史数据
```swift
// 订阅实时数据和历史数据（需先连接设备）
// opCode ：操作码 （实时数据：streamRealtimeData，历史数据：streamHistoricalData）
// resultList: [EgCmpRawResultModel] 数据列表
// EgCmpRawResultModel    originalValue：原始数据值 timeOffset：时间偏移(可通过requestMeasurementInterval获取最新偏移间隔)  status: 当前值状态
// 数据时间 = startTime(设备启动时间) + timeOffset * intervalSeconds(采样间隔)
cmpDevice.onActiveReportBlock = { [weak self] opCode, resultList in
    switch opCode {
      case .streamRealtimeData:
        // 实时数据
        for result in resultList {
          print("实时数据：\(result.originalValue)，时间偏移：\(result.timeOffset) 状态：\(result.status?.description ?? "")")
        }
        break
      case .streamHistoricalData:
        // 历史数据
        for result in resultList {
          print("历史数据：\(result.originalValue)，时间偏移：\(result.timeOffset) 状态：\(result.status?.description ?? "")")
        }
        break
      default:
        break
    }
}
```

- 获取设备状态
```swift
// 获取设备状态
// 成功：EgCmpDeviceStatusModel
// timeOffset：当前最新数据的偏移点
// firstMeasurementAfterReset：距离上次重置后的第一个测量偏移（默认0）
// resetSource: 激活方式
cmpDevice.requestDeviceStatus { [weak self] status, error in
    if let err = error {
        print("获取设备状态失败:", err)
        return
    }
    guard let status = status else { return }
    // 处理设备状态（如电池电量、连接状态等）
    print("offset=\(status.timeOffset) resetFirst=\(status.firstMeasurementAfterReset) src=\(status.resetSource)")
}
```

- 获取设备起始时间（用于映射历史数据绝对时间）
```swift
// 获取设备起始时间（含时区信息），用于将 timeOffset 映射为具体时间：
cmpDevice.requestStartTime(timeZone: .current) { timeModel, error in
    if let err = error {
        print("获取起始时间失败:", err)
        return
    }
    guard let timeModel = timeModel else { return }
    let fmt = DateFormatter()
    fmt.dateFormat = "yyyy-MM-dd HH:mm:ss"
    fmt.timeZone = .current
    print("设备起始时间=\(fmt.string(from: timeModel.startTime))")
    // 采样间隔请调用 requestMeasurementInterval 获取
}
```

- 获取设备运行时长（秒）
```swift
// 获取设备运行时长（秒）
cmpDevice.requestRuntime { seconds, error in
    if let err = error {
        print("获取运行时长失败:", err)
        return
    }
    let minutes = Int(seconds) / 60
    print("设备运行时长: \(Int(seconds)) 秒 (约 \(minutes) 分钟)")
}
```

- 获取采样间隔（秒）
```swift
// 获取采样间隔（秒）
cmpDevice.requestMeasurementInterval { interval, error in
    if let err = error {
        print("获取采样间隔失败:", err)
        return
    }
    print("采样间隔: \(interval) 秒")
}
```

- 读取当前算法参数
```swift
// 读取当前算法参数
// 成功：EgCmpAlgorithmModel: k1/b1/t1/kv/bo/tc/e1/k1Flag
cmpDevice.requestAlgorithmStruct { algo, error in
    if let err = error {
        print("读取算法参数失败:", err)
        return
    }
    guard let algo = algo else { return }
    print("设备算法参数: \(algo)")
}
```

- 写入算法参数
```swift
// 写入算法参数
// 前提：若算法来源于晶捷服务器，请先调用 EgCGMUtil.getAlgorithmCode 获取。
// 如果算法Code有其他来源，请自行获取并在首次连接时写入
cmpDevice.writeAlgorithmStruct(algo) { isOK, error in
    if let err = error {
        print("写入算法参数失败:", err)
        return
    }
    print(isOK ? "写入算法参数成功" : "写入算法参数失败")
}
```

- 请求固件版本
```swift
// 请求固件版本
// 成功：版本字符串（如 "1.0.2.0"）
cmpDevice.requestFirmwareVersion { versionStr, error in
    if let err = error {
        print("获取固件版本失败:", err)
        return
    }
    guard let versionStr = versionStr else { return }
    print("固件版本: \(versionStr)")
}
```

- 请求历史数据
```swift
// 说明：调用后不会直接返回历史数据列表，而是通过 onActiveReportBlock(.streamHistoricalData, ...) 统一上抛。
// 获取从指定偏移开始以后所有的历史数据（包含该偏移）
let offset = 120 // 例如，从第120个样本开始获取历史
cmpDevice.requestHistoricalData(from: offset) { isOK, error in
    if let err = error {
        print("写入历史偏移失败:", err)
        return
    }
    print(isOK ? "已写入历史偏移，等待历史流上报与聚合结果…" : "写入历史偏移失败")
}
```

- 计算血糖值
```swift
// 前提：已调用 EgBLEManager.shared.configAuthKey(apiSecret:apiKey:) 设置 API 凭据，且设备连接成功。
// currentValues 为当前批次原始值（含 timeOffset）
// previousValues 为当前批次第一个点偏移量之前的6个时间点的原始值 
// 如果currentValues第一个点的偏移量小于7 则previousValues可少于6个  如果大于等于7 则previousValues必须有6个时间点
// preGluValue 为上一个时间点的血糖值
// timeIndex 为传入数据的前一条数据的 Index（必填）
// 注：该方法内部会自动从服务端获取 compCoeff（补偿系数）和 addition（算法附加参数），无需手动传入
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
        print("计算血糖值失败:", err)
        return
    }
    guard let gluList = gluList else { return }
    for g in gluList {
        print("血糖: \(g.gluValue) mmol/L, offset=\(g.timeOffset)")
    }
}
```

## 5. CGM 工具方法（无需设备连接）

EgCGMUtil 提供与血糖相关的本地工具方法，适用于在应用侧进行趋势计算或将原始值转换为血糖值（无需直接调用设备接口）。

- 计算血糖趋势
```swift
// 计算血糖趋势斜率与类型
// 入参：valueList 为血糖值列表（单位 mmol/L），至少 4 个值；
// 逻辑：当数量大于 4 时，将按滑动窗口每 4 个值计算一个趋势结果；
// 返回：Result<[EgGluTrendResult], EgError>
// EgGluTrendResult: { slope: Double? 斜率(每分钟 mmol/L), trendType: EgGlucoseTrend }
let values: [Double] = [6.1, 6.3, 6.6, 6.9, 7.2, 7.4] // 示例血糖序列（单位 mmol/L）
EgCGMUtil.getGluTrendSlopeAndType(valueList: values) { results, error in
    if let error = error {
        print("趋势计算失败:", error)
        return
    }
    guard let results = results else { return }
    for (idx, r) in results.enumerated() {
        print("趋势[\(idx)] 斜率=\(r.slope ?? 0) mmol/L/min, 类型=\(r.trendType)")
    }
}
```

- 原始值转血糖值
```swift
// 原始值转血糖值
// currentValues 为当前批次原始值（含 timeOffset）
// previousValues 为当前批次第一个点偏移量之前的6个时间点的原始值 
// 如果currentValues第一个点的偏移点小于7 则previousValues可少于6个  如果大于等于7 则previousValues必须有6个时间点  
// preGluValue 为上一个时间点的血糖值
// compCoeff 为补偿系数，默认 1.0
// timeIndex 为传入数据的前一条数据的 Index（必填）
// addition 为算法附加参数（可选，主要作为算法2起作用，对算法1无效）
let currentValues: [EgCmpRawResultModel] = [
    EgCmpRawResultModel(originalValue: 1.23, timeOffset: 100),
    EgCmpRawResultModel(originalValue: 1.26, timeOffset: 101),
    EgCmpRawResultModel(originalValue: 1.28, timeOffset: 102)
]
let previousRawValues: [Double] = [5.6, 5.7, 5.5, 5.4, 5.6, 5.8] // 前6个点的"原始值"而非血糖值
let lastGluValue: Double = 5.7 // 上一个时间点的"血糖值"
let timeIndex: Int = 99 // 传入数据的前一条数据的 Index（必填）

if let gluList = EgCGMUtil.convertGlucoseValues(currentValues: currentValues,
                                                previousValues: previousRawValues,
                                                preGluValue: lastGluValue,
                                                compCoeff: 1.0,
                                                timeIndex: timeIndex,
                                                addition: nil) {
    for g in gluList {
        print("血糖: \(g.gluValue) mmol/L, offset=\(g.timeOffset)")
    }
} else {
    print("原始值转换失败：previousValues 数量不足或入参不合法")
}

// 小贴士：血糖时间点可通过：起始时间(startTime) + timeOffset * 采样间隔(秒) 映射为绝对时间。
// 可结合前文 requestStartTime/timeZone 与 requestMeasurementInterval 获取映射所需参数。
```

- 获取补偿系数
```swift
// 获取设备的补偿系数（compCoeff）和算法附加参数（addition）
// 前提：已调用 EgBLEManager.shared.configAuthKey(apiSecret:apiKey:) 设置 API 凭据。
// 入参：connCode 设备连接码（字符串）。
// 返回：ApiCompCoeffData { gluK: Double 补偿系数, addition: String? 算法附加参数 }
EgCGMUtil.getCompCoeff(connCode: "YOUR_CONN_CODE") { result, error in
    if let error = error {
        print("获取补偿系数失败:", error)
        return
    }
    print("补偿系数=\(result.gluK), addition=\(result.addition ?? "")")
}
```

- 获取算法 code
```swift
// 获取设备算法参数Code（按 SN 从晶捷服务器拉取）包含connCode: String?  连接码
// 前提：已调用 EgBLEManager.shared.configAuthKey(apiSecret:apiKey:) 设置 API 凭据。
// 如自行保存算法参数，可不调用该方法
EgCGMUtil.getAlgorithmCode(snCode: "YOUR_SN_CODE") { algo, err in
    if let err = err {
        print("获取算法参数失败：\(err)")
        return
    }
    if let algo = algo {
        // 输出参数详情
        print("k1=\(algo.k1), b1=\(algo.b1), t1=\(algo.t1), kv=\(algo.kv), bo=\(algo.bo), tc=\(algo.tc), e1=\(algo.e1), k1Flag=\(algo.k1Flag)")
    } else {
        print("未返回算法参数")
    }
}
```

- 转换算法 code
```swift
// 将服务器下发的算法code转成可写入设备的格式
// connCode 可为nil
let apiAlgo = ApiAlgorithmData(k1: k1, b1: b1, t1: t1, kv: kv, b0: bo, tc: tc, e1: e1)
let algo = EgCGMUtil.convertApiDataToAlgorithmCode(apiAlgo)
```

- 获取设备连接码
```swift
// 获取设备连接码Code（按 SN 从晶捷服务器拉取）
// 前提：已调用 EgBLEManager.shared.configAuthKey(apiSecret:apiKey:) 设置 API 凭据。
// 如自行保存连接码，可不调用该方法
EgCGMUtil.getConnCode(snCode: "YOUR_SN_CODE") { connCode, err in
    if let err = err {
        print("获取连接码失败：\(err)")
        return
    }
    print("获取连接码成功：\(connCode)")
}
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

 - 类 EgCmpDevice（CMP 设备，继承 EgDevice）
```swift
  serialNumber: String? 设备序列号（用户自行设置）。
  onActiveReportBlock: ((EgCmpOpcode, [EgCmpRawResultModel]) -> Void)? 主动上报回调（实时/历史）。
```

 - 结构体 EgScanOptions（扫描选项）
```swift
  serviceUUIDs: [String]? 指定扫描的服务 String 列表（nil 表示不限）。
  protocolTypeFilter: EgProtocolType? 协议类型过滤（nil 表示不限）。
  deviceNameFilter: [String]? 设备名称关键字过滤（nil 表示不限）。
```

 - 结构体 EgCmpAlgorithmModel（算法参数，14 字节）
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

 - 结构体 EgCmpRawResultModel（CMP 原始数据项）
```swift
  originalValue: Double 原始值。
  timeOffset: Int 数据时间偏移（点序）。
  status: EgCmpMeasurementStatus? 当前值状态。
```

 - 结构体 EgCmpDeviceStatusModel（CMP 设备状态）
```swift
  timeOffset: UInt16 当前最新数据的偏移点。
  firstMeasurementAfterReset: UInt16 自上次重置后的第一个测量偏移。
  resetSource: EgCmpResetSource 设备激活/重置来源。
```

 - 结构体 EgCgmGluResultModel（CMP 血糖结果）
```swift
  gluValue: Double 血糖值（mmol/L）。
  timeOffset: Int 对应时间偏移点。
```

 - 结构体 EgCmpTimeModel（CMP 设备起始时间）
```swift
  startTime: Date 起始时间。
```

 - 结构体 EgGluTrendResult（血糖趋势结果）
```swift
  slope: Double? 趋势斜率（mmol/L/min）。
  trendType: EgGlucoseTrend 趋势类型。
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
  eaglenosCGM ：CGM 设备（血糖）。
  eaglenosCLM ：CLM 设备（乳酸）。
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

 - 枚举 EgCmpResetSource（CGM 复位源，RawValue: UInt8）
```swift
  none = 0x00：没有发生复位。
  hardwareWake = 0x01：硬件/霍尔唤醒。
  batteryWake = 0x02：电池唤醒。
  softwareWake = 0x03：软件唤醒。
  unknown = 0xFF：未知/保留。
```

 - 枚举 EgGlucoseTrend（血糖趋势类型，RawValue: Int）
```swift
  stable = 0：稳定（变化率 < 0.06 mmol/L/min）。
  rapidRise = 1：快速上升（> 0.11 mmol/L/min）。
  rise = 2：上升（0.06..0.11 mmol/L/min）。
  decline = 3：下降（-0.11..-0.06 mmol/L/min）。
  rapidDecline = 4：快速下降（< -0.11 mmol/L/min）。
  invalidOrHidden = 5：无效或不可计算。
```

## 8. 参考示例入口

- 扫描与连接：`EaglenosBLE/EaglenosBLE/ViewController.swift`
- CMP 设备演示：`EaglenosBLE/EaglenosBLE/CMPDeviceViewController.swift`
- 公共 API 演示：`EaglenosBLE/EaglenosBLE/PublicAPIsTestViewController.swift`

上述示例包含完整的 UI、交互与日志输出，能帮助你快速理解从扫描到交互的全流程。你可以直接拷贝相关片段到自己的工程中，结合业务逻辑进行修改。

---
