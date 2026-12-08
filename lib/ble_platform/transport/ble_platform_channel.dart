import 'dart:async';
import 'dart:io';

import 'package:ecare_health_flutter/channels/channel_name.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:flutter/services.dart';

class BlePlatformChannel {
  BlePlatformChannel._();

  static final BlePlatformChannel instance = BlePlatformChannel._();

  static const String _tag = 'BlePlatformChannel';

  final MethodChannel _methodChannel = const MethodChannel(ChannelName.BLE_PLATFORM_METHOD_CHANNEL);
  final EventChannel _eventChannel = const EventChannel(ChannelName.BLE_PLATFORM_EVENT_CHANNEL);
  final StreamController<Map<String, dynamic>> _eventsController =
      StreamController<Map<String, dynamic>>.broadcast(sync: true);

  StreamSubscription<dynamic>? _nativeEventSub;
  Completer<void>? _eventReadyCompleter;

  bool get isNativeSupported => Platform.isAndroid || Platform.isIOS;

  Stream<Map<String, dynamic>> get events {
    _ensureEventSubscription();
    return _eventsController.stream;
  }

  void _ensureEventSubscription() {
    if (!isNativeSupported || _nativeEventSub != null) {
      return;
    }
    _eventReadyCompleter = Completer<void>();
    _nativeEventSub = _eventChannel.receiveBroadcastStream().listen(
      (dynamic data) {
        if (data is! Map) return;
        _eventsController.add(Map<String, dynamic>.from(data));
      },
      onError: (Object error, StackTrace stackTrace) {
        LogUtil().logE(tag: _tag, msg: 'event error: $error\n$stackTrace');
        _eventsController.addError(error, stackTrace);
      },
    );
    scheduleMicrotask(() {
      final completer = _eventReadyCompleter;
      if (completer != null && !completer.isCompleted) {
        completer.complete();
      }
    });
  }

  Future<void> waitForEventChannelReady() async {
    _ensureEventSubscription();
    final completer = _eventReadyCompleter;
    if (completer == null) return;
    try {
      await completer.future.timeout(const Duration(milliseconds: 500));
    } catch (_) {}
  }

  Future<bool> startScan({List<String>? serviceUuids}) async {
    if (!isNativeSupported) return false;
    await waitForEventChannelReady();
    final result = await _methodChannel.invokeMethod<bool>('startScan', {
      if (serviceUuids != null && serviceUuids.isNotEmpty) 'serviceUuids': serviceUuids,
    });
    return result ?? false;
  }

  Future<bool> stopScan() async {
    if (!isNativeSupported) return false;
    final result = await _methodChannel.invokeMethod<bool>('stopScan');
    return result ?? false;
  }

  Future<bool> connect({
    required String sessionId,
    required String deviceKind,
    required String mac,
    String? serviceUuid,
    String? notifyUuid,
    String? writeUuid,
    bool autoEnableNotify = true,
  }) async {
    if (!isNativeSupported) return false;
    await waitForEventChannelReady();
    final result = await _methodChannel.invokeMethod<bool>('connect', {
      'sessionId': sessionId,
      'deviceKind': deviceKind,
      'mac': mac,
      if (serviceUuid != null) 'serviceUuid': serviceUuid,
      if (notifyUuid != null) 'notifyUuid': notifyUuid,
      if (writeUuid != null) 'writeUuid': writeUuid,
      'autoEnableNotify': autoEnableNotify,
    });
    return result ?? false;
  }

  Future<bool> disconnect({required String sessionId}) async {
    if (!isNativeSupported) return false;
    final result = await _methodChannel.invokeMethod<bool>('disconnect', {
      'sessionId': sessionId,
    });
    return result ?? false;
  }

  Future<bool> isSessionReady({required String sessionId}) async {
    if (!isNativeSupported) return false;
    final result = await _methodChannel.invokeMethod<bool>('isSessionReady', {
      'sessionId': sessionId,
    });
    return result ?? false;
  }

  Future<bool> requestMtu({
    required String sessionId,
    int mtu = 247,
  }) async {
    if (!isNativeSupported) return false;
    final result = await _methodChannel.invokeMethod<bool>('requestMtu', {
      'sessionId': sessionId,
      'mtu': mtu,
    });
    return result ?? false;
  }

  Future<bool> writeCharacteristic({
    required String sessionId,
    required String serviceUuid,
    required String characteristicUuid,
    required String payloadHex,
    required String requestId,
  }) async {
    if (!isNativeSupported) return false;
    final result = await _methodChannel.invokeMethod<bool>('writeCharacteristic', {
      'sessionId': sessionId,
      'serviceUuid': serviceUuid,
      'characteristicUuid': characteristicUuid,
      'payloadHex': payloadHex,
      'requestId': requestId,
    });
    return result ?? false;
  }

  Future<bool> enableNotify({
    required String sessionId,
    required String serviceUuid,
    required String characteristicUuid,
  }) async {
    if (!isNativeSupported) return false;
    final result = await _methodChannel.invokeMethod<bool>('enableNotify', {
      'sessionId': sessionId,
      'serviceUuid': serviceUuid,
      'characteristicUuid': characteristicUuid,
    });
    return result ?? false;
  }

  Future<bool> readCharacteristic({
    required String sessionId,
    required String serviceUuid,
    required String characteristicUuid,
  }) async {
    if (!isNativeSupported) return false;
    final result = await _methodChannel.invokeMethod<bool>('readCharacteristic', {
      'sessionId': sessionId,
      'serviceUuid': serviceUuid,
      'characteristicUuid': characteristicUuid,
    });
    return result ?? false;
  }
}
