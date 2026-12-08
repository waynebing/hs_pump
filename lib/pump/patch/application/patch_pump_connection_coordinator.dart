import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/patch/application/patch_pump_service.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/utils/ble_permission_manager.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

/// 贴敷泵 BLE 连接协调：应用级重连（对齐联影 [UtouchPumpConnectionCoordinator]）。
///
/// 亮屏/回前台、断线退避、系统蓝牙开关均在此层完成。泵生命周期（充盈/排气/植入/输注）
/// 与 GATT 连接独立：掉线只更新 [PatchPumpConnectionState]，不重置佩戴状态。
class PatchPumpConnectionCoordinator with WidgetsBindingObserver {
  static const String _tag = 'PatchPumpConn';
  static const Duration _ensureConnectedThrottle = Duration(seconds: 2);
  static const Duration _appResumeThrottle = Duration(seconds: 30);
  static const List<Duration> _retryDelays = [
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 10),
    Duration(seconds: 20),
  ];
  static const int _maxBleConnectRetries = 4;

  PatchPumpConnectionCoordinator._();
  static final PatchPumpConnectionCoordinator instance =
      PatchPumpConnectionCoordinator._();

  PatchPumpService? _service;
  bool _connecting = false;
  bool _autoReconnectEnabled = true;
  bool _adapterOff = false;
  bool _seenAdapterOff = false;
  bool _suppressDisconnectRetry = false;
  bool _lifecycleObserverInstalled = false;
  int _retryCount = 0;
  Timer? _retryTimer;
  DateTime? _lastEnsureConnectedAt;
  DateTime? _lastAppResumeReconnectAt;
  StreamSubscription<BluetoothAdapterState>? _adapterStateSub;

  void attach(PatchPumpService service) {
    if (identical(_service, service)) {
      _wireService(service);
      return;
    }
    _unwireService(_service);
    _service = service;
    _autoReconnectEnabled = true;
    _wireService(service);
    _ensureBluetoothAdapterMonitor();
    _ensureAppLifecycleMonitor();
    LogUtil().logI(tag: _tag, msg: 'attached');
    unawaited(_bootstrapAttached(service));
  }

  void detach(PatchPumpService service) {
    if (!identical(_service, service)) return;
    _unwireService(service);
    _service = null;
    _connecting = false;
    _resetBleConnectRetry();
    LogUtil().logI(tag: _tag, msg: 'detached');
  }

  /// 解绑后禁止自动重连，直到下次 [attach] 或 [resumeAutoReconnect]。
  void stopAutoReconnect() {
    _autoReconnectEnabled = false;
    _connecting = false;
    _resetBleConnectRetry();
  }

  void resumeAutoReconnect() {
    _autoReconnectEnabled = true;
  }

  Future<void> onAppResumed() async {
    if (!_autoReconnectEnabled) return;
    _ensureBluetoothAdapterMonitor();
    if (_adapterOff) {
      LogUtil().logI(tag: _tag, msg: 'onAppResumed skip: bluetooth off');
      return;
    }
    final now = DateTime.now();
    if (_lastAppResumeReconnectAt != null &&
        now.difference(_lastAppResumeReconnectAt!) < _appResumeThrottle) {
      return;
    }
    final service = _service;
    if (service == null || service.isDisposed) return;
    _retryCount = 0;
    if (await service.isSessionReady() && service.snapshot.isReady) {
      _resetBleConnectRetry();
      _lastAppResumeReconnectAt = now;
      return;
    }
    if (!service.shouldAutoReconnectBle) return;
    _lastAppResumeReconnectAt = now;
    LogUtil().logI(tag: _tag, msg: 'onAppResumed -> ensureConnected');
    await ensureConnectedIfBound(reason: 'appResumed', bypassThrottle: true);
  }

  Future<void> ensureConnectedIfBound({
    String reason = 'ensure',
    bool bypassThrottle = false,
  }) async {
    final service = _service;
    if (service == null ||
        service.isDisposed ||
        _connecting ||
        !_autoReconnectEnabled) {
      return;
    }
    _ensureBluetoothAdapterMonitor();
    if (_adapterOff) {
      LogUtil().logI(tag: _tag, msg: 'ensureConnected skip: bluetooth off');
      return;
    }
    if (service.bindFlowInProgress) {
      LogUtil().logI(tag: _tag, msg: 'ensureConnected skip: bind flow');
      return;
    }
    if (!bypassThrottle && _isEnsureThrottled()) {
      return;
    }
    if (await service.isSessionReady() && service.snapshot.isReady) {
      _resetBleConnectRetry();
      return;
    }
    if (!service.shouldAutoReconnectBle &&
        service.snapshot.lifecycleStage == PatchPumpLifecycleStage.disconnected) {
      await service.hydrateFromLocalStore();
    }
    if (!service.shouldAutoReconnectBle) {
      LogUtil().logI(
        tag: _tag,
        msg: 'ensureConnected skip: stage=${service.snapshot.lifecycleStage.name}',
      );
      return;
    }
    if (!await _ensureBlePermissions()) {
      LogUtil().logW(
        tag: _tag,
        msg: 'ensureConnected skipped: bluetooth permission denied',
      );
      return;
    }

    _lastEnsureConnectedAt = DateTime.now();
    _connecting = true;
    try {
      LogUtil().logI(
        tag: _tag,
        msg: 'ensureConnected reason=$reason sn=${service.snapshot.sn} '
            'mac=${service.snapshot.mac} stage=${service.snapshot.lifecycleStage.name}',
      );
      final result = await service.reconnectBound(reason: reason);
      if (await service.isSessionReady() && service.snapshot.isReady) {
        _resetBleConnectRetry();
        return;
      }
      if (!result.isSuccess) {
        LogUtil().logW(
          tag: _tag,
          msg: 'ensureConnected failed: ${result.message}',
        );
        _scheduleBleConnectRetry('ensureFailed:$reason');
      }
    } catch (e) {
      LogUtil().logE(tag: _tag, msg: 'ensureConnected error: $e');
      _scheduleBleConnectRetry('error');
    } finally {
      _connecting = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(onAppResumed());
    }
  }

  Future<void> _bootstrapAttached(PatchPumpService service) async {
    await service.hydrateFromLocalStore();
    if (!identical(_service, service) || service.isDisposed) return;
    await ensureConnectedIfBound(reason: 'attach', bypassThrottle: true);
  }

  void _wireService(PatchPumpService service) {
    service.onTransportDisconnected = _onTransportDisconnected;
    service.onSessionReadyForReconnect = _onSessionReady;
    service.onNativeErrorForReconnect = _onNativeError;
  }

  void _unwireService(PatchPumpService? service) {
    if (service == null) return;
    if (identical(service.onTransportDisconnected, _onTransportDisconnected)) {
      service.onTransportDisconnected = null;
    }
    if (identical(service.onSessionReadyForReconnect, _onSessionReady)) {
      service.onSessionReadyForReconnect = null;
    }
    if (identical(service.onNativeErrorForReconnect, _onNativeError)) {
      service.onNativeErrorForReconnect = null;
    }
  }

  void _onSessionReady() {
    _resetBleConnectRetry();
  }

  void _onNativeError() {
    if (_autoReconnectEnabled && _service?.shouldAutoReconnectBle == true) {
      _scheduleBleConnectRetry('nativeError');
    }
  }

  void _onTransportDisconnected(String reason) {
    final service = _service;
    if (service == null || service.isDisposed) return;
    if (!_autoReconnectEnabled ||
        _adapterOff ||
        _suppressDisconnectRetry ||
        service.bindFlowInProgress) {
      return;
    }
    if (reason == 'bluetoothOff' || reason == 'bluetoothOnClearZombie') {
      return;
    }
    if (!service.shouldAutoReconnectBle) {
      LogUtil().logI(
        tag: _tag,
        msg: 'disconnected skip retry stage=${service.snapshot.lifecycleStage.name}',
      );
      return;
    }
    _scheduleBleConnectRetry('disconnected');
  }

  void _ensureAppLifecycleMonitor() {
    if (_lifecycleObserverInstalled) return;
    WidgetsBinding.instance.addObserver(this);
    _lifecycleObserverInstalled = true;
  }

  void _ensureBluetoothAdapterMonitor() {
    if (_adapterStateSub != null) return;
    _adapterStateSub = FlutterBluePlus.adapterState.listen((state) {
      unawaited(_onBluetoothAdapterState(state));
    });
    LogUtil().logI(tag: _tag, msg: 'bluetooth adapter monitor started');
  }

  Future<void> _onBluetoothAdapterState(BluetoothAdapterState state) async {
    if (state == BluetoothAdapterState.off ||
        state == BluetoothAdapterState.turningOff) {
      _seenAdapterOff = true;
      await _handleBluetoothAdapterOff();
      return;
    }
    if (state == BluetoothAdapterState.on) {
      if (!_seenAdapterOff) {
        _adapterOff = false;
        return;
      }
      _seenAdapterOff = false;
      await _handleBluetoothAdapterOn();
    }
  }

  Future<void> _handleBluetoothAdapterOff() async {
    if (_adapterOff) return;
    _adapterOff = true;
    _connecting = false;
    _resetBleConnectRetry();
    LogUtil().logW(tag: _tag, msg: 'bluetooth off -> disconnect patch pump');
    _suppressDisconnectRetry = true;
    try {
      await _service?.disconnect();
    } catch (e) {
      LogUtil().logW(tag: _tag, msg: 'bluetooth off disconnect error: $e');
    } finally {
      _suppressDisconnectRetry = false;
    }
  }

  Future<void> _handleBluetoothAdapterOn() async {
    _adapterOff = false;
    if (!_autoReconnectEnabled) {
      LogUtil().logI(tag: _tag, msg: 'bluetooth on skip: auto reconnect off');
      return;
    }
    _retryCount = 0;
    LogUtil().logI(tag: _tag, msg: 'bluetooth on -> ensureConnected in 3s');
    await Future<void>.delayed(const Duration(seconds: 3));
    if (_adapterOff) return;
    try {
      if (await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
        return;
      }
    } catch (_) {
      return;
    }
    final service = _service;
    if (service != null && await service.isSessionReady()) {
      LogUtil().logW(
        tag: _tag,
        msg: 'bluetooth on: clearing zombie session before reconnect',
      );
      _suppressDisconnectRetry = true;
      try {
        await service.disconnect();
      } finally {
        _suppressDisconnectRetry = false;
      }
    }
    await ensureConnectedIfBound(reason: 'bluetoothOn', bypassThrottle: true);
  }

  Future<bool> _ensureBlePermissions() async {
    final mgr = BluetoothPermissionManager();
    if (await mgr.areAllPermissionsGranted()) {
      return true;
    }
    LogUtil().logI(
      tag: _tag,
      msg: 'BLE permissions missing, requesting before connect',
    );
    if (Platform.isAndroid) {
      if (!await mgr.ensurePermissionsForBleConnect(
        promptSettingsOnDenied: true,
      )) {
        return false;
      }
      return mgr.isLocationServiceEnabled();
    }
    return mgr.prepareForBleScan();
  }

  bool _isEnsureThrottled() {
    final last = _lastEnsureConnectedAt;
    if (last == null) return false;
    return DateTime.now().difference(last) < _ensureConnectedThrottle;
  }

  void _resetBleConnectRetry() {
    _retryCount = 0;
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  void _scheduleBleConnectRetry(String reason) {
    if (!_autoReconnectEnabled) return;
    if (_retryTimer != null) return;
    if (_retryCount >= _maxBleConnectRetries) {
      LogUtil().logW(
        tag: _tag,
        msg: 'ble connect retry exhausted reason=$reason',
      );
      return;
    }
    final delay = _retryDelays[math.min(_retryCount, _retryDelays.length - 1)];
    _retryCount++;
    LogUtil().logI(
      tag: _tag,
      msg: 'schedule ble connect retry #$_retryCount in ${delay.inSeconds}s '
          'reason=$reason',
    );
    _retryTimer = Timer(delay, () async {
      _retryTimer = null;
      if (!_autoReconnectEnabled) return;
      final service = _service;
      if (service == null || service.isDisposed) return;
      if (await service.isSessionReady() && service.snapshot.isReady) {
        _resetBleConnectRetry();
        return;
      }
      await ensureConnectedIfBound(
        reason: 'retry:$reason',
        bypassThrottle: true,
      );
    });
  }
}
