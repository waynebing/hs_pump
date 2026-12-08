import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:ecare_health_flutter/ble_platform/bridge/cgm_sdk_bridge_channel.dart';
import 'package:ecare_health_flutter/ble_platform/core/device_kind.dart';
import 'package:ecare_health_flutter/ble_platform/devices/cgm/cgm_slot_coordinator.dart';
import 'package:ecare_health_flutter/ble_platform/devices/libre2_cgm/libre2_cgm_ble_transport.dart';
import 'package:ecare_health_flutter/ble_platform/devices/libre2_cgm/libre2_cgm_protocol_constants.dart';
import 'package:ecare_health_flutter/ble_platform/transport/ble_platform_channel.dart';
import 'package:ecare_health_flutter/channels/ble_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/algorithm_results_entity.dart';
import 'package:ecare_health_flutter/entity/bluetooth_device_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/byte_utils.dart';

/// Libre2 CGM on Android: BlePlatform GATT + librex SDK bridge.
class Libre2CgmBridge {
  Libre2CgmBridge._();

  static final Libre2CgmBridge instance = Libre2CgmBridge._();

  static const String _tag = 'Libre2CgmBridge';

  BleChannel? _channel;
  Libre2CgmBleTransport? _transport;
  Timer? _connectTimeoutTimer;
  bool _sessionReadyHandled = false;

  void attach(BleChannel channel) {
    _channel = channel;
  }

  bool get isSupported =>
      Platform.isAndroid && BlePlatformChannel.instance.isNativeSupported;

  bool get isPlatformManaged => isSupported && _transport != null;

  Future<void> connect(Map<String, String> deviceMap) async {
    if (!isSupported) return;
    final channel = _channel;
    if (channel == null) return;

    final name = deviceMap['bluetoothName'] ?? '';
    final mac = deviceMap['macAddress'] ?? '';
    if (mac.isEmpty) return;

    channel.isLibre2ServiceReady = false;
    channel.conphase = 1;
    channel.mLibre2BluetoothDevice = null;
    channel.mLibre2DeviceName = name;
    channel.mLibre2DeviceMac = mac;
    channel.libre2DeviceParams['bluetoothName'] = name;
    channel.libre2DeviceParams['macAddress'] = mac;

    _transport ??= Libre2CgmBleTransport(
      onConnectionState: _onConnectionState,
      onNotify: _onNotify,
    );

    _sessionReadyHandled = false;
    _startConnectTimeoutTimer();
    LogUtil().logI(tag: _tag, msg: 'connect mac=$mac');
    await _transport!.connect(mac: mac, name: name);
  }

  Future<void> disconnect({bool notifyUi = true}) async {
    _stopConnectTimeoutTimer();
    _sessionReadyHandled = false;
    final channel = _channel;
    if (channel != null) {
      final shouldNotify = notifyUi && channel.isLibre2ServiceReady;
      channel.isLibre2ServiceReady = false;
      channel.isLibre2Connected = false;
      channel.isLibre2Connecting = false;
      channel.mLibre2BluetoothDevice = null;
      CgmSlotCoordinator.instance.onDisconnected();
      if (shouldNotify) {
        _emitUiRefresh(channel, state: 0);
      }
    }
    await _transport?.disconnect();
  }

  Future<void> handleAuthenticateStreamResult(Map<String, dynamic> data) async {
    final channel = _channel;
    if (channel == null || !isPlatformManaged) return;

    final bArr3Hex = data['bArr3Hex'] as String? ?? '';
    channel.contactInt = data['contactInt'] as int? ?? 0;
    if (bArr3Hex.isNotEmpty) {
      channel.conphase = 3;
      await _transport?.writeLoginCommand(ByteUtil.hexStringToBytes(bArr3Hex));
    } else {
      await disconnect();
    }
  }

  Future<void> handleCheckContactIntResult(Map<String, dynamic> data) async {
    final channel = _channel;
    if (channel == null || !isPlatformManaged) return;

    channel.contactInt = data['contactInt'] as int? ?? 0;
    if (channel.contactInt > 0) {
      channel.conphase = 4;
      await _transport?.enableDataNotify();
    } else {
      await disconnect();
    }
  }

