import 'dart:async';

import 'package:ecare_health_flutter/pump/patch/application/patch_pump_service.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_query_results.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_alarm_popup.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:flutter/foundation.dart';

class PatchPumpUiState {
  const PatchPumpUiState({
    required this.snapshot,
    this.busyAction,
    this.lastResult,
  });

  final PatchPumpSnapshot snapshot;
  final String? busyAction;
  final PatchPumpOperationResult<Object?>? lastResult;

  bool get isBusy => busyAction != null;

  PatchPumpUiState copyWith({
    PatchPumpSnapshot? snapshot,
    Object? busyAction = _unchanged,
    Object? lastResult = _unchanged,
  }) {
    return PatchPumpUiState(
      snapshot: snapshot ?? this.snapshot,
      busyAction: identical(busyAction, _unchanged)
          ? this.busyAction
          : busyAction as String?,
      lastResult: identical(lastResult, _unchanged)
          ? this.lastResult
          : lastResult as PatchPumpOperationResult<Object?>?,
    );
  }

  static const Object _unchanged = Object();
}

/// UI-facing state holder. Pages render [state] and call these methods; no BLE
/// command, lifecycle transition or dose validation belongs in a Widget.
class PatchPumpViewModel extends ChangeNotifier {
  PatchPumpViewModel({required PatchPumpService service}) : _service = service {
    _state = PatchPumpUiState(snapshot: service.snapshot);
    _snapshotSubscription = service.snapshots.listen((snapshot) {
      _state = _state.copyWith(snapshot: snapshot);
      notifyListeners();
    });
  }

  final PatchPumpService _service;
  late PatchPumpUiState _state;
  late final StreamSubscription<PatchPumpSnapshot> _snapshotSubscription;

  PatchPumpUiState get state => _state;
  Stream<PatchPumpAlarm> get alarms => _service.alarms;
  Stream<PatchPumpAlarmSignal> get alarmSignals => _service.alarmSignals;
  Stream<Map<String, dynamic>> get scanEvents => _service.scanEvents;
  Stream<Map<String, dynamic>> get scanResults => _service.scanResults;

  Future<bool> startScan() => _service.startScan();
  Future<bool> stopScan() => _service.stopScan();
  Future<bool> waitUntilSessionReady() => _service.waitUntilSessionReady();

  Future<PatchPumpOperationResult<void>> connect({
    required String mac,
    required String sn,
  }) =>
      _run('connect', () => _service.connect(mac: mac, sn: sn));

  Future<PatchPumpOperationResult<void>> scanAndConnect({
    required String sn,
    String? mac,
  }) =>
      _run(
        'connect',
        () => _service.scanAndConnect(sn: sn, mac: mac),
      );

  Future<PatchPumpOperationResult<PatchPumpSnapshot>> refresh() =>
      _run('refresh', _service.bootstrapAfterConnected);

  PatchPumpValidationResult validateBasal(PatchPumpBasalProfile profile) =>
      _service.validateBasal(profile);

  Future<PatchPumpOperationResult<void>> saveBasalPreset(
    PatchPumpBasalProfile profile, {
    Set<String> confirmedWarningCodes = const <String>{},
  }) =>
      _run(
        'saveBasalPreset',
        () => _service.saveBasalPreset(
          profile,
          confirmedWarningCodes: confirmedWarningCodes,
        ),
      );

  Future<PatchPumpOperationResult<void>> applyBasalProfile(
    PatchPumpBasalProfile profile, {
    Set<String> confirmedWarningCodes = const <String>{},
  }) =>
      _run(
        'applyBasalProfile',
        () => _service.applyBasalProfile(
          profile,
          confirmedWarningCodes: confirmedWarningCodes,
        ),
      );

  Future<PatchPumpOperationResult<void>> applySafetyLimits(
    PatchPumpSafetyPolicy policy,
  ) =>
      _run('applySafetyLimits', () => _service.applySafetyLimits(policy));

  Future<PatchPumpOperationResult<void>> startPrime() =>
      _run('startPrime', _service.startPrime);

