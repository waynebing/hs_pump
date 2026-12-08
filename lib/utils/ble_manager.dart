import 'package:ecare_health_flutter/entity/bluetooth_device_entity.dart';
import 'package:ecare_health_flutter/utils/analyzer_manager.dart';
import 'package:ecare_health_flutter/utils/libre2_manager.dart';

abstract class BluetoothDeviceManager {
  final String deviceName;
  final String macAddress;

  bool isConnected = false;
  bool isConnecting = false;
  BluetoothDeviceEntity? deviceInfo;

  BluetoothDeviceManager({
    required this.deviceName,
    required this.macAddress,
  });

  //连接设备
  Future<void> connect();

  //断开连接
  Future<void> disconnect();

  //启用通知
  Future<void> enableNotifications();

  //解析数据
  Future<void> parseData(String characteristicUuid, String data);

  //处理连接状态变化
  void handleConnectionStateChange(BluetoothDeviceEntity device);

  //更新基础连接状态
  void updateBaseConnectionState(BluetoothDeviceEntity device) {
    deviceInfo = device;
    isConnecting = false;
    isConnected = device.state == 2;
  }
}

class BluetoothDeviceCenter {
  static final BluetoothDeviceCenter _instance = BluetoothDeviceCenter._internal();
  factory BluetoothDeviceCenter() => _instance;
  BluetoothDeviceCenter._internal();

  final Map<String, BluetoothDeviceManager> _devices = {};

  // 添加设备（根据设备类型创建不同的管理器）
  void addDevice({
    required String deviceName,
    required String macAddress,
    required DeviceType deviceType, //设备类型参数
  }) {
    if (!_devices.containsKey(macAddress)) {
      BluetoothDeviceManager manager;
      switch (deviceType) {
        case DeviceType.analyzer:
          manager = AnalyzerDeviceManager(
            deviceName: deviceName,
            macAddress: macAddress,
          );
          break;
        case DeviceType.libre2:
          manager = Libre2DeviceManager(
            deviceName: deviceName,
            macAddress: macAddress,
          );
          break;
      }

      _devices[macAddress] = manager;
    }
  }

  // 移除设备
  void removeDevice(String macAddress) {
    _devices.remove(macAddress);
  }

  // 获取设备管理器
  BluetoothDeviceManager? getDevice(String macAddress) {
    return _devices[macAddress];
  }

  // 获取所有设备
  List<BluetoothDeviceManager> getAllDevices() {
    return _devices.values.toList();
  }

  // 连接指定设备
  Future<void> connectDevice(String macAddress) async {
    final device = _devices[macAddress];
    if (device != null) {
      await device.connect();
    }
  }

  // 断开指定设备
  Future<void> disconnectDevice(String macAddress) async {
    final device = _devices[macAddress];
    if (device != null) {
      await device.disconnect();
    }
  }

  // 处理连接状态变化
  void handleConnectionStateChange(BluetoothDeviceEntity device) {
    final deviceManager = _findDeviceByMac(device.macAddress ?? '');
    if (deviceManager != null) {
      deviceManager.handleConnectionStateChange(device);
    }
  }

  // 处理数据接收
  void handleCharacteristicChanged(String macAddress, String characteristicUuid, String data) {
    final deviceManager = _findDeviceByMac(macAddress);
    if (deviceManager != null && deviceManager.isConnected) {
      deviceManager.parseData(characteristicUuid, data);
    }
  }

  // 根据MAC地址查找设备管理器
  BluetoothDeviceManager? _findDeviceByMac(String macAddress) {
    for (var entry in _devices.entries) {
      if (entry.value.macAddress.toLowerCase() == macAddress.toLowerCase()) {
        return entry.value;
      }
    }
    return null;
  }
}

// 设备类型
enum DeviceType {
  analyzer,
  libre2,
}