  void handleParseGlucoseResult(AlgorithmResultsData? glucoseData) {
    if (!isPlatformManaged) return;
    EventBus().emit(EventBusName.BLE_GLUCOSE_RESULT, glucoseData);
  }

  void _onConnectionState(String state) {
    final channel = _channel;
    if (channel == null) return;

    switch (state) {
      case 'CONNECTING':
        channel.isLibre2Connecting = true;
        channel.isLibre2Connected = false;
      case 'CONNECTED':
        channel.isLibre2Connecting = true;
        channel.isLibre2Connected = true;
      case 'READY':
        if (_sessionReadyHandled) return;
        _sessionReadyHandled = true;
        _stopConnectTimeoutTimer();
        channel.isLibre2Connecting = false;
        channel.isLibre2Connected = true;
        channel.isLibre2ServiceReady = true;
        channel.conphase = 2;
        CgmSlotCoordinator.instance.onSessionReady(
          deviceKind: DeviceKind.libre2Cgm,
          mac: channel.mLibre2DeviceMac,
        );
        channel.mLibre2BluetoothDevice = BluetoothDeviceEntity()
          ..bluetoothName = channel.mLibre2DeviceName
          ..macAddress = channel.mLibre2DeviceMac
          ..state = 2;
        _emitUiRefresh(channel, state: 2);
        unawaited(_transport?.writeLoginCommand([32]));
      case 'DATA_NOTIFY':
        LogUtil().logI(tag: _tag, msg: 'data notify enabled');
      case 'DISCONNECTED':
      case 'ERROR':
        unawaited(disconnect(notifyUi: state == 'DISCONNECTED'));
    }
  }

  Future<void> _onNotify(String characteristicUuid, String payloadHex) async {
    final channel = _channel;
    if (channel == null) return;

    if (_uuidMatches(
      characteristicUuid,
      Libre2CgmProtocolConstants.loginCharacteristic,
    )) {
      await _parseAuth(payloadHex);
    } else if (_uuidMatches(
      characteristicUuid,
      Libre2CgmProtocolConstants.dataCharacteristic,
    )) {
      await _parseData(payloadHex);
    }
  }

  Future<void> _parseAuth(String valueHex) async {
    final channel = _channel;
    if (channel == null) return;

    final dataArray = ByteUtil.hexStringToBytes(valueHex);
    if (channel.conphase == 2) {
      if (dataArray.length != 14) {
        await disconnect();
        return;
      }
      final sensorAuthKey =
          await LocalStorage.get(LocalStorageKey.LIBRE2_AUTH_KEY) ?? '';
      final tagId = await LocalStorage.get(LocalStorageKey.NFC_TAG_ID) ?? '';
      if (sensorAuthKey.isNotEmpty && tagId.isNotEmpty) {
        await CgmSdkBridgeChannel.instance.authenticateStream({
          'bluetoothName': channel.mLibre2DeviceName,
          'macAddress': channel.mLibre2DeviceMac,
          'value': valueHex,
          'tagId': tagId,
          'sensorAuthKey': sensorAuthKey,
          'contactInt': channel.contactInt,
        });
      } else {
        await disconnect();
      }
    } else if (channel.conphase == 3) {
      if (dataArray.length == 7) {
        channel.buf25.setRange(0, dataArray.length, dataArray);
      } else if (dataArray.length == 18) {
        channel.buf25.setRange(7, 7 + dataArray.length, dataArray);
        await CgmSdkBridgeChannel.instance.checkContactInt({
          'bluetoothName': channel.mLibre2DeviceName,
          'macAddress': channel.mLibre2DeviceMac,
          'value': ByteUtil.bytesToHexString(channel.buf25),
          'contactInt': channel.contactInt,
        });
      } else {
        await disconnect();
      }
    }
  }

