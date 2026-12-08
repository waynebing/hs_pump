import 'dart:io';

import 'package:ecare_health_flutter/channels/ble_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/entity/bluetooth_device_entity.dart';
import 'package:ecare_health_flutter/utils/ble_manager.dart';

class AnalyzerDeviceManager extends BluetoothDeviceManager {
  AnalyzerDeviceManager({
    required super.deviceName,
    required super.macAddress,
  });

  @override
  Future<void> connect() async {
    if (isConnected || isConnecting) return;
    isConnecting = true;
    Map<String, String> params = {
      'bluetoothName': deviceName,
      'macAddress': macAddress,
    };
    await BleChannel().connectBle(params);
  }

  @override
  Future<void> disconnect() async {
    if (!isConnected && !isConnecting) return;
    isConnected = false;
    isConnecting = false;
    Map<String, String> params = {
      'bluetoothName': deviceName,
      'macAddress': macAddress,
    };

    await BleChannel().disconnectBle(params);
  }

  @override
  Future<void> enableNotifications() async {
    String notifyCharacteristic;
    if (Platform.isAndroid) {
      notifyCharacteristic = AnalyzerBleUUID.android_notifyCharacteristic;
    } else {
      notifyCharacteristic = AnalyzerBleUUID.iOS_notifyCharacteristic;
    }

    Map<String, dynamic> params = {};
    params['bluetoothName'] = deviceName;
    params['macAddress'] = macAddress;
    params['serviceUUID'] = '';
    params['characteristicUUID'] = notifyCharacteristic;
    params['descriptorUUID'] = AnalyzerBleUUID.android_descriptorUUID;
    params['property'] = 1;
    params['enable'] = true;

    await BleChannel().enableNotification(params);
  }

  @override
  Future<void> parseData(String characteristicUuid, String data) async {

  }

  @override
  void handleConnectionStateChange(BluetoothDeviceEntity device) {
    updateBaseConnectionState(device);
    if (device.state == 2) {
      // 连接成功后自动启用通知
      enableNotifications();
    }
    EventBus().emit(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE, device);
  }
}