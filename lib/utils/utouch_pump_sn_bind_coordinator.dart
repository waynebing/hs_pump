import 'dart:async';

import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_widget/utouch_pump_pairing_code_dialog.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/ble_permission_manager.dart';
import 'package:ecare_health_flutter/utils/ble_scan_coordinator.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_connection_coordinator.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_remote_bind.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_sn_local_bind.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

/// 泵页：按本地占位 SN 扫描 → 连接 → 配对码 → HTTP 正式绑定。
///
/// 独立于 [UtouchPumpConnectionCoordinator] / [BindUtouchPumpDialog]，
/// 仅在 `status=3` 占位绑定时介入。
///
/// 扫描策略：
/// - 进入泵页开始搜连，离开泵页停止；再进入可重扫；
/// - 单次最长 5 分钟，超时停止（占位保留）；
/// - 使用非独占扫描，不阻止 CGM/生化 [BleChannel] 扫描。
///
/// 配对码错误 / 鉴权超时处理对齐 [BindUtouchPumpDialog]。
class UtouchPumpSnBindCoordinator {
  UtouchPumpSnBindCoordinator._();

  static final UtouchPumpSnBindCoordinator instance =
      UtouchPumpSnBindCoordinator._();

  static const String _tag = 'UtouchPumpSnBind';

  /// 协议 §3：读密钥至发送配对码须在 30 秒内完成（以泵侧断开为准）。
  static const Duration _pairingAuthTimeout = Duration(seconds: 30);

  /// 泵/App 计时有偏差：鉴权已进行超过该时长且收到断开，判定为配对超时。
  static const Duration _pairingAuthTimeoutDetectMin = Duration(seconds: 26);

  /// App 兜底略晚于泵 30s，优先处理 native 断开事件，避免重复提示。
  static const Duration _pairingAuthFallbackTimeout = Duration(seconds: 33);

  /// 单次进入泵页后的最长扫描时长；超时停止，占位保留，再次进入可重扫。
  static const Duration _snScanMaxDuration = Duration(minutes: 5);

  bool _running = false;
  String _targetSn = '';
  String? _connectingMac;
  bool _awaitingPairing = false;
  bool _pairingDialogShowing = false;
  Completer<int?>? _pairingCompleter;
  int _lastSubmittedPairingCode = 0;

  /// 超时/失败强制关弹窗时置位，避免把「强制关闭」当成用户取消而 [stop]。
  bool _pairingPromptAborted = false;

  Timer? _pairingAuthTimer;
  Timer? _snScanDeadlineTimer;
  DateTime? _pairingAuthStartedAt;
  bool _pairingAuthResetInProgress = false;

  bool get isRunning => _running;

  bool get _isPairingAuthInProgress =>
      _pairingAuthStartedAt != null &&
      (_connectingMac != null || _awaitingPairing);

  Duration? get _pairingAuthElapsed {
    final DateTime? started = _pairingAuthStartedAt;
    if (started == null) return null;
    return DateTime.now().difference(started);
  }

  /// 若存在 SN 占位绑定则启动搜连；否则 no-op。
  Future<void> startIfPendingNeeded() async {
    if (_running || !UtouchPumpChannel.instance.isNativeSupported) {
      return;
    }
    final pending = await UtouchPumpSnLocalBind.findPending();
    if (pending == null) {
      return;
    }
    final sn = (pending.deviceSN).trim();
    if (sn.isEmpty) {
      LogUtil().logW(tag: _tag, msg: 'pending row missing sn');
      return;
    }
    await _start(sn);
  }

  Future<void> stop({bool restoreHandler = true}) async {
    _pairingPromptAborted = true;
    _endPairingAuthWindow();
    _cancelSnScanDeadline();
    _awaitingPairing = false;
    _connectingMac = null;
    _dismissPairingDialog();
    if (_running) {
      await BleScanCoordinator.instance.endPumpSnPendingScan();
      try {
        await UtouchPumpChannel.instance.disconnect();
      } catch (_) {}
    }
    _running = false;
    _targetSn = '';
    if (restoreHandler) {
      UtouchPumpConnectionCoordinator.instance.installEventHandler();
      UtouchPumpConnectionCoordinator.instance.resumeAutoReconnect();
    }
  }

  /// 离开泵页：停扫并结束本次搜连会话（保留 status=3 占位，再进入可重扫）。
  Future<void> pauseOnPageHidden() async {
    if (!_running) return;
    LogUtil().logI(tag: _tag, msg: 'pauseOnPageHidden sn=$_targetSn');
    await stop(restoreHandler: true);
  }