  Future<void> _parseData(String valueHex) async {
    final channel = _channel;
    if (channel == null) return;

    final dataArray = ByteUtil.hexStringToBytes(valueHex);
    final length = dataArray.length;
    if (length == 20) {
      channel.packet.setRange(0, dataArray.length, dataArray);
      channel.pack1 = true;
      channel.pack2 = false;
    } else if (length == 18) {
      if (channel.pack1) {
        channel.packet.setRange(20, 20 + dataArray.length, dataArray);
        channel.pack2 = true;
      }
    } else if (length == 8) {
      if (channel.pack1 && channel.pack2) {
        channel.pack1 = false;
        channel.pack2 = false;
        channel.packet.setRange(38, 38 + dataArray.length, dataArray);

        final patient = await DBUtil().getSinglePatient();
        final activeTimeSeconds =
            MyDateUtil.getMillisecondsTime(patient?.cgmStartTime ?? '') ~/ 1000;
        var cgmSN = patient?.cgmSn ?? '';
        if (cgmSN.isEmpty) {
          cgmSN = await LocalStorage.get(LocalStorageKey.CGM_SN_KEY) ?? '';
        }
        final lastMeasureValue = await _resolveLastMeasureValue(
          channel.packet,
          activeTimeSeconds,
          cgmSN,
        );
        final calibration =
            await LocalStorage.get(LocalStorageKey.NFC_CALIBRATION) ?? '';
        await CgmSdkBridgeChannel.instance.parseGluData({
          'bluetoothName': channel.mLibre2DeviceName,
          'macAddress': channel.mLibre2DeviceMac,
          'value': ByteUtil.bytesToHexString(channel.packet),
          'contactInt': channel.contactInt,
          'calibration': calibration,
          'sensorType': SensorType.LIBRE2_TYPE,
          'activeTimeSeconds': activeTimeSeconds,
          'lastMeasureValue': lastMeasureValue,
        });
      }
    }
  }

  Future<double> _resolveLastMeasureValue(
    Uint8List bleData,
    int activeTimeSeconds,
    String cgmSN,
  ) async {
    if (bleData.length < 44 || cgmSN.isEmpty) {
      return 0;
    }
    int runTimeBleMin = ByteUtil.unsignedBytesToInt(bleData[42], bleData[43]);
    final curTimeMin = DateTime.now().millisecondsSinceEpoch ~/ 60000;
    final startTimeMin = activeTimeSeconds ~/ 60;
    var startTimeBleSec = (curTimeMin - runTimeBleMin) * 60;
    if (startTimeMin > 0) {
      runTimeBleMin = curTimeMin - startTimeMin;
      startTimeBleSec = startTimeMin * 60;
    }
    final idTimeSec = startTimeBleSec + runTimeBleMin * 60;
    final oneMinAgoGluTime = MyDateUtil.formatyDateMdHmss(
      DateTime.fromMillisecondsSinceEpoch((idTimeSec - 60) * 1000),
    );
    return DBUtil().getCgmGlucoseValueByMeasureTime(cgmSN, oneMinAgoGluTime);
  }

  void _startConnectTimeoutTimer() {
    _stopConnectTimeoutTimer();
    _connectTimeoutTimer = Timer.periodic(const Duration(seconds: 45), (_) async {
      _stopConnectTimeoutTimer();
      final channel = _channel;
      if (channel == null) return;
      if (channel.isLibre2Connected || channel.isLibre2Connecting) {
        await disconnect(notifyUi: false);
      }
      final deviceMap = Map<String, String>.from(channel.libre2DeviceParams);
      if (deviceMap.isNotEmpty) {
        await connect(deviceMap);
      }
    });
  }

  void _stopConnectTimeoutTimer() {
    _connectTimeoutTimer?.cancel();
    _connectTimeoutTimer = null;
  }

  void _emitUiRefresh(BleChannel channel, {required int state}) {
    final entity = BluetoothDeviceEntity()
      ..bluetoothName = channel.mLibre2DeviceName.isNotEmpty
          ? channel.mLibre2DeviceName
          : channel.mLibre2BluetoothDevice?.bluetoothName
      ..macAddress = channel.mLibre2DeviceMac.isNotEmpty
          ? channel.mLibre2DeviceMac
          : channel.mLibre2BluetoothDevice?.macAddress
      ..state = state;
    EventBus().emit(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE_LIBRE2, entity);
  }

  bool _uuidMatches(String? left, String right) {
    String core(String value) {
      final lower = value.toLowerCase();
      if (lower.length >= 8) {
        return lower.substring(4, 8);
      }
      return lower;
    }
    return core(left ?? '') == core(right);
  }
}
