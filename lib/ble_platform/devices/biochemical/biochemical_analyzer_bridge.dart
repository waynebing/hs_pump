import 'package:ecare_health_flutter/ble_platform/devices/biochemical/biochemical_ble_transport.dart';
import 'package:ecare_health_flutter/ble_platform/devices/biochemical/biochemical_slot_coordinator.dart';
import 'package:ecare_health_flutter/ble_platform/transport/ble_platform_channel.dart';
import 'package:ecare_health_flutter/channels/ble_channel.dart';import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/entity/bluetooth_device_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

/// Biochemical analyzer entry: BlePlatform GATT + Flutter protocol pipeline.
class BiochemicalAnalyzerBridge {
  BiochemicalAnalyzerBridge._();

  static final BiochemicalAnalyzerBridge instance = BiochemicalAnalyzerBridge._();

  static const String _tag = 'BiochemicalAnalyzerBridge';

  BiochemicalBleTransport? _transport;
  BleChannel? _bleChannel;

  void attach(BleChannel channel) {
    _bleChannel = channel;
  }

  bool get isSupported => BlePlatformChannel.instance.isNativeSupported;

  Future<void> startScanAnalyzer({
    String? deviceName,
    String? deviceMac,
  }) async {
    if (!isSupported) return;
    final channel = _bleChannel;
    if (channel == null) return;

    if ((deviceName ?? '').isNotEmpty && (deviceMac ?? '').isNotEmpty) {
      channel.mAnalyzerName = deviceName ?? '';
      channel.mAnalyzerMac = deviceMac ?? '';
    }

    _transport ??= BiochemicalBleTransport(
      onConnectionState: (state, mac, name) {
        _emitConnectionState(channel, state, mac, name);
      },
    );

    LogUtil().logI(tag: _tag, msg: 'startScanAnalyzer mac=$deviceMac');
    await _transport!.startScan(
      targetMac: deviceMac ?? channel.mAnalyzerMac,
      targetName: deviceName ?? channel.mAnalyzerName,
    );
  }

  Future<void> disconnect() async {
    await _transport?.disconnect();
    await _transport?.stopScan();
  }

  Future<void> connect({
    required String macAddress,
    required String bluetoothName,
  }) async {
    if (!isSupported) return;
    final channel = _bleChannel;
    if (channel == null) return;

    channel.mAnalyzerName = bluetoothName;
    channel.mAnalyzerMac = macAddress;

    _transport ??= BiochemicalBleTransport(
      onConnectionState: (state, mac, name) {
        _emitConnectionState(channel, state, mac, name);
      },
    );

    LogUtil().logI(
      tag: _tag,
      msg: 'connect mac=$macAddress name=$bluetoothName',
    );
    await _transport!.stopScan();
    await _transport!.connect(mac: macAddress, name: bluetoothName);
  }

  Future<void> stopScan() async {
    await _transport?.stopScan();
  }

  void _emitConnectionState(
    BleChannel channel,
    String state,
    String mac,
    String name,
  ) {
    final entity = BluetoothDeviceEntity()
      ..macAddress = mac
      ..bluetoothName = name;
    if (state == 'CONNECTED' || state == 'READY') {
      channel.isAnalyzerConnected = state == 'READY';
      channel.isAnalyzerConnecting = state != 'READY';
      entity.state = state == 'READY' ? 2 : 1;
      if (state == 'READY') {
        BiochemicalSlotCoordinator.instance.onSessionReady(mac: mac);
      }
    } else if (state == 'DISCONNECTED') {
      channel.isAnalyzerConnected = false;
      channel.isAnalyzerConnecting = false;
      entity.state = 0;
      BiochemicalSlotCoordinator.instance.onDisconnected();
    } else if (state == 'CONNECTING') {
      channel.isAnalyzerConnecting = true;
      entity.state = 1;
    }
    EventBus().emit(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE, entity);
  }
}
