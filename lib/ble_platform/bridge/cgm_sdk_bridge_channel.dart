import 'dart:io';

import 'package:ecare_health_flutter/channels/channel_name.dart';
import 'package:flutter/services.dart';

/// CGM native SDK bridge (Libre2 librex / Eaglenos).
class CgmSdkBridgeChannel {
  CgmSdkBridgeChannel._();
  static final CgmSdkBridgeChannel instance = CgmSdkBridgeChannel._();

  static const MethodChannel _channel =
      MethodChannel(ChannelName.CGM_SDK_BRIDGE_METHOD_CHANNEL);

  bool get isSupported => Platform.isAndroid || Platform.isIOS;

  Future<void> authenticateStream(Map<String, dynamic> params) async {
    await _invokeWithLegacyFallback(
      'authenticateStream',
      params,
      legacyMethod: 'ble_authenticateStream',
    );
  }

  Future<void> checkContactInt(Map<String, dynamic> params) async {
    await _invokeWithLegacyFallback(
      'checkContactInt',
      params,
      legacyMethod: 'ble_checkContactInt',
    );
  }

  Future<void> parseGluData(Map<String, dynamic> params) async {
    await _invokeWithLegacyFallback(
      'parseGluData',
      params,
      legacyMethod: 'ble_parseGluData',
    );
  }

  Future<dynamic> correctGlucose(Map<String, dynamic> params) async {
    if (!isSupported) {
      return _legacyBleChannel?.invokeMethod('ble_correctGluData', params);
    }
    try {
      return await _channel.invokeMethod('correctGlucose', params);
    } on PlatformException catch (e) {
      if (e.code != 'notImplemented') rethrow;
      return _legacyBleChannel?.invokeMethod('ble_correctGluData', params);
    }
  }

  MethodChannel? _legacyBleChannel;
  void bindLegacyBleMethodChannel(MethodChannel channel) {
    _legacyBleChannel = channel;
  }

  Future<void> _invokeWithLegacyFallback(
    String method,
    Map<String, dynamic> params, {
    required String legacyMethod,
  }) async {
    if (!isSupported) {
      await _legacyBleChannel?.invokeMethod(legacyMethod, params);
      return;
    }
    try {
      await _channel.invokeMethod<void>(method, params);
    } on PlatformException catch (e) {
      if (e.code != 'notImplemented') rethrow;
      await _legacyBleChannel?.invokeMethod(legacyMethod, params);
    }
  }
}