  Future<void> _start(String sn) async {
    _running = true;
    _targetSn = sn.toUpperCase();
    _connectingMac = null;
    _awaitingPairing = false;
    _lastSubmittedPairingCode = 0;
    _endPairingAuthWindow();
    LogUtil().logI(tag: _tag, msg: 'start scan for sn=$_targetSn');

    if (await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
      ToastUtil.showToast('请打开蓝牙');
      await stop();
      return;
    }
    final bleReady = await BluetoothPermissionManager()
        .ensureAndroidBleReady(locationServiceContext: null);
    if (!bleReady ||
        !await BluetoothPermissionManager().areAllPermissionsGranted()) {
      ToastUtil.showToast('请开启蓝牙权限');
      await stop();
      return;
    }

    UtouchPumpChannel.instance.setSerializedAsyncEventHandler(_onEvent);
    // 非独占扫描：不强制停 CGM/生化；最长 [_snScanMaxDuration]。
    _scheduleSnScanDeadline();
    await BleScanCoordinator.instance.beginPumpSnPendingScan();
  }

  void _cancelSnScanDeadline() {
    _snScanDeadlineTimer?.cancel();
    _snScanDeadlineTimer = null;
  }

  void _scheduleSnScanDeadline() {
    _cancelSnScanDeadline();
    _snScanDeadlineTimer = Timer(_snScanMaxDuration, () {
      if (!_running) return;
      // 已进入连接/配对则不再因「扫描超时」打断。
      if (_connectingMac != null || _awaitingPairing) return;
      LogUtil().logI(tag: _tag, msg: 'sn scan deadline reached (5min)');
      unawaited(_onSnScanDeadlineReached());
    });
  }

  Future<void> _onSnScanDeadlineReached() async {
    if (!_running) return;
    if (_connectingMac != null || _awaitingPairing) return;
    LogUtil().logI(tag: _tag, msg: 'sn scan deadline reached (5min), stop silently');
    await stop(restoreHandler: true);
  }

  Future<void> _resumeSnPendingScan() async {
    if (!_running || _pairingAuthResetInProgress) return;
    _scheduleSnScanDeadline();
    await BleScanCoordinator.instance.beginPumpSnPendingScan();
  }

  Future<void> _onEvent(Map<String, dynamic> event) async {
    if (!_running) return;
    final type = '${event['type'] ?? ''}';
    switch (type) {
      case 'scanResult':
        await _onScanResult(event);
        break;
      case 'pairingCodeRequired':
        await _onPairingCodeRequired();
        break;
      case 'pairingCodeResult':
        await _onPairingCodeResult(event);
        break;
      case 'sessionReady':
        await _onSessionReady(event);
        break;
      case 'connectionState':
        final state = '${event['state'] ?? ''}';
        if (state != 'DISCONNECTED') break;
        if (_isPairingAuthInProgress) {
          await _handlePairingDisconnectOrError();
        } else if (_connectingMac != null && !_awaitingPairing) {
          LogUtil().logW(tag: _tag, msg: 'disconnected while connecting');
          _connectingMac = null;
          await _resumeSnPendingScan();
        }
        break;
      case 'error':
        if (_isPairingAuthInProgress) {
          await _handlePairingDisconnectOrError(
            nativeMessage: '${event['message'] ?? ''}',
          );
        } else {
          ToastUtil.showToast('${event['message'] ?? '连接失败'}');
        }
        break;
      default:
        break;
    }
  }

  Future<void> _onScanResult(Map<String, dynamic> event) async {
    if (_connectingMac != null || _pairingAuthResetInProgress) return;
    final sn = '${event['sn'] ?? ''}'.trim();
    if (sn.isEmpty || sn.toUpperCase() != _targetSn) {
      return;
    }
    final mac = '${event['mac'] ?? ''}'.trim();
    if (mac.isEmpty) return;

    _connectingMac = mac;
    LogUtil().logI(tag: _tag, msg: 'matched sn=$sn mac=$mac -> connect');
    ToastUtil.showToast('已找到设备，正在连接');
    _cancelSnScanDeadline();
    await BleScanCoordinator.instance.endPumpSnPendingScan();
    _beginPairingAuthWindow(restartDeadline: true);
    final ok = await UtouchPumpChannel.instance.connect(
      mac: mac,
      sn: sn,
      pairingCode: null,
    );
    if (!ok) {
      _endPairingAuthWindow();
      ToastUtil.showToast('连接失败，将继续搜索');
      _connectingMac = null;
      await _resumeSnPendingScan();
    }
  }

