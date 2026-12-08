import 'dart:nativewrappers/_internal/vm/lib/typed_data_patch.dart';

import 'package:ecare_health_flutter/channels/ble_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/entity/bluetooth_device_entity.dart';
import 'package:ecare_health_flutter/utils/ble_manager.dart';

class Libre2DeviceManager extends BluetoothDeviceManager {
  int conphase = 0;
  int contactInt = 0;
  final Uint8List buf25 = Uint8List(25);
  bool pack1 = false;
  bool pack2 = false;
  final Uint8List packet = Uint8List(46);

  Libre2DeviceManager({
    required super.deviceName,
    required super.macAddress,
  });

  @override
  Future<void> connect() async {
    if (isConnected || isConnecting) return;

    conphase = 1;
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
    conphase = 0;
    contactInt = 0;
    pack1 = false;
    pack2 = false;

    Map<String, String> params = {
      'bluetoothName': deviceName,
      'macAddress': macAddress,
    };

    await BleChannel().disconnectBle(params);
  }

  @override
  Future<void> enableNotifications() async {
    Map<String, dynamic> params = {};
    params['bluetoothName'] = deviceName;
    params['macAddress'] = macAddress;
    params['serviceUUID'] = Libre2BleUUID.SERVICE_UUID;
    params['characteristicUUID'] = Libre2BleUUID.BLE_LOGIN_UUID;
    params['descriptorUUID'] = Libre2BleUUID.DESCRIPTOR_UUID;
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
