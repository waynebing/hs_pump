import 'dart:convert';

import 'package:ecare_health_flutter/channels/channel_name.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/entity/algorithm_results_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:flutter/services.dart';

class NfcChannel {
  final String TAG = 'NfcChannel';

  static final NfcChannel _singleton = NfcChannel._init();
  static const basicMessageChannel = BasicMessageChannel(ChannelName.NFC_INFO_CHANNEL, StringCodec());
  late MethodChannel _methodChannel;

  factory NfcChannel() {
    return _singleton;
  }

  NfcChannel._init() {
    _methodChannel = MethodChannel(ChannelName.NFC_DATA_CHANNEL);
    basicMessageChannel.setMessageHandler((String? message) async {
      try {
        LogUtil().logE(tag: TAG, msg: message ?? 'basicMessageChannel return message');
        Map responseData = json.decode(message!);
        Map<String, dynamic> dataMap = json.decode(responseData['data']);
        AlgorithmResultsData? result = JsonConvert.fromJsonAsT<AlgorithmResultsData>(dataMap);
        EventBus().emit(EventBusName.SENSOR_STATUS, {
          'result': result,
          'rawNfcData': dataMap['rawNfcData'],
        });
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: e.toString());
      }
      return '';
    });
  }

  Future<String> activateSensor(int? sensorType) async {
    Map<String, int> params = {};
    params['sensorType'] = sensorType ?? SensorType.LIBREH_TYPE;
    print('$TAG: invoke => activateSensor');
    return await _methodChannel.invokeMethod('activate_sensor', params);
  }

  Future<String> readSensorInfo() async {
    print('$TAG: invoke => readSensorInfo');
    return await _methodChannel.invokeMethod('read_sensor_info');
  }

  Future<String> readSensorGlucose(int offsetTime, int num) async {
    print('$TAG: invoke => readSensorGlucose, offsetTime: $offsetTime, num: $num');
    return await _methodChannel.invokeMethod('read_sensor_glucose', {'offsetTime': offsetTime, 'number': num});
  }

  //仅iOS使用, 打开扫描弹窗
  Future openSensor() {
    print('$TAG: invoke => openSensor');
    return _methodChannel.invokeMethod('open_sensor_scan');
  }

  //仅iOS使用, 关闭扫描弹窗
  Future closeSensor({
    bool showSuccess = false,
    String successMessage = '数据读取成功',
    bool isError = false,
    String errorMessage = '',
  }) {
    print('$TAG: invoke => closeSensor');
    return _methodChannel.invokeMethod('close_sensor_scan', {
      'showSuccess': showSuccess,
      'successMessage': successMessage,
      'isError': isError,
      'errorMessage': errorMessage,
    });
  }

  //Libre2 启动蓝牙
  Future<String> enableStreaming() async {
    print('$TAG: invoke => enableStreaming');
    return await _methodChannel.invokeMethod('enableStreaming');
  }

  /// 仅iOS使用：执行后端返回的 NFC 激活指令（Libre2 远程激活）
  Future<String> executeNfcCommand(String commandHex) async {
    print('$TAG: invoke => executeNfcCommand');
    return await _methodChannel.invokeMethod('execute_nfc_command', {'command': commandHex});
  }

  /// 仅iOS Libre2：执行 scanner1 + scanner2 NFC 操作
  /// 返回 JSON: {"status":"Success", "data":"{\"numb\":123, \"payload\":\"hex...\"}"}
  Future<String> nfcScannerPhase() async {
    print('$TAG: invoke => nfcScannerPhase');
    return await _methodChannel.invokeMethod('nfc_scanner_phase');
  }

  /// 仅iOS Libre2：发送认证指令并返回响应数据
  /// 返回 JSON: {"status":"Success", "data":"{\"responseData\":\"hex...\"}"}
  Future<String> nfcAuthCommand(String commandHex) async {
    print('$TAG: invoke => nfcAuthCommand');
    return await _methodChannel.invokeMethod('nfc_auth_command', {'command': commandHex});
  }

  /// 仅iOS Libre2：读取全部 43 个加密数据块
  /// 返回 JSON: {"status":"Success", "data":"{\"buf\":\"hex...\", ...}"}
  Future<String> nfcReadEncryptedBlocks() async {
    print('$TAG: invoke => nfcReadEncryptedBlocks');
    return await _methodChannel.invokeMethod('nfc_read_encrypted_blocks');
  }
}