  Future<void> _onPairingCodeRequired() async {
    if (_pairingDialogShowing) return;
    _awaitingPairing = true;
    // 鉴权窗口从点击连接开始；此处仅刷新兜底计时，不重置泵侧 30s 起点。
    _beginPairingAuthWindow(restartDeadline: false);
    final code = await _promptPairingCode();
    if (!_running || _pairingPromptAborted) return;
    if (code == null || code <= 0) {
      // 用户取消：对齐原弹窗关闭绑定，结束本次 SN 搜连。
      ToastUtil.showToast('已取消配对');
      await stop();
      return;
    }
    _cancelPairingAuthTimer();
    await UtouchPumpChannel.instance.submitPairingCode(code);
  }

  Future<void> _onPairingCodeResult(Map<String, dynamic> event) async {
    final result = event['result'];
    final int? code = result is int ? result : int.tryParse('$result');
    if (UtouchPumpHelper.isPairingSuccess(code)) {
      _endPairingAuthWindow();
      return;
    }
    await _handlePairingCodeFailure(canRetry: code == UtouchPumpHelper.pairingWrongOnce);
  }

  Future<void> _handlePairingCodeFailure({required bool canRetry}) async {
    if (canRetry) {
      ToastUtil.showToast('配对码错误，请重试');
    } else {
      // 提前结束鉴权窗口，避免紧随其后的 DISCONNECTED 再次弹 Toast。
      _endPairingAuthWindow();
    }
    await _clearPairingCodeIfNotBound();
    if (!_running) return;
    if (canRetry) {
      _awaitingPairing = true;
      _schedulePairingAuthFallbackTimer();
      final retry = await _promptPairingCode();
      if (!_running || _pairingPromptAborted) return;
      if (retry == null || retry <= 0) {
        ToastUtil.showToast('已取消配对');
        await stop();
        return;
      }
      _lastSubmittedPairingCode = retry;
      _cancelPairingAuthTimer();
      await UtouchPumpChannel.instance.submitPairingCode(retry);
      return;
    }
    await _resetToSnScan(toast: '配对失败，请重新绑定');
  }

  Future<void> _onSessionReady(Map<String, dynamic> event) async {
    _endPairingAuthWindow();
    _cancelSnScanDeadline();
    final mac = (_connectingMac ?? '${event['mac'] ?? ''}').trim();
    final eventSn = '${event['sn'] ?? ''}'.trim();
    final sn = eventSn.isNotEmpty ? eventSn : _targetSn;
    if (mac.isEmpty || sn.isEmpty) {
      LogUtil().logE(tag: _tag, msg: 'sessionReady missing sn/mac');
      await stop();
      return;
    }

    int pairingCode = _lastSubmittedPairingCode;
    if (pairingCode <= 0) {
      final patient = await DBUtil().getSinglePatient();
      pairingCode =
          await UtouchPumpHelper.readPairingCode(patient?.patientId ?? -1);
    }
    if (pairingCode <= 0) {
      ToastUtil.showToast('配对码错误，绑定失败');
      await stop();
      return;
    }

    LogUtil().logI(tag: _tag, msg: 'sessionReady -> HTTP bind sn=$sn mac=$mac');
    final ok = await UtouchPumpRemoteBind.bindAfterPairing(
      pumpSN: sn,
      pumpMac: mac,
      pairingCode: pairingCode,
    );
    _running = false;
    _connectingMac = null;
    _awaitingPairing = false;
    await BleScanCoordinator.instance.onPumpSessionReady(mac: mac);
    if (!ok) {
      // HTTP 失败：断开，保留 status=3 占位，恢复协调器。
      try {
        await UtouchPumpChannel.instance.disconnect();
      } catch (_) {}
      UtouchPumpConnectionCoordinator.instance.installEventHandler();
    }
    // 成功时 RemoteBind 已 installEventHandler + ensureConnected
  }

  // --- 鉴权窗口（对齐 BindUtouchPumpDialog）---

  void _cancelPairingAuthTimer() {
    _pairingAuthTimer?.cancel();
    _pairingAuthTimer = null;
  }

