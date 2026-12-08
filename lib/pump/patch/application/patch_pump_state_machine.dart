import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';

class PatchPumpStateMachine {
  PatchPumpLifecycleStage _stage = PatchPumpLifecycleStage.disconnected;

  PatchPumpLifecycleStage get stage => _stage;

  void restore(PatchPumpLifecycleStage stage) {
    _stage = stage;
  }

  PatchPumpLifecycleStage onConnecting() =>
      _stage = PatchPumpLifecycleStage.initializing;

  /// 解绑或从未成功绑定时清空。蓝牙断连不要调用，泵运行状态与连接状态独立。
  PatchPumpLifecycleStage resetToIdle() =>
      _stage = PatchPumpLifecycleStage.disconnected;

  PatchPumpLifecycleStage reconcile({
    required bool? filled,
    required bool? infusionRunning,
    PatchPumpLifecycleStage? persistedStage,
    int? deviceStatusCode,
  }) {
    if (deviceStatusCode != null) {
      return reconcileFromDeviceStatus(
        deviceStatusCode,
        persistedStage: persistedStage,
      );
    }
    if (infusionRunning == true) {
      return _stage = PatchPumpLifecycleStage.infusing;
    }
    if (filled == false) {
      return _stage = PatchPumpLifecycleStage.awaitingFill;
    }
    if (filled == true &&
        persistedStage == PatchPumpLifecycleStage.awaitingFill) {
      return _stage = PatchPumpLifecycleStage.filled;
    }
    if (filled == true &&
        persistedStage != null &&
        _canRestore(persistedStage)) {
      if (persistedStage == PatchPumpLifecycleStage.infusing) {
        return _stage = PatchPumpLifecycleStage.paused;
      }
      return _stage = persistedStage;
    }
    return _stage = PatchPumpLifecycleStage.reconciliationRequired;
  }

  PatchPumpLifecycleStage onFillCompleted() =>
      _stage = PatchPumpLifecycleStage.filled;

  PatchPumpLifecycleStage onPrimeStarted() {
    if (_stage == PatchPumpLifecycleStage.priming ||
        _stage == PatchPumpLifecycleStage.primed) {
      return _stage;
    }
    if (_stage != PatchPumpLifecycleStage.filled) {
      throw StateError('prime requires filled stage');
    }
    return _stage = PatchPumpLifecycleStage.priming;
  }

  PatchPumpLifecycleStage onPrimeFinished() {
    if (_stage == PatchPumpLifecycleStage.primed ||
        _stage == PatchPumpLifecycleStage.inserting ||
        _stage == PatchPumpLifecycleStage.inserted ||
        _stage == PatchPumpLifecycleStage.infusing ||
        _stage == PatchPumpLifecycleStage.paused) {
      return _stage;
    }
    if (_stage != PatchPumpLifecycleStage.priming &&
        _stage != PatchPumpLifecycleStage.filled) {
      throw StateError('prime completion is invalid in $_stage');
    }
    return _stage = PatchPumpLifecycleStage.primed;
  }

  PatchPumpLifecycleStage onInsertStarted() {
    if (_stage != PatchPumpLifecycleStage.primed) {
      throw StateError('insert requires primed stage');
    }
    return _stage = PatchPumpLifecycleStage.inserting;
  }

  PatchPumpLifecycleStage onInsertFinished() {
    if (_stage != PatchPumpLifecycleStage.inserting &&
        _stage != PatchPumpLifecycleStage.primed) {
      throw StateError('insert completion is invalid in $_stage');
    }
    return _stage = PatchPumpLifecycleStage.inserted;
  }

  PatchPumpLifecycleStage onInfusionStarted() {
    if (_stage != PatchPumpLifecycleStage.inserted &&
        _stage != PatchPumpLifecycleStage.paused) {
      throw StateError('infusion start is invalid in $_stage');
    }
    return _stage = PatchPumpLifecycleStage.infusing;
  }

  PatchPumpLifecycleStage onInfusionPaused() {
    if (_stage != PatchPumpLifecycleStage.infusing) {
      throw StateError('infusion pause requires infusing stage');
    }
    return _stage = PatchPumpLifecycleStage.paused;
  }

  PatchPumpLifecycleStage onStopped() =>
      _stage = PatchPumpLifecycleStage.stopped;

  PatchPumpLifecycleStage reconcileFromDeviceStatus(
    int statusCode, {
    PatchPumpLifecycleStage? persistedStage,
  }) {
    final mapped = switch (statusCode) {
      PatchPumpProtocolConstants.deviceStatusSelfChecked =>
        PatchPumpLifecycleStage.awaitingFill,
      PatchPumpProtocolConstants.deviceStatusFilledNotPrimed =>
        PatchPumpLifecycleStage.filled,
      PatchPumpProtocolConstants.deviceStatusPrimedNotInserted =>
        PatchPumpLifecycleStage.primed,
      PatchPumpProtocolConstants.deviceStatusInserted =>
        PatchPumpLifecycleStage.inserted,
      PatchPumpProtocolConstants.deviceStatusInfusing =>
        PatchPumpLifecycleStage.infusing,
      PatchPumpProtocolConstants.deviceStatusInfusionPaused =>
        PatchPumpLifecycleStage.paused,
      PatchPumpProtocolConstants.deviceStatusStopped =>
        PatchPumpLifecycleStage.stopped,
      _ => PatchPumpLifecycleStage.reconciliationRequired,
    };
    if (persistedStage != null &&
        _canRestore(persistedStage) &&
        mapped == PatchPumpLifecycleStage.reconciliationRequired) {
      return _stage = persistedStage;
    }
    // 确认灌药后会先本地进入 primed 再等 0x15；期间 0x08 仍可能报 0x02，不能把植入门禁打回去。
    if (mapped == PatchPumpLifecycleStage.filled && _hasReachedPrime) {
      return _stage;
    }
    // 本地已植入后设备仍可能报 0x02/0x03（开发旁路或 0x16 未到），不能把 04 打回充盈前。
    if (_hasReachedInsert &&
        (mapped == PatchPumpLifecycleStage.awaitingFill ||
            mapped == PatchPumpLifecycleStage.filled ||
            mapped == PatchPumpLifecycleStage.primed)) {
      return _stage;
    }
    return _stage = mapped;
  }

  bool get _hasReachedPrime => switch (_stage) {
        PatchPumpLifecycleStage.priming ||
        PatchPumpLifecycleStage.primed ||
        PatchPumpLifecycleStage.inserting ||
        PatchPumpLifecycleStage.inserted ||
        PatchPumpLifecycleStage.infusing ||
        PatchPumpLifecycleStage.paused =>
          true,
        _ => false,
      };

  bool get _hasReachedInsert => switch (_stage) {
        PatchPumpLifecycleStage.inserting ||
        PatchPumpLifecycleStage.inserted ||
        PatchPumpLifecycleStage.infusing ||
        PatchPumpLifecycleStage.paused =>
          true,
        _ => false,
      };

  bool _canRestore(PatchPumpLifecycleStage stage) => switch (stage) {
        PatchPumpLifecycleStage.filled ||
        PatchPumpLifecycleStage.priming ||
        PatchPumpLifecycleStage.primed ||
        PatchPumpLifecycleStage.inserting ||
        PatchPumpLifecycleStage.inserted ||
        PatchPumpLifecycleStage.infusing ||
        PatchPumpLifecycleStage.paused =>
          true,
        _ => false,
      };
}
