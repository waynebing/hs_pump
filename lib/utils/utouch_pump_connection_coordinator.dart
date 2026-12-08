import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:ecare_health_flutter/ble_platform/devices/utouch_pump/utouch_pump_slot_coordinator.dart';
import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/ble_permission_manager.dart';
import 'package:ecare_health_flutter/utils/ble_scan_coordinator.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:ecare_health_flutter/pump/utouch/utouch_pump_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

typedef UtouchPumpEventListener = void Function(Map<String, dynamic> event);

/// 联影泵 BLE 连接协调：应用级重连 + 事件分发（数据页 / 泵 Tab 共用）。
///
/// 亮屏/回前台、断线退避重试、原生卡死恢复均在此层完成，UI 无感知。
class UtouchPumpConnectionCoordinator {
  static const String _tag = 'UtouchPumpConn';
  static const Duration _ensureConnectedThrottle = Duration(seconds: 2);
  static const Duration _appResumeThrottle = Duration(seconds: 30);
  static const List<Duration> _retryDelays = [
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 10),
    Duration(seconds: 20),
  ];
  static const int _maxBleConnectRetries = 4;

  UtouchPumpConnectionCoordinator._();
  static final UtouchPumpConnectionCoordinator instance =
      UtouchPumpConnectionCoordinator._();

  final List<UtouchPumpEventListener> _listeners = [];
  bool _handlerInstalled = false;
  bool _connecting = false;
  bool _autoReconnectEnabled = true;
  bool _pairingBlocked = false;
  /// 系统蓝牙已关：断连后不调度重连，等 adapter on 再 ensureConnected。
  bool _adapterOff = false;
  /// 是否已观察到过 adapter off（避免订阅时首次 on 误触发重连）。
  bool _seenAdapterOff = false;
  /// 主动 disconnect 期间抑制断线退避重试（避免与 ensureConnected 抢跑）。
  bool _suppressDisconnectRetry = false;
  int _retryCount = 0;
  Timer? _retryTimer;
  DateTime? _lastEnsureConnectedAt;
  DateTime? _lastAppResumeReconnectAt;
  StreamSubscription<BluetoothAdapterState>? _adapterStateSub;

  void addListener(UtouchPumpEventListener listener) {
    if (!_listeners.contains(listener)) {
      _listeners.add(listener);
    }
    installEventHandler();
  }

  /// 将 EventChannel 处理器切换为协调器（绑定弹窗结束后需调用）。
  void installEventHandler() {
    UtouchPumpChannel.instance.setSerializedAsyncEventHandler(_dispatchEvent);
    _handlerInstalled = true;
    _ensureBluetoothAdapterMonitor();
  }

  /// 绑定弹窗等场景：手动把原生事件交给业务层与 UI 监听方。
  Future<void> forwardEvent(Map<String, dynamic> event) async {
    await _dispatchEvent(event);
  }

  void removeListener(UtouchPumpEventListener listener) {
    _listeners.remove(listener);
  }

  /// 绑定成功 / 重新提交配对码后恢复自动重连。
  void resumeAutoReconnect() {
    _pairingBlocked = false;
    _autoReconnectEnabled = true;
  }

  /// App 回前台 / 亮屏：会话未就绪则尝试重连（30s 节流）。
  Future<void> onAppResumed() async {
    if (!UtouchPumpChannel.instance.isNativeSupported || !_autoReconnectEnabled) {
      return;
    }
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
    if (await UtouchPumpChannel.instance.isSessionReady()) {
      _resetBleConnectRetry();
      _lastAppResumeReconnectAt = now;
      await UtouchPumpService.instance.ensureDataSyncPipeline('appResumed');
      return;
    }
    _lastAppResumeReconnectAt = now;
    LogUtil().logI(tag: _tag, msg: 'onAppResumed -> ensureConnected');
    await ensureConnectedIfBound(reason: 'appResumed', bypassThrottle: true);
  }

  void _ensureBluetoothAdapterMonitor() {
    if (_adapterStateSub != null || !UtouchPumpChannel.instance.isNativeSupported) {
      return;
    }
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
      // 订阅建立时会立刻推送当前状态；仅在曾经关过蓝牙后才主动重连。
      if (!_seenAdapterOff) {
        _adapterOff = false;
        return;
      }
      _seenAdapterOff = false;
      await _handleBluetoothAdapterOn();
    }
  }

  /// 系统蓝牙关闭：立刻断开泵会话并通知 UI（GATT 回调在关蓝牙时常丢失）。
  Future<void> _handleBluetoothAdapterOff() async {
    if (_adapterOff) {
      return;
    }
    _adapterOff = true;
    _connecting = false;
    _resetBleConnectRetry();
    LogUtil().logW(tag: _tag, msg: 'bluetooth off -> disconnect pump session');
    _suppressDisconnectRetry = true;
    try {
      try {
        await UtouchPumpChannel.instance.clearPendingHostCommands();
      } catch (_) {}
      try {
        await UtouchPumpChannel.instance.disconnect();
      } catch (e) {
        LogUtil().logW(tag: _tag, msg: 'bluetooth off disconnect error: $e');
      }
      // 原生 disconnect 会 emit；再合成一次兜底，保证 UI/同步状态机一定刷新。
      await _dispatchEvent({
        'type': 'connectionState',
        'state': 'DISCONNECTED',
        'mac': '',
        'reason': 'bluetoothOff',
      });
    } finally {
      _suppressDisconnectRetry = false;
    }
  }

  /// 系统蓝牙重新打开：清理僵尸会话标记后按绑定信息重连。
  Future<void> _handleBluetoothAdapterOn() async {
    _adapterOff = false;
    if (!_autoReconnectEnabled || _pairingBlocked) {
      LogUtil().logI(
        tag: _tag,
        msg: 'bluetooth on skip reconnect auto=$_autoReconnectEnabled '
            'pairingBlocked=$_pairingBlocked',
      );
      return;
    }
    LogUtil().logI(tag: _tag, msg: 'bluetooth on -> ensureConnected in 3s');
    // 与 CGM/生化 DataLogic 开蓝牙后 delay 3s 再连保持一致。
    await Future<void>.delayed(const Duration(seconds: 3));
    if (_adapterOff) {
      return;
    }
    try {
      if (await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
        return;
      }
    } catch (_) {
      return;
    }
    // 关蓝牙后 isSessionReady 可能短暂仍为 true；先 disconnect 再连。
    if (await UtouchPumpChannel.instance.isSessionReady()) {
      LogUtil().logW(
        tag: _tag,
        msg: 'bluetooth on: clearing zombie session before reconnect',
      );
      _suppressDisconnectRetry = true;
      try {
        await UtouchPumpChannel.instance.disconnect();
        await _dispatchEvent({
          'type': 'connectionState',
          'state': 'DISCONNECTED',
          'mac': '',
          'reason': 'bluetoothOnClearZombie',
        });
      } finally {
        _suppressDisconnectRetry = false;
      }
    }
    await ensureConnectedIfBound(reason: 'bluetoothOn', bypassThrottle: true);
  }

  /// 若已绑定联影泵且 status=1，则尝试 BLE 重连（幂等）。
  Future<void> ensureConnectedIfBound({
    String reason = 'ensure',
    bool bypassThrottle = false,
  }) async {
    if (!UtouchPumpChannel.instance.isNativeSupported ||
        _connecting ||
        !_autoReconnectEnabled ||
        _pairingBlocked) {
      return;
    }
    _ensureBluetoothAdapterMonitor();
    if (_adapterOff) {
      LogUtil().logI(tag: _tag, msg: 'ensureConnected skip: bluetooth off');
      return;
    }

    if (!bypassThrottle && _isEnsureThrottled()) {
      return;
    }

    if (await UtouchPumpChannel.instance.isSessionReady()) {
      _resetBleConnectRetry();
      await UtouchPumpService.instance.ensureDataSyncPipeline(reason);
      return;
    }

    final all = await DBUtil()
        .getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_PUMP);
    final bound = all.where(UtouchPumpHelper.isUtouchPump).toList();
    if (bound.isEmpty || bound.first.status != '1') return;

    final device = bound.first;
    final mac = device.deviceMac ?? '';
    final sn = UtouchPumpHelper.normalizedHardwarePumpSn(device.deviceSN);
    if (mac.isEmpty) {
      LogUtil().logE(tag: _tag, msg: 'bound pump missing mac');
      return;
    }
    if (sn.isEmpty && !Platform.isIOS) {
      LogUtil().logE(tag: _tag, msg: 'bound pump missing hardware sn');
      return;
    }

    final pairingPatientId = device.patientId;
    if (await UtouchPumpHelper.isPairingBlocked(pairingPatientId)) {
      _pairingBlocked = true;
      return;
    }
    final pairingCode = await UtouchPumpHelper.readPairingCode(pairingPatientId);
    if (pairingCode <= 0) {
      LogUtil().logW(
        tag: _tag,
        msg: 'ensureConnected skipped: no pairing code patientId=$pairingPatientId',
      );
      return;
    }

    _ensureHandlerInstalled();

    if (!await _ensureBlePermissions()) {
      LogUtil().logW(
        tag: _tag,
        msg: 'ensureConnected skipped: bluetooth permission denied',
      );
      return;
    }

    _autoReconnectEnabled = true;
    _lastEnsureConnectedAt = DateTime.now();
    _connecting = true;
    try {
      LogUtil().logI(
        tag: _tag,
        msg: 'ensureConnected reason=$reason mac=$mac sn=$sn code=$pairingCode',
      );
      final ok = await UtouchPumpChannel.instance.ensureConnected(
        mac: mac,
        sn: sn,
        pairingCode: pairingCode,
      );
      if (await UtouchPumpChannel.instance.isSessionReady()) {
        _pairingBlocked = false;
        _resetBleConnectRetry();
        await UtouchPumpService.instance.bootstrapSessionIfReady(
          pumpSn: sn,
          pumpMac: mac,
          pairingCode: pairingCode,
        );
        return;
      }
      if (!ok) {
        LogUtil().logW(tag: _tag, msg: 'ensureConnected native returned false');
        _scheduleBleConnectRetry('ensureFailed:$reason');
      }
    } on PlatformException catch (e) {
      LogUtil().logE(
        tag: _tag,
        msg: 'ensureConnected failed: ${e.message ?? e.code}',
      );
      _scheduleBleConnectRetry('error:${e.code}');
    } finally {
      _connecting = false;
    }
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

  /// 解绑/撤泵：断开 BLE、停止扫描、清除原生配对缓存，并禁止自动重连。
  Future<void> releaseAfterUnbind() async {
    final all = await DBUtil()
        .getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_PUMP);
    final bound = all.where(UtouchPumpHelper.isUtouchPump).toList();
    if (bound.isNotEmpty && bound.first.patientId > 0) {
      await UtouchPumpHelper.clearPairingBlocked(bound.first.patientId);
    }
    _autoReconnectEnabled = false;
    _pairingBlocked = false;
    _connecting = false;
    _resetBleConnectRetry();
    _lastEnsureConnectedAt = null;
    _lastAppResumeReconnectAt = null;
    await UtouchPumpService.instance.resetAfterUnbind();
    await BleScanCoordinator.instance.endPumpBindScan();
    await UtouchPumpChannel.instance.resetAfterUnbind();
    UtouchPumpChannel.instance.setEventHandler(null);
    _handlerInstalled = false;
    LogUtil().logI(tag: _tag, msg: 'released after unbind');
  }

  void _ensureHandlerInstalled() {
    if (_handlerInstalled) return;
    installEventHandler();
  }

  bool _isEnsureThrottled() {
    final last = _lastEnsureConnectedAt;
    if (last == null) {
      return false;
    }
    return DateTime.now().difference(last) < _ensureConnectedThrottle;
  }

  void _resetBleConnectRetry() {
    _retryCount = 0;
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  void _scheduleBleConnectRetry(String reason) {
    if (!_autoReconnectEnabled || _pairingBlocked) {
      return;
    }
    if (_retryTimer != null) {
      return;
    }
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
      if (!_autoReconnectEnabled) {
        return;
      }
      if (await UtouchPumpChannel.instance.isSessionReady()) {
        _resetBleConnectRetry();
        return;
      }
      await ensureConnectedIfBound(
        reason: 'retry:$reason',
        bypassThrottle: true,
      );
    });
  }

  Future<void> _dispatchEvent(Map<String, dynamic> event) async {
    final type = '${event['type'] ?? ''}';
    if (type != 'plainFrame' && type != 'hostCommandFinished') {
      LogUtil().logI(tag: _tag, msg: 'event $type');
    }

    await UtouchPumpService.instance.handleEvent(event);

    switch (type) {
      case 'sessionReady':
        _pairingBlocked = false;
        _resetBleConnectRetry();
        BleScanCoordinator.instance.onPumpSessionReady(
          mac: '${event['mac'] ?? ''}',
        );
        final code = event['pairingCode'];
        if (code is int && code > 0) {
          final all = await DBUtil()
              .getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_PUMP);
          final bound = all.where(UtouchPumpHelper.isUtouchPump).toList();
          if (bound.isNotEmpty) {
            final patientId = bound.first.patientId;
            await UtouchPumpHelper.clearPairingBlocked(patientId);
            await UtouchPumpHelper.persistPairingCode(patientId, code);
          }
        }
        EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
        break;
      case 'connectionState':
        final state = '${event['state'] ?? ''}';
        if (state == 'DISCONNECTED') {
          UtouchPumpSlotCoordinator.instance.onDisconnected();
        }
        if (_autoReconnectEnabled &&
            !_pairingBlocked &&
            !_adapterOff &&
            !_suppressDisconnectRetry &&
            state == 'DISCONNECTED') {
          final reason = '${event['reason'] ?? ''}';
          // 关蓝牙主动断开：等 adapter on 再连，不走断线退避重试。
          if (reason == 'bluetoothOff' || reason == 'bluetoothOnClearZombie') {
            break;
          }
          _scheduleBleConnectRetry('disconnected');
        }
        break;
      case 'error':
        if (_autoReconnectEnabled && !_pairingBlocked) {
          _scheduleBleConnectRetry('nativeError');
        }
        break;
      case 'pairingCodeResult':
        final result = event['result'];
        if (result is int && UtouchPumpHelper.isPairingCodeRejected(result)) {
          await _handlePairingCodeRejected(
            'pairingCodeResult',
            resultCode: result,
          );
        }
        break;
      case 'pairingCodeRequired':
        EventBus().emit(EventBusName.UTOUCH_PUMP_PAIRING_REQUIRED, {
          'reason': 'pairingCodeRequired',
        });
        break;
      default:
        break;
    }

    for (final listener in List<UtouchPumpEventListener>.from(_listeners)) {
      listener(event);
    }
  }

  /// 配对码错 2 次（result=3）：隐藏「我的设备」、停止重连；保留数据页泵 Tab，不删 SQLite 泵历史。
  Future<void> _handlePairingCodeRejected(
    String reason, {
    int? resultCode,
  }) async {
    LogUtil().logW(
      tag: _tag,
      msg: 'pairing code rejected reason=$reason result=$resultCode',
    );
    _pairingBlocked = true;
    _resetBleConnectRetry();
    _connecting = false;

    final all = await DBUtil()
        .getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_PUMP);
    final bound = all.where(UtouchPumpHelper.isUtouchPump).toList();
    if (bound.isNotEmpty && bound.first.patientId > 0) {
      final patientId = bound.first.patientId;
      await UtouchPumpHelper.markPairingBlocked(patientId);
      await UtouchPumpHelper.clearPairingCode(patientId);
    }

    try {
      await UtouchPumpChannel.instance.disconnect();
    } catch (_) {}

    EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
    EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
    EventBus().emit(EventBusName.UTOUCH_PUMP_PAIRING_REQUIRED, {
      'reason': reason,
      if (resultCode != null) 'result': resultCode,
    });
  }
}
