import 'dart:async';

import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

import '../protocol/pump_constants.dart';
import '../protocol/pump_protocol_util.dart';
import '../storage/pump_history_index_store.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_byte_util.dart';
import 'pump_reconnect_sync_session.dart';

enum PumpSyncStep {
  pumpTimeRead,
  basicStatus,
  /// 保留 §0x0264 查询步骤，便于日后切回；当前不参与 UI 权威数据。
  currentBasalRate,
  deliveryStatus,
  basalProfile,
  presetBolus,
  historyIndex,
  bolusIndexed,
  basalSegmentIndexed,
  alarmStatus,
  basalSegmentStatus,
  finished,
}

/// 泵数据同步状态机（对齐 cgm_dev [PumpReconnectSyncRunner]）。
class PumpSyncRunner {
  PumpSyncRunner({
    required UtouchPumpChannel channel,
    PumpReconnectSyncSession? syncSession,
  })  : _channel = channel,
        _syncSession = syncSession ?? PumpReconnectSyncSession.instance;

  static const String _tag = 'PumpSyncRunner';
  static const int clockDriftThresholdMs = 60000;
  static const Duration periodicSyncInterval = Duration(minutes: 2);
  static const Duration syncWatchdogInterval = Duration(seconds: 90);

  final UtouchPumpChannel _channel;
  final PumpReconnectSyncSession _syncSession;

  PumpSyncStep _syncStep = PumpSyncStep.finished;
  bool _syncRunning = false;
  bool _syncLaunchInProgress = false;
  int _pumpClockEpochMs = -1;
  bool _waitingSetPumpTime = false;
  String _pumpSn = '';
  String _pumpMac = '';
  Timer? _periodicTimer;
  Timer? _syncWatchdogTimer;
  bool _queueResyncAfterCurrent = false;
  Future<void> Function()? onSyncFinished;

  bool get isRunning => _syncRunning;

  void bindPump(String pumpSn, String pumpMac) {
    _pumpSn = pumpSn;
    _pumpMac = pumpMac;
  }

  Future<void> tryStartDataSync(String reason) async {
    if (_syncRunning || _syncLaunchInProgress) {
      _queueResyncAfterCurrent = true;
      LogUtil().logI(
        tag: _tag,
        msg: '$reason: skip sync, already running (queued resync)',
      );
      return;
    }
    _syncLaunchInProgress = true;
    try {
      if (!await _channel.isSessionReady()) {
        LogUtil().logW(tag: _tag, msg: '$reason: skip sync, session not ready');
        return;
      }
      if (_syncRunning) {
        _queueResyncAfterCurrent = true;
        LogUtil().logI(
          tag: _tag,
          msg: '$reason: skip sync, already running after ready (queued resync)',
        );
        return;
      }
      LogUtil().logI(tag: _tag, msg: '$reason: start data sync');
      await startDataSync();
    } finally {
      _syncLaunchInProgress = false;
    }
  }

  Future<void> startDataSync() async {
    if (!await _channel.isSessionReady()) {
      return;
    }
    _syncRunning = true;
    _pumpClockEpochMs = -1;
    _waitingSetPumpTime = false;
    _syncStep = PumpSyncStep.pumpTimeRead;
    _syncSession.begin(_pumpSn, _pumpMac);
    _armSyncWatchdog();
    await _dispatchSyncStep();
  }

  void _armSyncWatchdog() {
    _syncWatchdogTimer?.cancel();
    _syncWatchdogTimer = Timer(syncWatchdogInterval, () {
      if (!_syncRunning) {
        return;
      }
      LogUtil().logW(
        tag: _tag,
        msg: 'sync watchdog timeout at step=$_syncStep, reset for retry',
      );
      cancel();
    });
  }

  void _disarmSyncWatchdog() {
    _syncWatchdogTimer?.cancel();
    _syncWatchdogTimer = null;
  }

  void startPeriodicSync() {
    stopPeriodicSync();
    _schedulePeriodicSync();
  }

  void stopPeriodicSync() {
    _periodicTimer?.cancel();
    _periodicTimer = null;
  }

  void cancel() {
    stopPeriodicSync();
    _disarmSyncWatchdog();
    _syncRunning = false;
    _syncStep = PumpSyncStep.finished;
    _waitingSetPumpTime = false;
    _pumpClockEpochMs = -1;
    _queueResyncAfterCurrent = false;
    _syncLaunchInProgress = false;
    _syncSession.cancel();
  }

  Future<void> startOrQueueForInfusionChange() async {
    if (!await _channel.isSessionReady()) {
      return;
    }
    if (_syncRunning && _syncStep != PumpSyncStep.finished) {
      _queueResyncAfterCurrent = true;
      LogUtil().logI(
        tag: _tag,
        msg: 'infusion change queued (sync running at $_syncStep)',
      );
      return;
    }
    LogUtil().logI(tag: _tag, msg: 'infusion change -> start data sync');
    await tryStartDataSync('infusionChange');
  }