  Future<PatchPumpOperationResult<void>> debugMarkFillCompleted() =>
      _run('debugMarkFill', _service.debugMarkFillCompleted);

  Future<PatchPumpOperationResult<void>> confirmFillCompleted() =>
      _run('confirmFill', _service.confirmFillCompleted);

  Future<PatchPumpOperationResult<PatchPumpReservoirReading>> queryReservoir() =>
      _run('queryReservoir', _service.queryReservoir);

  Future<PatchPumpOperationResult<void>> startInsert() =>
      _run('startInsert', _service.startInsert);

  Future<PatchPumpOperationResult<void>> startInfusion() =>
      _run('startInfusion', _service.startInfusion);

  PatchPumpValidationResult validateBolus(
    PatchPumpBolusRequest request, {
    bool checkRuntimeLimits = true,
  }) =>
      _service.validateBolus(
        request,
        checkRuntimeLimits: checkRuntimeLimits,
      );

  Future<PatchPumpOperationResult<void>> deliverBolus(
    PatchPumpBolusRequest request,
  ) =>
      _run('deliverBolus', () => _service.deliverBolus(request));

  Future<PatchPumpOperationResult<void>> cancelActiveBolus() =>
      _run('cancelBolus', _service.cancelActiveBolus);

  Future<PatchPumpOperationResult<void>> applyTempBasal({
    required PatchPumpTempBasalKind kind,
    required int percentDelta,
    required int rateX100,
    required int durationMinutes,
  }) =>
      _run(
        'applyTempBasal',
        () => _service.applyTempBasal(
          kind: kind,
          percentDelta: percentDelta,
          rateX100: rateX100,
          durationMinutes: durationMinutes,
        ),
      );

  Future<PatchPumpOperationResult<void>> cancelTempBasal() =>
      _run('cancelTempBasal', _service.cancelTempBasal);

  Future<PatchPumpOperationResult<void>> pauseInfusion({
    required int durationMinutes,
  }) =>
      _run(
        'pauseInfusion',
        () => _service.pauseInfusion(durationMinutes: durationMinutes),
      );

  Future<PatchPumpOperationResult<void>> resumeInfusion() =>
      _run('resumeInfusion', _service.resumeInfusion);

  Future<PatchPumpOperationResult<void>> endWear() =>
      _run('endWear', _service.endWear);

  Future<PatchPumpOperationResult<void>> unbind() =>
      _run('unbind', _service.unbind);

  Future<PatchPumpOperationResult<void>> stopBuzzer() =>
      _run('stopBuzzer', _service.stopBuzzer);

  Future<PatchPumpOperationResult<List<PumpAlertData>>> queryDeviceEventHistory({
    required DateTime start,
    required DateTime end,
  }) =>
      _service.queryDeviceEventHistory(start: start, end: end);

  Future<List<PumpAlertData>> loadLocalDeviceEventHistory({
    DateTime? start,
    DateTime? end,
    bool clipToVisibleWindow = true,
  }) =>
      _service.loadLocalDeviceEventHistory(
        start: start,
        end: end,
        clipToVisibleWindow: clipToVisibleWindow,
      );

  Future<PatchPumpOperationResult<PatchPumpLocalInfusionRecords>>
      queryInfusionHistory({
    required DateTime start,
    required DateTime end,
  }) =>
      _run(
        'queryInfusionHistory',
        () => _service.queryInfusionHistory(start: start, end: end),
      );

  Future<PatchPumpOperationResult<T>> _run<T>(
    String action,
    Future<PatchPumpOperationResult<T>> Function() operation,
  ) async {
    if (_state.isBusy) {
      return PatchPumpOperationResult<T>(
        code: PatchPumpOperationCode.invalidState,
        message: '已有设备操作正在执行',
      );
    }
    _state = _state.copyWith(busyAction: action, lastResult: null);
    notifyListeners();
    try {
      final result = await operation();
      _state = _state.copyWith(lastResult: result);
      return result;
    } finally {
      _state = _state.copyWith(busyAction: null);
      notifyListeners();
    }
  }

  @override
  void dispose() {
    unawaited(_snapshotSubscription.cancel());
    super.dispose();
  }
}
