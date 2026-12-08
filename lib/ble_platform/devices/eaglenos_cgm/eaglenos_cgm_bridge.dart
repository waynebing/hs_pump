import 'package:ecare_health_flutter/ble_platform/core/device_kind.dart';
import 'package:ecare_health_flutter/ble_platform/devices/cgm/cgm_slot_coordinator.dart';
import 'package:ecare_health_flutter/ble_platform/devices/eaglenos_cgm/eaglenos_cgm_ble_transport.dart';
import 'package:ecare_health_flutter/ble_platform/transport/ble_platform_channel.dart';
import 'package:ecare_health_flutter/channels/ble_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/eaglenos/eaglenos_cgm_operator.dart';
import 'package:ecare_health_flutter/entity/bluetooth_device_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

/// Eaglenos CGM: BlePlatform GATT + Flutter protocol operator.
class EaglenosCgmBridge {
  EaglenosCgmBridge._();

  static final EaglenosCgmBridge instance = EaglenosCgmBridge._();

  static const String _tag = 'EaglenosCgmBridge';

  BleChannel? _channel;
  EaglenosCgmBleTransport? _transport;

  void attach(BleChannel channel) {
    _channel = channel;
  }

  bool get isSupported => BlePlatformChannel.instance.isNativeSupported;

  bool get isPlatformManaged => isSupported && _transport != null;

  Future<void> startScan({
    String? deviceName,
    String? deviceMac,
    bool bindDevice = false,
    bool showDialog = false,
  }) async {
    if (!isSupported) return;
    final channel = _channel;
    if (channel == null) return;

    channel.mEaglenosCgmName = deviceName ?? '';
    channel.mEaglenosCgmMac = deviceMac ?? '';
    channel.isCgmBind = bindDevice;
    channel.isShowDialog = showDialog;

    if ((deviceName ?? '').isNotEmpty && (deviceMac ?? '').isNotEmpty) {
      final deviceMap = <String, String>{
        'bluetoothName': deviceName ?? '',
        'macAddress': deviceMac ?? '',
      };
      if (!channel.isEaglenosConnecting && !channel.isEaglenosConnected) {
        channel.connectDeviceMap[deviceMac ?? ''] = deviceMap;
      }
    }

    _transport ??= EaglenosCgmBleTransport(
      onConnectionState: _onConnectionState,
      onNotify: _onNotify,
      onScanResult: _onScanResult,
    );

    LogUtil().logI(
      tag: _tag,
      msg: 'startScan name=$deviceName mac=$deviceMac',
    );
    await _transport!.startScan(
      targetMac: deviceMac ?? channel.mEaglenosCgmMac,
      targetName: deviceName ?? channel.mEaglenosCgmName,
      emitScanDialog: showDialog,
    );
  }

  Future<void> connect(Map<String, String> deviceMap) async {
    if (!isSupported) return;
    final channel = _channel;
    if (channel == null) return;

    channel.mEaglenosCgmName = deviceMap['bluetoothName'] ?? '';
    channel.mEaglenosCgmMac = deviceMap['macAddress'] ?? '';
    channel.mCgmBluetoothDevice = null;

    _transport ??= EaglenosCgmBleTransport(
      onConnectionState: _onConnectionState,
      onNotify: _onNotify,
      onScanResult: _onScanResult,
    );

    LogUtil().logI(
      tag: _tag,
      msg: 'connect mac=${channel.mEaglenosCgmMac}',
    );
    await _transport!.connect(
      mac: channel.mEaglenosCgmMac,
      name: channel.mEaglenosCgmName,
    );
  }

  Future<void> disconnect() async {
    CgmSlotCoordinator.instance.onDisconnected();
    final channel = _channel;
    if (channel != null) {
      channel.isEaglenosConnected = false;
      channel.isEaglenosConnecting = false;
      channel.mCgmBluetoothDevice = null;
      channel.cgmDeviceParams.clear();
    }
    await _transport?.disconnect();
    await _transport?.stopScan();
  }

  Future<void> release(Map<String, String> deviceMap) async {
    CgmSlotCoordinator.instance.onDisconnected();
    final channel = _channel;
    if (channel != null) {
      channel.connectDeviceMap.remove(deviceMap['macAddress']);
      if (channel.connectDeviceMap.isEmpty) {
        channel.isScanning = false;
      }
      channel.isEaglenosConnected = false;
      channel.isEaglenosConnecting = false;
      channel.mCgmBluetoothDevice = null;
    }
    await _transport?.disconnect();
    await _transport?.stopScan();
  }

  Future<void> stopScan() async {
    await _transport?.stopScan();
  }

  Future<bool> writeCharacteristic(String payloadHex) async {
    if (!isPlatformManaged || payloadHex.isEmpty) return false;
    return _transport!.writeCommandHex(payloadHex);
  }

  void _onConnectionState(String state, String mac, String name) {
    final channel = _channel;
    if (channel == null) return;

    final entity = BluetoothDeviceEntity()
      ..macAddress = mac
      ..bluetoothName = name;

    switch (state) {
      case 'CONNECTING':
        channel.isEaglenosConnecting = true;
        channel.isEaglenosConnected = false;
        entity.state = 1;
      case 'CONNECTED':
        channel.isEaglenosConnecting = true;
        channel.isEaglenosConnected = true;
        entity.state = 1;
      case 'READY':
        channel.isEaglenosConnecting = false;
        channel.isEaglenosConnected = true;
        channel.mCgmBluetoothDevice = entity..state = 2;
        channel.connectDeviceMap.remove(mac);
        CgmSlotCoordinator.instance.onSessionReady(
          deviceKind: DeviceKind.eaglenosCgm,
          mac: mac,
        );
        if (channel.isCgmBind) {
          EventBus().emit(
            EventBusName.EAGLENOS_CGM_DEVICE_STATE_CHANGE_BIND,
            channel.mCgmBluetoothDevice,
          );
        } else {
          EventBus().emit(
            EventBusName.EAGLENOS_CGM_DEVICE_STATE_CHANGE,
            channel.mCgmBluetoothDevice,
          );
        }
        return;
      case 'DISCONNECTED':
        channel.isEaglenosConnected = false;
        channel.isEaglenosConnecting = false;
        channel.mCgmBluetoothDevice = null;
        CgmSlotCoordinator.instance.onDisconnected();
        entity.state = 0;
        EventBus().emit(
          EventBusName.EAGLENOS_CGM_DEVICE_STATE_CHANGE,
          entity,
        );
        return;
    }
  }

  void _onNotify(String payloadHex) {
    final channel = _channel;
    if (channel == null) return;
    EaglenosCgmOperator.instance.parseEaglenosCGMData(
      payloadHex,
      channel.isCgmBind,
    );
  }

  void _onScanResult(String mac, String name) {
    final entity = BluetoothDeviceEntity()
      ..macAddress = mac
      ..bluetoothName = name;
    EventBus().emit(EventBusName.EAGLENOS_SCAN_RESULT, entity);
  }
}