  void queueResyncAfterCurrent() {
    if (_syncRunning && _syncStep != PumpSyncStep.finished) {
      _queueResyncAfterCurrent = true;
      LogUtil().logI(tag: _tag, msg: 'resync queued during active sync');
    }
  }

  void onPumpClock(int epochMs) {
    if (epochMs > 0) {
      _pumpClockEpochMs = epochMs;
    }
  }

  Future<void> onHostCommandFinished(int completedCmd16) async {
    if (!_syncRunning) {
      return;
    }
    _armSyncWatchdog();
    if (_syncStep == PumpSyncStep.pumpTimeRead) {
      if (!await _handlePumpTimeCommandFinished(completedCmd16)) {
        return;
      }
    } else if (_isIndexedHistoryStep(_syncStep)) {
      if (completedCmd16 != PumpConstants.cmdQueryHistoryFromIndex) {
        return;
      }
    } else if (!_matchesSyncStep(completedCmd16)) {
      return;
    }

    _advanceSyncStep();
    if (_syncRunning && _syncStep != PumpSyncStep.finished) {
      await _dispatchSyncStep();
    } else {
      _syncRunning = false;
      _disarmSyncWatchdog();
      final queued = _queueResyncAfterCurrent;
      _queueResyncAfterCurrent = false;
      if (onSyncFinished != null) {
        await onSyncFinished!();
      }
      if (queued && await _channel.isSessionReady()) {
        LogUtil().logI(tag: _tag, msg: 'run queued resync after infusion change');
        await tryStartDataSync('queuedResync');
      }
    }
  }

  Future<void> _dispatchSyncStep() async {
    switch (_syncStep) {
      case PumpSyncStep.pumpTimeRead:
        LogUtil().logI(tag: _tag, msg: 'sync -> getPumpTime');
        await _sendCommand(PumpConstants.cmdGetPumpTime, null);
        break;
      case PumpSyncStep.basicStatus:
        LogUtil().logI(tag: _tag, msg: 'sync -> queryBasicStatus (0x0A02)');
        await _sendCommand(PumpConstants.cmdQueryBasicStatus, null);
        break;
      case PumpSyncStep.currentBasalRate:
        LogUtil().logI(
          tag: _tag,
          msg: 'sync -> queryLiveStatus (0x0264, 备用)',
        );
        await _sendCommand(PumpConstants.cmdQueryCurrentBasalRate, null);
        break;
      case PumpSyncStep.deliveryStatus:
        await _sendCommand(PumpConstants.cmdQueryDeliveryStatus, null);
        break;
      case PumpSyncStep.basalProfile:
        await _sendCommand(PumpConstants.cmdQueryBasalProfile, null);
        break;
      case PumpSyncStep.presetBolus:
        LogUtil().logI(tag: _tag, msg: 'sync -> getPresetBolus (0x0263)');
        await _sendCommand(PumpConstants.cmdGetPresetBolus, null);
        break;
      case PumpSyncStep.historyIndex:
        LogUtil().logI(tag: _tag, msg: 'sync -> queryHistoryIndex (0x0283)');
        await _sendCommand(PumpConstants.cmdQueryHistoryIndex, null);
        break;
      case PumpSyncStep.bolusIndexed:
        await _sendIndexedHistory(
          PumpProtocolUtil.indexTypeBolus,
          useQueryStart: false,
        );
        break;
      case PumpSyncStep.basalSegmentIndexed:
        await _sendIndexedHistory(
          PumpProtocolUtil.indexTypeBasalSegment,
          useQueryStart: true,
        );
        break;
      case PumpSyncStep.alarmStatus:
        LogUtil().logI(tag: _tag, msg: 'sync -> queryAlarmStatus (0x0206)');
        await _sendCommand(PumpConstants.cmdQueryAlarmStatus, null);
        break;
      case PumpSyncStep.basalSegmentStatus:
        LogUtil().logI(tag: _tag, msg: 'sync -> queryBasalSegmentStatus (0x02b3)');
        await _sendCommand(PumpConstants.cmdQueryBasalSegmentStatus, null);
        break;
      case PumpSyncStep.finished:
        _syncRunning = false;
        break;
    }
  }

  Future<void> _sendIndexedHistory(
    int historyType, {
    required bool useQueryStart,
  }) async {
    if (_pumpSn.isEmpty) {
      return;
    }
    final start = useQueryStart
        ? await PumpHistoryIndexStore.getQueryStartIndex(_pumpSn, historyType)
        : await PumpHistoryIndexStore.getNextStartIndex(_pumpSn, historyType);
    final localLast = await PumpHistoryIndexStore.resolveLastSavedIndex(
      _pumpSn,
      historyType,
    );
    final payload = PumpProtocolUtil.buildHistoryFromIndex(historyType, start);
    LogUtil().logI(
      tag: _tag,
      msg: 'sync -> indexed history type=$historyType from=$start '
          '(localLast=$localLast queryStart=$useQueryStart)',
    );
    await _sendCommand(
      PumpConstants.cmdQueryHistoryFromIndex,
      payload,
    );
  }