  void _endPairingAuthWindow() {
    _pairingAuthStartedAt = null;
    _cancelPairingAuthTimer();
  }

  void _beginPairingAuthWindow({bool restartDeadline = true}) {
    if (restartDeadline || _pairingAuthStartedAt == null) {
      _pairingAuthStartedAt = DateTime.now();
    }
    _schedulePairingAuthFallbackTimer();
  }

  void _schedulePairingAuthFallbackTimer() {
    _cancelPairingAuthTimer();
    final DateTime? started = _pairingAuthStartedAt;
    if (started == null) return;
    final Duration elapsed = DateTime.now().difference(started);
    var delay = _pairingAuthFallbackTimeout - elapsed;
    if (delay.isNegative) {
      delay = Duration.zero;
    }
    _pairingAuthTimer = Timer(delay, () {
      if (!_running || !_isPairingAuthInProgress) return;
      unawaited(_handlePairingAuthTimeoutFallback());
    });
  }

  bool _isLikelyPumpAuthTimeoutDisconnect() {
    final Duration? elapsed = _pairingAuthElapsed;
    if (elapsed == null || !_isPairingAuthInProgress) {
      return false;
    }
    if (elapsed >= _pairingAuthTimeout) {
      return true;
    }
    return _awaitingPairing && elapsed >= _pairingAuthTimeoutDetectMin;
  }

  Future<void> _handlePairingAuthTimeoutFallback() async {
    if (_pairingAuthResetInProgress) return;
    await _resetToSnScan(toast: '绑定失败，请重新连接');
  }

  Future<void> _handlePairingDisconnectOrError({String? nativeMessage}) async {
    if (_pairingAuthResetInProgress || !_isPairingAuthInProgress) {
      return;
    }
    final String toast = _isLikelyPumpAuthTimeoutDisconnect()
        ? '绑定失败，请重新连接'
        : _pairingConnectFailureToast(nativeMessage);
    await _resetToSnScan(toast: toast);
  }

  String _pairingConnectFailureToast(String? nativeMessage) {
    final String msg = (nativeMessage ?? '').trim();
    if (msg.isEmpty) return '连接失败';
    return msg;
  }

  /// 对齐原弹窗「回到设备选择」：断开、清配对码、关弹窗、保留占位并继续按 SN 扫描。
  Future<void> _resetToSnScan({required String toast}) async {
    if (_pairingAuthResetInProgress) return;
    _pairingAuthResetInProgress = true;
    _pairingPromptAborted = true;
    _endPairingAuthWindow();
    _dismissPairingDialog();
    try {
      await UtouchPumpChannel.instance.disconnect();
    } catch (_) {}
    await _clearPairingCodeIfNotBound();
    if (!_running) {
      _pairingAuthResetInProgress = false;
      return;
    }
    _connectingMac = null;
    _awaitingPairing = false;
    _lastSubmittedPairingCode = 0;
    ToastUtil.showToast(toast);
    await _resumeSnPendingScan();
    _pairingAuthResetInProgress = false;
  }

  Future<void> _clearPairingCodeIfNotBound() async {
    final patient = await DBUtil().getSinglePatient();
    final int patientId = patient?.patientId ?? -1;
    if (patientId <= 0) return;
    final bound = await DBUtil().getBindDeviceList(
      categoryType: DeviceCategoryType.DEVICE_PUMP,
      status: '1',
    );
    final bool hasUtouch = bound.any(UtouchPumpHelper.isUtouchPump);
    if (!hasUtouch) {
      await UtouchPumpHelper.clearPairingCode(patientId);
    }
  }

  void _dismissPairingDialog() {
    if (_pairingCompleter != null && !_pairingCompleter!.isCompleted) {
      _pairingCompleter!.complete(null);
    }
    UtouchPumpPairingCodeDialog.dismissIfShowing();
  }

  Future<int?> _promptPairingCode() async {
    if (_pairingDialogShowing) {
      return _pairingCompleter?.future;
    }
    _pairingDialogShowing = true;
    _pairingPromptAborted = false;
    _pairingCompleter = Completer<int?>();

    try {
      final int? result = await UtouchPumpPairingCodeDialog.show();
      if (result != null && result > 0) {
        _lastSubmittedPairingCode = result;
      }
      if (!(_pairingCompleter?.isCompleted ?? true)) {
        _pairingCompleter!.complete(result);
      }
      return result;
    } finally {
      _pairingDialogShowing = false;
      _pairingCompleter = null;
    }
  }
}