  Future<bool> _handlePumpTimeCommandFinished(int completedCmd16) async {
    if (_waitingSetPumpTime) {
      if (completedCmd16 != PumpConstants.cmdSetPumpTime) {
        return false;
      }
      _waitingSetPumpTime = false;
      if (_pumpClockEpochMs <= 0) {
        _pumpClockEpochMs = DateTime.now().millisecondsSinceEpoch;
      }
      LogUtil().logI(tag: _tag, msg: 'pump time set completed');
      return true;
    }
    if (completedCmd16 != PumpConstants.cmdGetPumpTime) {
      return false;
    }
    final deviceNow = DateTime.now().millisecondsSinceEpoch;
    final driftMs = (deviceNow - _pumpClockEpochMs).abs();
    if (_pumpClockEpochMs <= 0 || driftMs > clockDriftThresholdMs) {
      LogUtil().logI(
        tag: _tag,
        msg: 'pump clock drift $driftMs ms (> $clockDriftThresholdMs), '
            'set pump time to host',
      );
      _waitingSetPumpTime = true;
      await _sendSetPumpTime(deviceNow);
      return false;
    }
    LogUtil().logI(tag: _tag, msg: 'pump clock in sync, drift=$driftMs ms');
    return true;
  }

  Future<void> _sendSetPumpTime(int epochMs) async {
    final payload = PumpProtocolUtil.buildWallClockPayload(epochMs);
    LogUtil().logI(tag: _tag, msg: 'sync -> setPumpTime epochMs=$epochMs');
    await _sendCommand(PumpConstants.cmdSetPumpTime, payload);
  }

  bool _matchesSyncStep(int cmd) {
    switch (_syncStep) {
      case PumpSyncStep.pumpTimeRead:
        return cmd == PumpConstants.cmdGetPumpTime ||
            cmd == PumpConstants.cmdSetPumpTime;
      case PumpSyncStep.basicStatus:
        return cmd == PumpConstants.cmdQueryBasicStatus;
      case PumpSyncStep.currentBasalRate:
        return cmd == PumpConstants.cmdQueryCurrentBasalRate;
      case PumpSyncStep.deliveryStatus:
        return cmd == PumpConstants.cmdQueryDeliveryStatus;
      case PumpSyncStep.historyIndex:
        return cmd == PumpConstants.cmdQueryHistoryIndex;
      case PumpSyncStep.basalProfile:
        return cmd == PumpConstants.cmdQueryBasalProfile;
      case PumpSyncStep.presetBolus:
        return cmd == PumpConstants.cmdGetPresetBolus;
      case PumpSyncStep.alarmStatus:
        return cmd == PumpConstants.cmdQueryAlarmStatus;
      case PumpSyncStep.basalSegmentStatus:
        return cmd == PumpConstants.cmdQueryBasalSegmentStatus;
      default:
        return false;
    }
  }

  bool _isIndexedHistoryStep(PumpSyncStep step) {
    return step == PumpSyncStep.bolusIndexed ||
        step == PumpSyncStep.basalSegmentIndexed;
  }

  void _advanceSyncStep() {
    switch (_syncStep) {
      case PumpSyncStep.pumpTimeRead:
        _syncStep = PumpSyncStep.basicStatus;
        break;
      case PumpSyncStep.basicStatus:
        _syncStep = PumpSyncStep.currentBasalRate;
        break;
      case PumpSyncStep.currentBasalRate:
        _syncStep = PumpSyncStep.deliveryStatus;
        break;
      case PumpSyncStep.deliveryStatus:
        _syncStep = PumpSyncStep.basalProfile;
        break;
      case PumpSyncStep.basalProfile:
        _syncStep = PumpSyncStep.presetBolus;
        break;
      case PumpSyncStep.presetBolus:
        _syncStep = PumpSyncStep.historyIndex;
        break;
      case PumpSyncStep.historyIndex:
        _syncStep = PumpSyncStep.bolusIndexed;
        break;
      case PumpSyncStep.bolusIndexed:
        _syncStep = PumpSyncStep.basalSegmentIndexed;
        break;
      case PumpSyncStep.basalSegmentIndexed:
        _syncStep = PumpSyncStep.alarmStatus;
        break;
      case PumpSyncStep.alarmStatus:
        _syncStep = PumpSyncStep.basalSegmentStatus;
        break;
      case PumpSyncStep.basalSegmentStatus:
        _syncStep = PumpSyncStep.finished;
        break;
      case PumpSyncStep.finished:
        break;
    }
  }

  void _schedulePeriodicSync() {
    _periodicTimer?.cancel();
    _periodicTimer = Timer(periodicSyncInterval, () async {
      await tryStartDataSync('periodic');
      _schedulePeriodicSync();
    });
  }

  Future<void> _sendCommand(int cmd16, List<int>? payload) async {
    await _channel.sendCommand(
      cmd: cmd16,
      payloadHex: payload == null || payload.isEmpty
          ? null
          : PumpByteUtil.bytesToHexString(payload),
    );
  }
}
