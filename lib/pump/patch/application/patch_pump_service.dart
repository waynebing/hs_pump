import 'dart:async';
import 'dart:convert';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_ble_transport.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_payload_cipher.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_security_context.dart';
import 'package:ecare_health_flutter/pump/patch/application/patch_pump_alarm_coordinator.dart';
import 'package:ecare_health_flutter/pump/patch/application/patch_pump_connection_coordinator.dart';
import 'package:ecare_health_flutter/pump/patch/application/patch_pump_safety_validator.dart';
import 'package:ecare_health_flutter/pump/patch/application/patch_pump_state_machine.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_command_runner.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_local_store.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_protocol_mapper.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_repository.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_transport.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_alarm_popup.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_temp_basal_preview.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_telemetry_alarms.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_sn.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/db/operation_log.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_query_results.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_record_mapper.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_runtime_policy_loader.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_runtime_policy.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';
import 'package:ecare_health_flutter/pump/common/persistence/pump_record_repository.dart';
import 'package:ecare_health_flutter/pump/common/storage/pump_bind_time_helper.dart';

class PatchPumpService {
  PatchPumpService({
    required PatchPumpTransport transport,
    required PatchPumpCommandRunner commandRunner,
    required PatchPumpRepository repository,
    required PatchPumpLocalStore localStore,
    required PatchPumpSafetyPolicy safetyPolicy,
    PatchPumpActivationConfig? activationConfig,
    PatchPumpStateMachine? stateMachine,
    PatchPumpSafetyValidator? safetyValidator,
    PatchPumpAlarmCoordinator? alarmCoordinator,
    PatchPumpRuntimePolicy? runtimePolicy,
    DateTime Function()? clock,
  })  : _transport = transport,
        _commandRunner = commandRunner,
        _repository = repository,
        _localStore = localStore,
        _safetyPolicy = safetyPolicy,
        _activationConfig = activationConfig ?? PatchPumpActivationConfig.debug,
        _stateMachine = stateMachine ?? PatchPumpStateMachine(),
        _safetyValidator = safetyValidator ?? const PatchPumpSafetyValidator(),
        _alarmCoordinator = alarmCoordinator ?? PatchPumpAlarmCoordinator(),
        _runtimePolicy = runtimePolicy ?? PatchPumpRuntimePolicy.current,
        _clock = clock ?? DateTime.now {
    _snapshot = PatchPumpSnapshot(safetyPolicy: safetyPolicy);
    _eventSubscription = _transport.events.listen(_onEvent);
  }

  static Future<PatchPumpService> createDefault({
    required PatchPumpSafetyPolicy safetyPolicy,
    PatchPumpActivationConfig? activationConfig,
  }) async {
    final transport = PatchPumpBleTransport();
    final runner = PatchPumpCommandRunner(transport: transport);
    final mapper = const PatchPumpProtocolMapper();
    return PatchPumpService(
      transport: transport,
      commandRunner: runner,
      repository: PatchPumpRepository(runner: runner, mapper: mapper),
      localStore: await SharedPreferencesPatchPumpLocalStore.create(),
      safetyPolicy: safetyPolicy,
      activationConfig: activationConfig ?? PatchPumpActivationConfig.debug,
      runtimePolicy: await const PatchPumpRuntimePolicyLoader().load(),
    );
  }

  final PatchPumpTransport _transport;
  final PatchPumpCommandRunner _commandRunner;
  final PatchPumpRepository _repository;
  final PatchPumpLocalStore _localStore;
  PatchPumpSafetyPolicy _safetyPolicy;
  final PatchPumpActivationConfig _activationConfig;
  final PatchPumpStateMachine _stateMachine;
  final PatchPumpSafetyValidator _safetyValidator;
  final PatchPumpAlarmCoordinator _alarmCoordinator;
  final PatchPumpRuntimePolicy _runtimePolicy;
  final DateTime Function() _clock;

  final StreamController<PatchPumpSnapshot> _snapshotController =
      StreamController<PatchPumpSnapshot>.broadcast(sync: true);
  final StreamController<Map<String, dynamic>> _scanController =
      StreamController<Map<String, dynamic>>.broadcast(sync: true);
  late final StreamSubscription<Map<String, dynamic>> _eventSubscription;

  late PatchPumpSnapshot _snapshot;
  PatchPumpPersistedState? _persisted;
  List<PumpBolusRecord> _cachedTodayBolusRecords = [];
  Future<PatchPumpOperationResult<PatchPumpSnapshot>>? _bootstrapFuture;
  bool _disposed = false;
  int _bindGeneration = 0;

  /// [scanAndConnect] 新绑定期：bootstrap 跳过绑时写入，由 [_startNewBindPeriod] 统一清库。
  bool _pendingNewBindPeriod = false;

  /// 用户主动搜连/解绑期间抑制自动重连。
  bool _bindFlowInProgress = false;

  /// 结束佩戴过程中允许把设备 07 落到本地生命周期。
  bool _endWearInProgress = false;
  Timer? _fillWatchTimer;
  Timer? _therapyTimer;

  /// 蓝牙断连后由 [PatchPumpConnectionCoordinator] 决定是否退避重连。
  void Function(String reason)? onTransportDisconnected;
  void Function()? onSessionReadyForReconnect;
  void Function()? onNativeErrorForReconnect;

  PatchPumpSnapshot get snapshot => _snapshot;

  bool get isDisposed => _disposed;

  bool get bindFlowInProgress => _bindFlowInProgress;

  bool get shouldAutoReconnectBle {
    if (_disposed || _bindFlowInProgress) return false;
    if (!_snapshot.lifecycleStage.shouldAutoReconnectBle) return false;
    return _snapshot.isBound;
  }

  Stream<PatchPumpSnapshot> get snapshots => _snapshotController.stream;

  Stream<PatchPumpAlarm> get alarms => _alarmCoordinator.alarms;

  Stream<PatchPumpAlarmSignal> get alarmSignals => _alarmCoordinator.signals;

  Stream<Map<String, dynamic>> get scanEvents => _scanController.stream;

  Stream<Map<String, dynamic>> get scanResults => scanEvents.where(
        (event) => event['type'] == 'scanResult',
      );

  /// Inject device-specific payload cipher before calling *Encrypted APIs.
  void configureEncryptedCipher(PatchPumpPayloadCipher? cipher) {
    _transport.configureEncryptedCipher(cipher);
  }

  bool get supportsEncryptedCommands =>
      _transport.securityContext.supportsEncryptedCommands;

  Future<bool> isSessionReady() => _transport.isSessionReady();

  /// 冷启动：从本地恢复 SN/MAC 与泵生命周期，UI 先展示佩戴态，再走重连。
  Future<void> hydrateFromLocalStore() async {
    if (_disposed) return;
    if (_snapshot.isBound &&
        _snapshot.lifecycleStage != PatchPumpLifecycleStage.disconnected) {
      return;
    }
    final identity = await _localStore.loadLastIdentity();
    if (identity == null || !identity.isValid) return;
    _persisted = await _localStore.load(identity.sn);
    final stage =
        _persisted?.stage ?? PatchPumpLifecycleStage.reconciliationRequired;
    if (stage == PatchPumpLifecycleStage.disconnected) return;
    _stateMachine.restore(stage);
    _cachedTodayBolusRecords = [];
    final restoredPolicy = _persisted?.safetyPolicy;
    if (restoredPolicy != null) {
      _safetyPolicy = restoredPolicy;
    }
    _emit(
      _snapshot.copyWith(
        connectionState: PatchPumpConnectionState.disconnected,
        lifecycleStage: stage,
        mac: identity.mac.isNotEmpty ? identity.mac : (_persisted?.mac ?? ''),
        sn: identity.sn,
        appliedBasalProfile: _persisted?.appliedBasalProfile,
        basalPreset: _persisted?.basalPreset,
        lastBolus: _persisted?.lastBolus,
        activeBolus: _persisted?.activeBolus,
        activeTempBasal: _persisted?.activeTempBasal,
        activePause: _persisted?.activePause,
        safetyPolicy: _safetyPolicy,
        boundAt: _persisted?.boundAt,
        insertedAt: await _resolveInsertedAt(identity.sn),
      ),
    );
  }

  /// 已绑定设备重连：优先直连 MAC，失败再按 SN 扫描；不开启新绑定期、不清库。
  Future<PatchPumpOperationResult<void>> reconnectBound({
    String reason = 'reconnect',
  }) async {
    if (_disposed) {
      return const PatchPumpOperationResult(
        code: PatchPumpOperationCode.transportError,
        message: '贴敷泵服务已释放',
      );
    }
    if (_bindFlowInProgress) {
      return const PatchPumpOperationResult(
        code: PatchPumpOperationCode.invalidState,
        message: '正在绑定设备',
      );
    }
    if (await _transport.isSessionReady() && _snapshot.isReady) {
      await bootstrapAfterConnected();
      return const PatchPumpOperationResult.success();
    }
    var sn = _snapshot.sn.trim();
    var mac = _snapshot.mac.trim().toUpperCase();
    if (sn.isEmpty || mac.isEmpty) {
      final identity = await _localStore.loadLastIdentity();
      if (identity != null) {
        sn = identity.sn;
        if (mac.isEmpty) mac = identity.mac;
      }
    }
    if (sn.isEmpty) {
      return const PatchPumpOperationResult(
        code: PatchPumpOperationCode.invalidState,
        message: '没有已绑定的贴敷泵',
      );
    }
    if (mac.isNotEmpty) {
      final connectResult = await connect(mac: mac, sn: sn);
      if (connectResult.isSuccess && await waitUntilSessionReady()) {
        return const PatchPumpOperationResult.success();
      }
      try {
        await disconnect();
      } on Object {
        // 直连失败后改走扫描，忽略这次断开错误。
      }
    }
    return _discoverAndConnect(sn: sn, startNewBindPeriod: false);
  }

  Future<bool> startScan() => _transport.startScan();

  Future<bool> stopScan() => _transport.stopScan();

  Future<bool> waitUntilSessionReady({
    Duration timeout = const Duration(seconds: 15),
  }) async {
    if (_snapshot.isReady && await _transport.isSessionReady()) return true;
    try {
      await snapshots
          .firstWhere((value) =>
              value.connectionState == PatchPumpConnectionState.ready)
          .timeout(timeout);
      return await _transport.isSessionReady();
    } on TimeoutException {
      return false;
    }
  }

  Future<PatchPumpOperationResult<void>> connect({
    required String mac,
    required String sn,
  }) async {
    if (_disposed) {
      return const PatchPumpOperationResult(
        code: PatchPumpOperationCode.transportError,
        message: '贴敷泵服务已释放',
      );
    }
    await _transport.waitUntilEventChannelReady();
    _persisted = await _localStore.load(sn);
    _cachedTodayBolusRecords = [];
    final restoredPolicy = _persisted?.safetyPolicy;
    if (restoredPolicy != null) {
      _safetyPolicy = restoredPolicy;
    }
    _stateMachine.onConnecting();
    _emit(
      _snapshot.copyWith(
        connectionState: PatchPumpConnectionState.connecting,
        lifecycleStage: _stateMachine.stage,
        mac: mac,
        sn: sn,
        appliedBasalProfile: _persisted?.appliedBasalProfile,
        basalPreset: _persisted?.basalPreset,
        lastBolus: _persisted?.lastBolus,
        activeBolus: _persisted?.activeBolus,
        activeTempBasal: _persisted?.activeTempBasal,
        activePause: _persisted?.activePause,
        safetyPolicy: _safetyPolicy,
        boundAt: _persisted?.boundAt,
        insertedAt: await _resolveInsertedAt(sn),
      ),
    );
    final accepted = await _transport.connect(mac: mac, sn: sn);
    if (accepted && sn.trim().isNotEmpty) {
      await _localStore.saveLastIdentity(
        PatchPumpBoundIdentity(
          sn: PatchPumpSn.normalize(sn) ?? sn.trim().toUpperCase(),
          mac: mac.trim().toUpperCase(),
        ),
      );
    }
    return accepted
        ? const PatchPumpOperationResult.success()
        : const PatchPumpOperationResult(
            code: PatchPumpOperationCode.transportError,
            message: '蓝牙连接请求未被系统接受',
          );
  }

  /// 按包装盒 SN 扫描附近真实设备，建立蓝牙会话并完成开机同步。
  Future<PatchPumpOperationResult<void>> scanAndConnect({
    required String sn,
    String? mac,
    Duration scanTimeout = const Duration(seconds: 20),
  }) async {
    if (_disposed) {
      return const PatchPumpOperationResult(
        code: PatchPumpOperationCode.transportError,
        message: '贴敷泵服务已释放',
      );
    }
    final normalized = PatchPumpSn.normalize(sn) ?? sn.trim().toUpperCase();
    if (normalized.isEmpty) {
      return const PatchPumpOperationResult(
        code: PatchPumpOperationCode.invalidInput,
        message: '设备 SN 无效',
      );
    }
    if (PatchPumpSn.normalize(_snapshot.sn) ==
            PatchPumpSn.normalize(normalized) &&
        _snapshot.isReady &&
        await _transport.isSessionReady()) {
      await _ensureBoundAt();
      return const PatchPumpOperationResult.success();
    }
    _bindFlowInProgress = true;
    try {
      if (_snapshot.isLinked || await _transport.isSessionReady()) {
        await disconnect();
      }
      final result = await _discoverAndConnect(
        sn: normalized,
        mac: mac,
        startNewBindPeriod: true,
        scanTimeout: scanTimeout,
      );
      return result;
    } finally {
      _bindFlowInProgress = false;
    }
  }

  Future<PatchPumpOperationResult<void>> _discoverAndConnect({
    required String sn,
    required bool startNewBindPeriod,
    String? mac,
    Duration scanTimeout = const Duration(seconds: 20),
  }) async {
    await _transport.waitUntilEventChannelReady();
    if (startNewBindPeriod) {
      _stateMachine.onConnecting();
    }
    _emit(
      _snapshot.copyWith(
        connectionState: PatchPumpConnectionState.connecting,
        lifecycleStage: _stateMachine.stage,
        sn: sn,
      ),
    );

    final knownMac = (mac ?? '').trim().toUpperCase();
    if (knownMac.isNotEmpty) {
      final direct = await _connectAfterDiscovery(
        mac: knownMac,
        sn: sn,
        startNewBindPeriod: startNewBindPeriod,
      );
      if (direct.isSuccess) return direct;
      try {
        await disconnect();
      } on Object {
        // 已知 MAC 直连失败后改走扫描。
      }
    }

    final found = Completer<Map<String, dynamic>>();
    final subscription = scanResults.listen((event) {
      final eventMac = (event['mac'] as String? ?? '').trim().toUpperCase();
      if (eventMac.isEmpty) return;
      if (knownMac.isNotEmpty && eventMac != knownMac) return;
      if (knownMac.isEmpty &&
          !PatchPumpSn.matchesAdvertisement(
            target: sn,
            advertisedSn: event['sn'] as String?,
            name: event['name'] as String?,
          )) {
        return;
      }
      if (!found.isCompleted) {
        found.complete(Map<String, dynamic>.from(event));
      }
    });
    final started = await startScan();
    if (!started) {
      await subscription.cancel();
      _resetDisconnected();
      return const PatchPumpOperationResult(
        code: PatchPumpOperationCode.transportError,
        message: '无法开始扫描附近设备',
      );
    }

    Map<String, dynamic> device;
    try {
      device = await found.future.timeout(scanTimeout);
    } on TimeoutException {
      await subscription.cancel();
      await stopScan();
      _resetDisconnected();
      return const PatchPumpOperationResult(
        code: PatchPumpOperationCode.timeout,
        message: '附近未发现该设备，请确认泵已开机、蓝牙已打开，并将泵放在手机附近',
      );
    } catch (error) {
      await subscription.cancel();
      await stopScan();
      _resetDisconnected();
      return _failure<void>(error);
    }
    await subscription.cancel();
    await stopScan();

    final discoveredMac = (device['mac'] as String? ?? '').trim().toUpperCase();
    return _connectAfterDiscovery(
      mac: discoveredMac,
      sn: sn,
      startNewBindPeriod: startNewBindPeriod,
    );
  }

  Future<PatchPumpOperationResult<void>> _connectAfterDiscovery({
    required String mac,
    required String sn,
    required bool startNewBindPeriod,
  }) async {
    _pendingNewBindPeriod = startNewBindPeriod;
    try {
      final connectResult = await connect(mac: mac, sn: sn);
      if (!connectResult.isSuccess) {
        await disconnect();
        return connectResult;
      }
      final ready = await waitUntilSessionReady();
      if (!ready) {
        await disconnect();
        return const PatchPumpOperationResult(
          code: PatchPumpOperationCode.timeout,
          message: '设备已发现，但蓝牙会话未就绪',
        );
      }
      final boot = await bootstrapAfterConnected();
      if (!boot.isSuccess) {
        await disconnect();
        return PatchPumpOperationResult(
          code: boot.code,
          message: boot.message,
        );
      }
      if (startNewBindPeriod) {
        await _startNewBindPeriod();
        await _logOperation(OperationLogAction.bindDevice);
      }
      PatchPumpConnectionCoordinator.instance.resumeAutoReconnect();
      return const PatchPumpOperationResult.success();
    } finally {
      _pendingNewBindPeriod = false;
    }
  }

  void _resetDisconnected() {
    _cancelFillWatch();
    final persistedStage = _persisted?.stage;
    if (persistedStage != null &&
        persistedStage != PatchPumpLifecycleStage.disconnected) {
      _stateMachine.restore(persistedStage);
    } else {
      _stateMachine.resetToIdle();
    }
    _emit(
      _snapshot.copyWith(
        connectionState: PatchPumpConnectionState.disconnected,
        lifecycleStage: _stateMachine.stage,
      ),
    );
  }

  Future<void> disconnect() async {
    _cancelFillWatch();
    _cancelTherapyTimer();
    await _transport.disconnect();
    _emit(
      _snapshot.copyWith(
        connectionState: PatchPumpConnectionState.disconnected,
      ),
    );
  }

  /// 解绑：断开蓝牙并删除本机该泵的绑定时刻、运行时缓存和记录窗口。
  Future<PatchPumpOperationResult<void>> unbind() async {
    if (_disposed) {
      return const PatchPumpOperationResult(
        code: PatchPumpOperationCode.transportError,
        message: '贴敷泵服务已释放',
      );
    }
    final sn = _snapshot.sn.trim();
    _bindGeneration++;
    _bootstrapFuture = null;
    PatchPumpConnectionCoordinator.instance.stopAutoReconnect();
    _bindFlowInProgress = true;
    _cancelFillWatch();
    _cancelTherapyTimer();
    try {
      try {
        await _transport.disconnect();
      } on Object {
        // 本地解绑不依赖蓝牙是否仍在线。
      }
      await _clearBindRecords(sn);
      await _localStore.clearLastIdentity();
      _stateMachine.resetToIdle();
      _emit(const PatchPumpSnapshot());
      await DBUtil().recordOperationLog(
        action: OperationLogAction.unbindDevice,
        deviceSn: sn,
        deviceType: 'patch_pump',
      );
      return const PatchPumpOperationResult.success();
    } finally {
      _bindFlowInProgress = false;
    }
  }

  Future<PatchPumpOperationResult<PatchPumpSnapshot>>
      bootstrapAfterConnected() {
    final running = _bootstrapFuture;
    if (running != null) return running;
    final future = _bootstrap();
    _bootstrapFuture = future;
    future.whenComplete(() {
      if (identical(_bootstrapFuture, future)) _bootstrapFuture = null;
    });
    return future;
  }

  Future<PatchPumpOperationResult<PatchPumpSnapshot>> _bootstrap() async {
    final generation = _bindGeneration;
    if (!await _transport.isSessionReady()) {
      return const PatchPumpOperationResult(
        code: PatchPumpOperationCode.notConnected,
        message: '贴敷泵蓝牙会话尚未就绪',
      );
    }
    // 留出一小段 Notify 稳定时间，避免刚连上立即发 0x01 无应答。
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (generation != _bindGeneration) {
      return const PatchPumpOperationResult(
        code: PatchPumpOperationCode.invalidState,
        message: '绑定已解除',
      );
    }
    try {
      final data = await _repository.bootstrap(_clock());
      // 广播名后缀（如 01）与协议 SN（如 HS26080000729）可能不同，以设备上报为准。
      final deviceSn =
          PatchPumpSn.normalize(data.sn) ?? data.sn.trim().toUpperCase();
      final restoredStage = _persisted?.stage;
      final honorStopped = _runtimePolicy.shouldApplyStoppedDeviceStatus(
        statusCode: data.deviceStatusCode,
        batteryPercent: data.batteryPercent,
        reservoirX100: data.reservoirX100,
        reservoirUnknown: data.reservoirUnknown,
      );
      final PatchPumpLifecycleStage stage;
      if (honorStopped) {
        stage = _stateMachine.reconcile(
          filled: data.filled,
          infusionRunning: data.infusionRunning,
          persistedStage: restoredStage,
          deviceStatusCode: data.deviceStatusCode,
        );
      } else {
        final keep = switch (restoredStage) {
          PatchPumpLifecycleStage.paused => PatchPumpLifecycleStage.paused,
          PatchPumpLifecycleStage.inserted => PatchPumpLifecycleStage.inserted,
          PatchPumpLifecycleStage.primed => PatchPumpLifecycleStage.primed,
          PatchPumpLifecycleStage.filled => PatchPumpLifecycleStage.filled,
          PatchPumpLifecycleStage.stopped => PatchPumpLifecycleStage.infusing,
          _ => data.infusionRunning == false
              ? PatchPumpLifecycleStage.paused
              : PatchPumpLifecycleStage.infusing,
        };
        _stateMachine.restore(keep);
        stage = _stateMachine.stage;
      }
      final completeBasal = data.basalRead?.isCompleteDay == true
          ? data.basalRead!.profile
          : _persisted?.appliedBasalProfile;
      if (generation != _bindGeneration) {
        return const PatchPumpOperationResult(
          code: PatchPumpOperationCode.invalidState,
          message: '绑定已解除',
        );
      }
      await _syncSafetyLimitsFromDevice();
      final previousInsertedAt = _snapshot.insertedAt;
      var next = _snapshot.copyWith(
        connectionState: PatchPumpConnectionState.ready,
        lifecycleStage: stage,
        sn: deviceSn.isNotEmpty ? deviceSn : _snapshot.sn,
        firmwareVersion: data.firmwareVersion,
        batteryPercent: data.batteryPercent,
        reservoirX100: data.reservoirX100,
        reservoirUnknown: data.reservoirUnknown,
        totalInfusedX100: data.totalInfusedX100,
        filled: data.filled,
        infusionRunning: data.infusionRunning,
        deviceStatusCode:
            honorStopped ? data.deviceStatusCode : _snapshot.deviceStatusCode,
        personalEdition: data.personalEdition,
        appliedBasalProfile: completeBasal,
        lastBolus: _currentLastBolus,
        activePause: stage == PatchPumpLifecycleStage.paused
            ? _persisted?.activePause
            : null,
        clearActivePause: stage != PatchPumpLifecycleStage.paused,
        safetyPolicy: _safetyPolicy,
      );
      if (!_pendingNewBindPeriod) {
        next = _withInsertedAt(next);
      }
      _emit(next);
      if (!_pendingNewBindPeriod &&
          previousInsertedAt == null &&
          next.insertedAt != null) {
        await _persistInsertedAtIfNeeded(next.insertedAt);
      }
      if (!_pendingNewBindPeriod) {
        await _ensureBoundAt();
      }
      await _persistRuntime();
      _scheduleFillWatch();
      unawaited(_reconcileTimedTherapy());
      unawaited(_syncHistorySinceBind(mode: PatchPumpFrameMode.plain));
      return PatchPumpOperationResult.success(_snapshot);
    } catch (error) {
      return _failure<PatchPumpSnapshot>(error);
    }
  }

  PatchPumpValidationResult validateBasal(PatchPumpBasalProfile profile) =>
      _safetyValidator.validateBasal(profile, _safetyPolicy);

  Future<PatchPumpOperationResult<void>> applySafetyLimits(
    PatchPumpSafetyPolicy policy,
  ) async {
    final clamped = PatchPumpSafetyPolicy(
      maxBasalRateX100: policy.maxBasalRateX100.clamp(
        PatchPumpSafetyPolicy.minBasalRateX100,
        PatchPumpSafetyPolicy.maxBasalRateCapX100,
      ),
      maxDailyBasalX100: policy.maxDailyBasalX100.clamp(
        PatchPumpSafetyPolicy.minDailyX100,
        PatchPumpSafetyPolicy.maxDailyCapX100,
      ),
      maxBolusX100: policy.maxBolusX100.clamp(
        PatchPumpSafetyPolicy.minBolusX100,
        PatchPumpSafetyPolicy.maxBolusCapX100,
      ),
      maxDailyBolusX100: policy.maxDailyBolusX100.clamp(
        PatchPumpSafetyPolicy.minDailyX100,
        PatchPumpSafetyPolicy.maxDailyCapX100,
      ),
      regularBolusRateX100: policy.regularBolusRateX100.clamp(
        PatchPumpSafetyPolicy.minRegularBolusRateX100,
        PatchPumpSafetyPolicy.maxRegularBolusRateCapX100,
      ),
      reservoirLowLimitX100: policy.reservoirLowLimitX100.clamp(
        PatchPumpSafetyPolicy.minReservoirLowLimitX100,
        PatchPumpSafetyPolicy.maxReservoirLowLimitCapX100,
      ),
    );
    _safetyPolicy = clamped;
    _emit(_snapshot.copyWith(safetyPolicy: clamped));
    await _persistRuntime();
    if (!_snapshot.isReady) {
      await _logOperation(
        OperationLogAction.setSafetyParameters,
        detail: _safetyDetail(clamped),
      );
      return const PatchPumpOperationResult.success();
    }
    try {
      await _repository.setMaxBasalRateLimit(clamped.maxBasalRateX100);
      await _repository.setMaxBolusLimit(clamped.maxBolusX100);
      await _repository.setRegularBolusRateLimit(clamped.regularBolusRateX100);
      await _repository.setReservoirLowLimit(clamped.reservoirLowLimitX100);
      await _logOperation(
        OperationLogAction.setSafetyParameters,
        detail: _safetyDetail(clamped),
      );
      return const PatchPumpOperationResult.success();
    } catch (error) {
      return _failure<void>(error);
    }
  }

  Future<void> _syncSafetyLimitsFromDevice() async {
    try {
      final maxBasal = await _repository.queryMaxBasalRateX100();
      final maxBolus = await _repository.queryMaxBolusX100();
      final regularBolusRate = await _repository.queryRegularBolusRateX100();
      final reservoirLow = await _repository.queryReservoirLowLimitX100();
      var next = _safetyPolicy;
      if (maxBasal >= PatchPumpSafetyPolicy.minBasalRateX100 &&
          maxBasal <= PatchPumpSafetyPolicy.maxBasalRateCapX100) {
        next = next.copyWith(maxBasalRateX100: maxBasal);
      }
      if (maxBolus >= PatchPumpSafetyPolicy.minBolusX100 &&
          maxBolus <= PatchPumpSafetyPolicy.maxBolusCapX100) {
        next = next.copyWith(maxBolusX100: maxBolus);
      }
      if (regularBolusRate >= PatchPumpSafetyPolicy.minRegularBolusRateX100 &&
          regularBolusRate <= PatchPumpSafetyPolicy.maxRegularBolusRateCapX100) {
        next = next.copyWith(regularBolusRateX100: regularBolusRate);
      }
      if (reservoirLow >= PatchPumpSafetyPolicy.minReservoirLowLimitX100 &&
          reservoirLow <= PatchPumpSafetyPolicy.maxReservoirLowLimitCapX100) {
        next = next.copyWith(reservoirLowLimitX100: reservoirLow);
      }
      _safetyPolicy = next;
    } catch (_) {
      // 查询失败时保留本机已保存的阈值，不阻断开机同步。
    }
  }

  Future<PatchPumpOperationResult<void>> saveBasalPreset(
    PatchPumpBasalProfile profile, {
    Set<String> confirmedWarningCodes = const <String>{},
  }) async {
    final validation = validateBasal(profile);
    final rejected = _validationFailure<void>(
      validation,
      confirmedWarningCodes,
    );
    if (rejected != null) return rejected;
    _emit(_snapshot.copyWith(basalPreset: profile));
    await _persistRuntime();
    await _logOperation(
      OperationLogAction.saveBasalProfile,
      detail: jsonEncode({'segmentCount': profile.segments.length}),
    );
    return const PatchPumpOperationResult.success();
  }

  Future<PatchPumpOperationResult<void>> applyBasalProfile(
    PatchPumpBasalProfile profile, {
    Set<String> confirmedWarningCodes = const <String>{},
  }) =>
      _applyBasalProfile(profile, confirmedWarningCodes: confirmedWarningCodes);

  Future<PatchPumpOperationResult<void>> applyBasalProfileEncrypted(
    PatchPumpBasalProfile profile, {
    Set<String> confirmedWarningCodes = const <String>{},
  }) =>
      _applyBasalProfile(
        profile,
        confirmedWarningCodes: confirmedWarningCodes,
        mode: PatchPumpFrameMode.encrypted,
      );

  Future<PatchPumpOperationResult<void>> _applyBasalProfile(
    PatchPumpBasalProfile profile, {
    Set<String> confirmedWarningCodes = const <String>{},
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final unavailable = await _requireReady();
    if (unavailable != null) return unavailable;
    final gated = _therapyUnavailable();
    if (gated != null) return gated;
    if (_criticalAlarmBlocksControl) return _criticalAlarmFailure();
    final validation = validateBasal(profile);
    final rejected = _validationFailure<void>(
      validation,
      confirmedWarningCodes,
    );
    if (rejected != null) return rejected;
    try {
      await _repository.applyBasalProfile(profile, mode: mode);
      _emit(
        _snapshot.copyWith(
          appliedBasalProfile: profile,
          basalPreset: profile,
          clearActiveTempBasal: true,
        ),
      );
      _scheduleTherapyTimer();
      await _persistRuntime();
      await _logOperation(
        OperationLogAction.dispatchBasalProfile,
        detail: jsonEncode({'segmentCount': profile.segments.length}),
      );
      return const PatchPumpOperationResult.success();
    } catch (error) {
      return _failure<void>(error);
    }
  }

  Future<PatchPumpOperationResult<void>> startPrime() async {
    final unavailable = await _requireReady();
    if (unavailable != null) return unavailable;
    if (_criticalAlarmBlocksControl) return _criticalAlarmFailure();
    final config = _activationConfig;
    if (config.primeMotorSteps <= 0) {
      return const PatchPumpOperationResult(
        code: PatchPumpOperationCode.missingConfiguration,
        message: '协议未提供充盈电机步数，需设备方提供配置后才能执行',
      );
    }
    if (_stateMachine.stage != PatchPumpLifecycleStage.filled) {
      return _invalidStage('只有确认已灌药后才能开始充盈');
    }
    try {
      await _repository.startPrime(config.primeMotorSteps);
      await _waitForStage(
        PatchPumpLifecycleStage.primed,
        timeout: const Duration(minutes: 2),
      );
      await _persistRuntime();
      return const PatchPumpOperationResult.success();
    } catch (error) {
      return _failure<void>(error);
    }
  }

  Future<PatchPumpOperationResult<void>>? _confirmFillFuture;

  /// 01 时 0x05 暂无 filled：调试入口把状态机一并改成已灌药，后续走正式充盈。
  Future<PatchPumpOperationResult<void>> debugMarkFillCompleted() async {
    switch (_stateMachine.stage) {
      case PatchPumpLifecycleStage.filled:
      case PatchPumpLifecycleStage.priming:
      case PatchPumpLifecycleStage.primed:
      case PatchPumpLifecycleStage.inserting:
      case PatchPumpLifecycleStage.inserted:
      case PatchPumpLifecycleStage.infusing:
      case PatchPumpLifecycleStage.paused:
        _emit(_snapshot.copyWith(
          filled: true,
          lifecycleStage: _stateMachine.stage,
        ));
        return const PatchPumpOperationResult.success();
      case PatchPumpLifecycleStage.awaitingFill:
      case PatchPumpLifecycleStage.initializing:
        break;
      case PatchPumpLifecycleStage.disconnected:
      case PatchPumpLifecycleStage.stopped:
      case PatchPumpLifecycleStage.reconciliationRequired:
        return _invalidStage('当前状态不能标记已灌药');
    }
    _stateMachine.onFillCompleted();
    _emit(
      _snapshot.copyWith(
        filled: true,
        lifecycleStage: _stateMachine.stage,
      ),
    );
    await _persistRuntime();
    return const PatchPumpOperationResult.success();
  }

  /// 用户在首页确认灌药完成：下发充盈后首页进入「已充盈未植入」，不等待 0x15 完成。
  Future<PatchPumpOperationResult<void>> confirmFillCompleted() async {
    final running = _confirmFillFuture;
    if (running != null) return running;
    final future = _confirmFillCompleted();
    _confirmFillFuture = future;
    future.whenComplete(() {
      if (identical(_confirmFillFuture, future)) _confirmFillFuture = null;
    });
    return future;
  }

  Future<PatchPumpOperationResult<void>> _confirmFillCompleted() async {
    if (_stateMachine.stage == PatchPumpLifecycleStage.primed ||
        _stateMachine.stage == PatchPumpLifecycleStage.inserting ||
        _stateMachine.stage == PatchPumpLifecycleStage.inserted ||
        _stateMachine.stage == PatchPumpLifecycleStage.infusing ||
        _stateMachine.stage == PatchPumpLifecycleStage.paused) {
      return const PatchPumpOperationResult.success();
    }
    if (_stateMachine.stage != PatchPumpLifecycleStage.filled) {
      return _invalidStage('请等待泵上报已灌药后再确认');
    }
    final unavailable = await _requireReady();
    if (unavailable != null) return unavailable;
    if (_criticalAlarmBlocksControl) return _criticalAlarmFailure();
    final config = _activationConfig;
    if (config.primeMotorSteps <= 0) {
      return const PatchPumpOperationResult(
        code: PatchPumpOperationCode.missingConfiguration,
        message: '协议未提供充盈电机步数，需设备方提供配置后才能执行',
      );
    }
    try {
      _stateMachine.onPrimeFinished();
      _emit(_snapshot.copyWith(lifecycleStage: _stateMachine.stage));
      await _repository.startPrime(config.primeMotorSteps);
      await _persistRuntime();
      return const PatchPumpOperationResult.success();
    } catch (error) {
      if (_stateMachine.stage == PatchPumpLifecycleStage.primed) {
        _stateMachine.restore(PatchPumpLifecycleStage.filled);
        _emit(_snapshot.copyWith(lifecycleStage: _stateMachine.stage));
      }
      return _failure<void>(error);
    }
  }

  Future<PatchPumpOperationResult<PatchPumpReservoirReading>> queryReservoir() async {
    final unavailable = await _requireReady();
    if (unavailable != null) {
      return PatchPumpOperationResult(
        code: unavailable.code,
        message: unavailable.message,
      );
    }
    try {
      final reading = await _repository.queryReservoir();
      _emit(
        _snapshot.copyWith(
          reservoirX100: reading.amountX100,
          reservoirUnknown: reading.unknown,
        ),
      );
      await _persistRuntime();
      return PatchPumpOperationResult.success(reading);
    } catch (error) {
      return _failure<PatchPumpReservoirReading>(error);
    }
  }

  Future<PatchPumpOperationResult<void>> startInsert() async {
    final unavailable = await _requireReady();
    if (unavailable != null) return unavailable;
    if (_criticalAlarmBlocksControl) return _criticalAlarmFailure();
    if (!_runtimePolicy.requireInsertHardwareComplete) {
      return _completeInsertLocally();
    }
    final config = _activationConfig;
    if (config.insertMotorSteps <= 0) {
      return const PatchPumpOperationResult(
        code: PatchPumpOperationCode.missingConfiguration,
        message: '协议未提供植入电机步数，需设备方提供配置后才能执行',
      );
    }
    final inFlightPrime = _confirmFillFuture;
    if (inFlightPrime != null) {
      final primed = await inFlightPrime;
      if (!primed.isSuccess) return primed;
    }
    if (_stateMachine.stage == PatchPumpLifecycleStage.filled) {
      final primed = await confirmFillCompleted();
      if (!primed.isSuccess) return primed;
    }
    if (_stateMachine.stage != PatchPumpLifecycleStage.primed) {
      return _invalidStage('只有充盈完成后才能开始植入');
    }
    try {
      await _repository.startInsert(config.insertMotorSteps);
      await _waitForStage(
        PatchPumpLifecycleStage.inserted,
        timeout: const Duration(minutes: 2),
      );
      await _persistInsertedAtIfNeeded(_snapshot.insertedAt);
      await _persistRuntime();
      return const PatchPumpOperationResult.success();
    } catch (error) {
      return _failure<void>(error);
    }
  }

  /// 开发旁路：植入二次确认后本地直接进入 04，不下发 0x11、不等 0x16。
  Future<PatchPumpOperationResult<void>> _completeInsertLocally() async {
    switch (_stateMachine.stage) {
      case PatchPumpLifecycleStage.inserted:
      case PatchPumpLifecycleStage.infusing:
      case PatchPumpLifecycleStage.paused:
        return const PatchPumpOperationResult.success();
      case PatchPumpLifecycleStage.disconnected:
      case PatchPumpLifecycleStage.stopped:
      case PatchPumpLifecycleStage.reconciliationRequired:
        return _invalidStage('当前状态不能模拟植入完成');
      case PatchPumpLifecycleStage.initializing:
      case PatchPumpLifecycleStage.awaitingFill:
      case PatchPumpLifecycleStage.filled:
      case PatchPumpLifecycleStage.priming:
      case PatchPumpLifecycleStage.primed:
      case PatchPumpLifecycleStage.inserting:
        break;
    }
    _stateMachine.restore(PatchPumpLifecycleStage.inserted);
    var next = _snapshot.copyWith(
      filled: true,
      lifecycleStage: _stateMachine.stage,
      deviceStatusCode: PatchPumpProtocolConstants.deviceStatusInserted,
    );
    next = _withInsertedAt(next);
    _emit(next);
    await _persistInsertedAtIfNeeded(_snapshot.insertedAt);
    await _persistRuntime();
    return const PatchPumpOperationResult.success();
  }

  Future<PatchPumpOperationResult<void>> startInfusion() =>
      _setInfusionRunning(true, targetStage: PatchPumpLifecycleStage.infusing);

  Future<PatchPumpOperationResult<void>> startInfusionEncrypted() =>
      _setInfusionRunning(
        true,
        targetStage: PatchPumpLifecycleStage.infusing,
        mode: PatchPumpFrameMode.encrypted,
      );

  PatchPumpValidationResult validateBolus(
    PatchPumpBolusRequest request, {
    bool checkRuntimeLimits = true,
  }) =>
      _safetyValidator.validateBolus(
        request: request,
        policy: _safetyPolicy,
        reservoirX100: _snapshot.reservoirX100,
        reservoirUnknown: _snapshot.reservoirUnknown,
        todayRecords: _todayBolusRecordsForSafety(),
        now: _clock(),
        checkRuntimeLimits: checkRuntimeLimits,
      );

  List<PumpBolusRecord> _todayBolusRecordsForSafety() {
    final now = _clock();
    final dayStart = DateTime(now.year, now.month, now.day);
    return _cachedTodayBolusRecords.where((record) {
      final ms = PumpDateUtils.parseRecordEpochMs(record.measureTime);
      return ms >= dayStart.millisecondsSinceEpoch;
    }).toList(growable: false);
  }

  Future<PatchPumpOperationResult<void>> deliverBolus(
    PatchPumpBolusRequest request,
  ) =>
      _deliverBolus(request, mode: PatchPumpFrameMode.plain);

  Future<PatchPumpOperationResult<void>> deliverBolusEncrypted(
    PatchPumpBolusRequest request,
  ) =>
      _deliverBolus(request, mode: PatchPumpFrameMode.encrypted);

  Future<PatchPumpOperationResult<void>> _deliverBolus(
    PatchPumpBolusRequest request, {
    required PatchPumpFrameMode mode,
  }) async {
    final unavailable = await _requireReady();
    if (unavailable != null) return unavailable;
    final gated = _therapyUnavailable();
    if (gated != null) return gated;
    if (_criticalAlarmBlocksControl) return _criticalAlarmFailure();
    if (_stateMachine.stage != PatchPumpLifecycleStage.infusing) {
      return _invalidStage('大剂量只能在输注运行状态下下发');
    }
    if (_snapshot.isBolusInfusingAt(_clock())) {
      return _invalidStage('正在输注大剂量，请等待完成或先取消');
    }
    final validation = validateBolus(request);
    final rejected = _validationFailure<void>(
      validation,
      request.confirmedWarningCodes,
    );
    if (rejected != null) return rejected;
    try {
      await _repository.sendBolusParameter(request, mode: mode);
      final now = _clock();
      final record = PatchPumpBolusRecord(
        startedAt: now,
        finishedAt: now,
        doseX100: request.doseX100,
        infusionFlag: _bolusInfusionFlag(request.mode),
        result: PatchPumpProtocolConstants.infusionResultCompleted,
      );
      await PumpRecordRepository.instance.saveBolusRecords(
        {
          'pumpSN': _snapshot.sn.trim(),
          'records': [PatchPumpRecordMapper.bolusFromDelivered(record)],
        },
        needUpload: false,
      );
      unawaited(_reloadTodayBolusCache());
      final active = PatchPumpActiveBolus(
        mode: request.mode,
        doseX100: request.doseX100,
        durationMin: request.durationMin,
        startedAt: now,
      );
      _emit(
        _snapshot.copyWith(
          lastBolus: record,
          activeBolus: active.isActiveAt(now) ? active : null,
          clearActiveBolus: !active.isActiveAt(now),
        ),
      );
      _scheduleTherapyTimer();
      await _persistRuntime();
      await _logOperation(
        OperationLogAction.dispatchBolus,
        detail: jsonEncode({
          'doseX100': request.doseX100,
          'mode': request.mode.name,
          'durationMin': request.durationMin,
        }),
      );
      return const PatchPumpOperationResult.success();
    } catch (error) {
      return _failure<void>(error);
    }
  }

  Future<PatchPumpOperationResult<void>> cancelActiveBolus() async {
    final active = _snapshot.activeBolus;
    if (active == null || !active.isActiveAt(_clock())) {
      _emit(_snapshot.copyWith(clearActiveBolus: true));
      await _persistRuntime();
      return const PatchPumpOperationResult.success();
    }
    if (!active.isExtended) {
      _emit(_snapshot.copyWith(clearActiveBolus: true));
      _scheduleTherapyTimer();
      await _persistRuntime();
      return const PatchPumpOperationResult.success();
    }
    final unavailable = await _requireReady();
    if (unavailable != null) return unavailable;
    if (_stateMachine.stage == PatchPumpLifecycleStage.paused) {
      _emit(_snapshot.copyWith(clearActiveBolus: true));
      _scheduleTherapyTimer();
      await _persistRuntime();
      return const PatchPumpOperationResult.success();
    }
    if (_stateMachine.stage != PatchPumpLifecycleStage.infusing) {
      return _invalidStage('当前状态不能取消大剂量');
    }
    try {
      await _repository.setInfusionEnabled(false);
      _stateMachine.onInfusionPaused();
      await _repository.setInfusionEnabled(true);
      _stateMachine.onInfusionStarted();
      _emit(
        _snapshot.copyWith(
          lifecycleStage: _stateMachine.stage,
          infusionRunning: true,
          clearActiveBolus: true,
        ),
      );
      _scheduleTherapyTimer();
      await _persistRuntime();
      return const PatchPumpOperationResult.success();
    } catch (error) {
      return _failure<void>(error);
    }
  }

  Future<void> _logOperation(String action, {String? detail}) async {
    await DBUtil().recordOperationLog(
      action: action,
      deviceSn: _snapshot.sn.trim(),
      deviceType: 'patch_pump',
      detail: detail,
    );
  }

  String _safetyDetail(PatchPumpSafetyPolicy policy) => jsonEncode({
        'maxBasalRateX100': policy.maxBasalRateX100,
        'maxDailyBasalX100': policy.maxDailyBasalX100,
        'maxBolusX100': policy.maxBolusX100,
        'maxDailyBolusX100': policy.maxDailyBolusX100,
        'regularBolusRateX100': policy.regularBolusRateX100,
        'reservoirLowLimitX100': policy.reservoirLowLimitX100,
      });

  Future<PatchPumpOperationResult<void>> applyTempBasal({
    required PatchPumpTempBasalKind kind,
    required int percentDelta,
    required int rateX100,
    required int durationMinutes,
  }) async {
    final unavailable = await _requireReady();
    if (unavailable != null) return unavailable;
    final gated = _therapyUnavailable();
    if (gated != null) return gated;
    if (_criticalAlarmBlocksControl) return _criticalAlarmFailure();
    if (_stateMachine.stage != PatchPumpLifecycleStage.infusing) {
      return _invalidStage('临时基础率只能在输注中设置');
    }
    if (durationMinutes < PatchPumpTempBasalLimits.minDurationMinutes ||
        durationMinutes > PatchPumpTempBasalLimits.maxDurationMinutes) {
      return const PatchPumpOperationResult(
        code: PatchPumpOperationCode.invalidInput,
        message: '临时基础率时长需在 0.5～12 小时之间',
      );
    }
    final standard = _snapshot.activeTempBasal?.standardProfile ??
        _snapshot.appliedBasalProfile;
    if (standard == null || standard.segments.isEmpty) {
      return _invalidStage('没有已下发的基础率，不能设置临时基础率');
    }
    final applied = _buildTempBasalProfile(
      standard: standard,
      kind: kind,
      percentDelta: percentDelta,
      rateX100: rateX100,
    );
    final validation = validateBasal(applied);
    final rejected = _validationFailure<void>(
      validation,
      {for (final issue in validation.warnings) issue.code},
    );
    if (rejected != null) return rejected;
    try {
      final now = _clock();
      final resolvedRateX100 = _resolveTempBasalRateX100(
        kind: kind,
        percentDelta: percentDelta,
        rateX100: rateX100,
        standard: standard,
        at: now,
      );
      await _repository.sendTempBasalParam(
        start: now,
        end: now.add(Duration(minutes: durationMinutes)),
        rateX100: resolvedRateX100,
      );
      _emit(
        _snapshot.copyWith(
          activeTempBasal: PatchPumpActiveTempBasal(
            kind: kind,
            percentDelta: percentDelta,
            rateX100: resolvedRateX100,
            durationMinutes: durationMinutes,
            startedAt: now,
            standardProfile: standard,
            appliedProfile: applied,
          ),
        ),
      );
      _scheduleTherapyTimer();
      await _persistRuntime();
      return const PatchPumpOperationResult.success();
    } catch (error) {
      return _failure<void>(error);
    }
  }

  Future<PatchPumpOperationResult<void>> cancelTempBasal() async {
    final active = _snapshot.activeTempBasal;
    if (active == null) {
      return const PatchPumpOperationResult.success();
    }
    final unavailable = await _requireReady();
    if (unavailable != null) return unavailable;
    try {
      await _repository.applyBasalProfile(active.standardProfile);
      _emit(
        _snapshot.copyWith(
          appliedBasalProfile: active.standardProfile,
          clearActiveTempBasal: true,
        ),
      );
      _scheduleTherapyTimer();
      await _persistRuntime();
      return const PatchPumpOperationResult.success();
    } catch (error) {
      return _failure<void>(error);
    }
  }

  Future<PatchPumpOperationResult<void>> pauseInfusion({
    required int durationMinutes,
  }) =>
      _pauseInfusion(durationMinutes: durationMinutes);

  Future<PatchPumpOperationResult<void>> pauseInfusionEncrypted({
    required int durationMinutes,
  }) =>
      _pauseInfusion(
        durationMinutes: durationMinutes,
        mode: PatchPumpFrameMode.encrypted,
      );

  Future<PatchPumpOperationResult<void>> _pauseInfusion({
    required int durationMinutes,
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    if (durationMinutes < 30 || durationMinutes > 120) {
      return const PatchPumpOperationResult(
        code: PatchPumpOperationCode.invalidInput,
        message: '暂停时长需在 0.5 到 2 小时之间',
      );
    }
    if (_snapshot.activeTempBasal != null) {
      await cancelTempBasal();
    }
    final result = await _setInfusionRunning(
      false,
      targetStage: PatchPumpLifecycleStage.paused,
      mode: mode,
    );
    if (!result.isSuccess) return result;
    _emit(
      _snapshot.copyWith(
        activePause: PatchPumpActivePause(
          durationMinutes: durationMinutes,
          startedAt: _clock(),
        ),
        clearActiveTempBasal: true,
      ),
    );
    await _persistRuntime();
    _scheduleTherapyTimer();
    return result;
  }

  Future<PatchPumpOperationResult<void>> resumeInfusion() =>
      _setInfusionRunning(true, targetStage: PatchPumpLifecycleStage.infusing);

  Future<PatchPumpOperationResult<void>> resumeInfusionEncrypted() =>
      _setInfusionRunning(
        true,
        targetStage: PatchPumpLifecycleStage.infusing,
        mode: PatchPumpFrameMode.encrypted,
      );

  static const _endWearKeepStateMessage = '停止运行指令失败，保持当前连接与佩戴状态，可重试。';

  Future<PatchPumpOperationResult<void>> endWear({
    bool disconnectAfter = false,
    Duration statusTimeout = const Duration(seconds: 15),
  }) async {
    final alreadyStopped =
        _stateMachine.stage == PatchPumpLifecycleStage.stopped;
    if (!alreadyStopped) {
      final unavailable = await _requireReady();
      if (unavailable != null) return unavailable;
      _endWearInProgress = true;
      try {
        try {
          await _repository.stopDevice();
        } on PatchPumpCommandException catch (error) {
          // 0x17 应答失败（含 3 次超时）不代表停机失败，成功只认后续 0x05。
          if (error.kind != PatchPumpCommandFailureKind.timeout &&
              error.kind != PatchPumpCommandFailureKind.deviceRejected) {
            rethrow;
          }
        }
        if (!_isEndWearStopped) {
          PatchPumpDeviceStatus? status;
          try {
            status = await _repository.queryDeviceStatus();
          } on PatchPumpCommandException {
            status = null;
          }
          if (status != null &&
              patchPumpEndWearSucceededFromDeviceStatus(
                status.deviceStatusCode,
              )) {
            _applyEndWearStopped(status);
          } else if (!_isEndWearStopped) {
            try {
              await _waitForStage(
                PatchPumpLifecycleStage.stopped,
                timeout: statusTimeout,
              );
            } on TimeoutException {
              return const PatchPumpOperationResult(
                code: PatchPumpOperationCode.timeout,
                message: _endWearKeepStateMessage,
              );
            }
          }
        }
        if (!_isEndWearStopped) {
          return const PatchPumpOperationResult(
            code: PatchPumpOperationCode.deviceRejected,
            message: _endWearKeepStateMessage,
          );
        }
        await _persistRuntime();
      } catch (error) {
        if (_isEndWearStopped) {
          await _persistRuntime();
        } else {
          return _endWearCommandFailure(error);
        }
      } finally {
        _endWearInProgress = false;
      }
    }
    if (disconnectAfter) {
      await disconnect();
    }
    return const PatchPumpOperationResult.success();
  }

  bool get _isEndWearStopped =>
      _stateMachine.stage == PatchPumpLifecycleStage.stopped ||
      patchPumpEndWearSucceededFromDeviceStatus(_snapshot.deviceStatusCode);

  PatchPumpOperationResult<void> _endWearCommandFailure(Object error) {
    if (error is PatchPumpCommandException &&
        (error.kind == PatchPumpCommandFailureKind.timeout ||
            error.message.contains('0x17'))) {
      return const PatchPumpOperationResult(
        code: PatchPumpOperationCode.timeout,
        message: _endWearKeepStateMessage,
      );
    }
    return _failure<void>(error);
  }

  void _applyEndWearStopped(PatchPumpDeviceStatus status) {
    _stateMachine.reconcileFromDeviceStatus(status.deviceStatusCode);
    _emit(
      _snapshot.copyWith(
        lifecycleStage: _stateMachine.stage,
        deviceStatusCode: status.deviceStatusCode,
        infusionRunning: false,
        filled: status.filled,
        clearActiveBolus: true,
        clearActiveTempBasal: true,
        clearActivePause: true,
      ),
    );
  }

  Future<PatchPumpOperationResult<PatchPumpBasalDecodeResult>>
      queryBasalProfile() => _queryBasalProfile(mode: PatchPumpFrameMode.plain);

  Future<PatchPumpOperationResult<PatchPumpBasalDecodeResult>>
      queryBasalProfileEncrypted() =>
          _queryBasalProfile(mode: PatchPumpFrameMode.encrypted);

  Future<PatchPumpOperationResult<PatchPumpBasalDecodeResult>>
      _queryBasalProfile({
    required PatchPumpFrameMode mode,
  }) async {
    final unavailable = await _requireReady();
    if (unavailable != null) {
      return PatchPumpOperationResult(
        code: unavailable.code,
        message: unavailable.message,
      );
    }
    try {
      final profile = await _repository.queryBasalProfile(mode: mode);
      if (profile.isCompleteDay) {
        _emit(_snapshot.copyWith(appliedBasalProfile: profile.profile));
      }
      return PatchPumpOperationResult.success(profile);
    } catch (error) {
      return _failure<PatchPumpBasalDecodeResult>(error);
    }
  }

  Future<PatchPumpOperationResult<int>> queryDeviceTime() =>
      _queryDeviceTime(mode: PatchPumpFrameMode.plain);

  Future<PatchPumpOperationResult<int>> queryDeviceTimeEncrypted() =>
      _queryDeviceTime(mode: PatchPumpFrameMode.encrypted);

  Future<PatchPumpOperationResult<int>> _queryDeviceTime({
    required PatchPumpFrameMode mode,
  }) async {
    final unavailable = await _requireReady();
    if (unavailable != null) {
      return PatchPumpOperationResult(
        code: unavailable.code,
        message: unavailable.message,
      );
    }
    try {
      final ts = await _repository.queryDeviceTime(mode: mode);
      return PatchPumpOperationResult.success(ts);
    } catch (error) {
      return _failure<int>(error);
    }
  }

  Future<PatchPumpOperationResult<PatchPumpDeviceRefreshData>>
      refreshDeviceStatus() =>
          _refreshDeviceStatus(mode: PatchPumpFrameMode.plain);

  Future<PatchPumpOperationResult<PatchPumpDeviceRefreshData>>
      refreshDeviceStatusEncrypted() =>
          _refreshDeviceStatus(mode: PatchPumpFrameMode.encrypted);

  Future<PatchPumpOperationResult<PatchPumpDeviceRefreshData>>
      _refreshDeviceStatus({
    required PatchPumpFrameMode mode,
  }) async {
    final unavailable = await _requireReady();
    if (unavailable != null) {
      return PatchPumpOperationResult(
        code: unavailable.code,
        message: unavailable.message,
      );
    }
    try {
      final data = await _repository.refreshDeviceStatus(mode: mode);
      final statusCode = data.deviceStatusCode;
      final applyStatus = statusCode == null ||
          _runtimePolicy.shouldApplyStoppedDeviceStatus(
            statusCode: statusCode,
            hasCriticalAlarm: _hasCriticalAlarm,
            endWearInProgress: _endWearInProgress,
          );
      _emit(
        _snapshot.copyWith(
          batteryPercent: data.batteryPercent ?? _snapshot.batteryPercent,
          deviceStatusCode: applyStatus
              ? (statusCode ?? _snapshot.deviceStatusCode)
              : _snapshot.deviceStatusCode,
          filled: data.filled ?? _snapshot.filled,
          totalInfusedX100: data.totalInfusedX100 ?? _snapshot.totalInfusedX100,
          reservoirX100: data.reservoirX100,
          reservoirUnknown: data.reservoirUnknown,
          infusionRunning: data.infusionRunning ?? _snapshot.infusionRunning,
        ),
      );
      return PatchPumpOperationResult.success(data);
    } catch (error) {
      return _failure<PatchPumpDeviceRefreshData>(error);
    }
  }

  Future<PatchPumpOperationResult<List<PumpAlertData>>>
      queryDeviceEventHistory({
    required DateTime start,
    required DateTime end,
  }) =>
          _queryDeviceEventHistory(
            start: start,
            end: end,
            mode: PatchPumpFrameMode.plain,
          );

  Future<PatchPumpOperationResult<List<PumpAlertData>>>
      queryDeviceEventHistoryEncrypted({
    required DateTime start,
    required DateTime end,
  }) =>
          _queryDeviceEventHistory(
            start: start,
            end: end,
            mode: PatchPumpFrameMode.encrypted,
          );

  Future<PatchPumpOperationResult<List<PumpAlertData>>>
      _queryDeviceEventHistory({
    required DateTime start,
    required DateTime end,
    required PatchPumpFrameMode mode,
  }) async {
    final sn = _snapshot.sn.trim();
    final window = _visibleHistoryWindow(start: start, end: end);
    final local = await _loadAllLocalAlerts(sn);
    final unavailable = await _requireReady();
    if (unavailable != null) {
      return PatchPumpOperationResult(
        code: unavailable.code,
        message: unavailable.message,
        data: local,
      );
    }
    try {
      final synced = await _repository.syncDeviceEventHistory(
        pumpSn: sn,
        start: window.start,
        end: window.end,
        mode: mode,
      );
      return PatchPumpOperationResult.success(_alertDataFromMaps(sn, synced));
    } catch (error) {
      final failed = _failure<List<PumpAlertData>>(error);
      return PatchPumpOperationResult(
        code: failed.code,
        message: failed.message,
        data: local,
      );
    }
  }

  /// 仅读本机 SQLite 报警，不访问泵。
  Future<List<PumpAlertData>> loadLocalDeviceEventHistory({
    DateTime? start,
    DateTime? end,
    bool clipToVisibleWindow = true,
  }) async {
    final sn = _snapshot.sn.trim();
    if (!clipToVisibleWindow) {
      return _loadAllLocalAlerts(sn);
    }
    final now = _clock();
    final window = _visibleHistoryWindow(
      start: start ?? _snapshot.boundAt ?? now,
      end: end ?? now,
    );
    return _loadLocalAlerts(sn: sn, start: window.start, end: window.end);
  }

  Future<PatchPumpOperationResult<PatchPumpLocalInfusionRecords>>
      queryInfusionHistory({
    required DateTime start,
    required DateTime end,
  }) =>
          _queryInfusionHistory(
            start: start,
            end: end,
            mode: PatchPumpFrameMode.plain,
          );

  Future<PatchPumpOperationResult<PatchPumpLocalInfusionRecords>>
      queryInfusionHistoryEncrypted({
    required DateTime start,
    required DateTime end,
  }) =>
          _queryInfusionHistory(
            start: start,
            end: end,
            mode: PatchPumpFrameMode.encrypted,
          );

  Future<PatchPumpOperationResult<PatchPumpLocalInfusionRecords>>
      _queryInfusionHistory({
    required DateTime start,
    required DateTime end,
    required PatchPumpFrameMode mode,
  }) async {
    final unavailable = await _requireReady();
    if (unavailable != null) {
      return PatchPumpOperationResult(
        code: unavailable.code,
        message: unavailable.message,
      );
    }
    try {
      final sn = _snapshot.sn.trim();
      final window = _visibleHistoryWindow(start: start, end: end);
      await _repository.syncInfusionHistory(
        pumpSn: sn,
        start: window.start,
        end: window.end,
        mode: mode,
      );
      final records = await _loadLocalInfusionRecords(
        sn: sn,
        start: window.start,
        end: window.end,
      );
      unawaited(_reloadTodayBolusCache());
      return PatchPumpOperationResult.success(records);
    } catch (error) {
      return _failure<PatchPumpLocalInfusionRecords>(error);
    }
  }

  Future<PatchPumpOperationResult<void>> _setInfusionRunning(
    bool enabled, {
    required PatchPumpLifecycleStage targetStage,
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) async {
    final unavailable = await _requireReady();
    if (unavailable != null) return unavailable;
    if (_criticalAlarmBlocksControl) return _criticalAlarmFailure();
    if (enabled) {
      if (_stateMachine.stage != PatchPumpLifecycleStage.inserted &&
          _stateMachine.stage != PatchPumpLifecycleStage.paused) {
        return _invalidStage('当前状态不能启动或恢复输注');
      }
      if (_snapshot.appliedBasalProfile == null) {
        return _invalidStage('启动输注前必须先成功下发基础率');
      }
    } else if (_stateMachine.stage != PatchPumpLifecycleStage.infusing &&
        _stateMachine.stage != PatchPumpLifecycleStage.paused) {
      return _invalidStage('当前状态不能停止输注');
    }
    try {
      await _repository.setInfusionEnabled(enabled, mode: mode);
      if (enabled) {
        _stateMachine.onInfusionStarted();
      } else {
        _stateMachine.onInfusionPaused();
      }
      _emit(
        _snapshot.copyWith(
          lifecycleStage: _stateMachine.stage,
          infusionRunning: enabled,
          clearActiveBolus: !enabled,
          clearActivePause: enabled,
        ),
      );
      await _persistRuntime();
      await _logOperation(
        enabled
            ? OperationLogAction.resumeInfusion
            : OperationLogAction.pauseInfusion,
      );
      return const PatchPumpOperationResult.success();
    } catch (error) {
      return _failure<void>(error);
    }
  }

  Future<PatchPumpOperationResult<void>> stopBuzzer() async {
    final unavailable = await _requireReady();
    if (unavailable != null) return unavailable;
    try {
      await _repository.stopBuzzer();
      return const PatchPumpOperationResult.success();
    } catch (error) {
      return _failure<void>(error);
    }
  }

  Future<PatchPumpOperationResult<void>> stopBuzzerEncrypted() async {
    final unavailable = await _requireReady();
    if (unavailable != null) return unavailable;
    try {
      await _repository.stopBuzzer(mode: PatchPumpFrameMode.encrypted);
      return const PatchPumpOperationResult.success();
    } catch (error) {
      return _failure<void>(error);
    }
  }

  void _onEvent(Map<String, dynamic> event) {
    if (_disposed) return;
    final type = event['type'] as String?;
    if (type == 'scanResult' || type == 'scanFailed' || type == 'scanStopped') {
      _scanController.add(Map<String, dynamic>.unmodifiable(event));
      return;
    }
    if (type == 'connectionState') {
      final state = event['state'] as String?;
      if (state == 'CONNECTING') {
        _emit(_snapshot.copyWith(
          connectionState: PatchPumpConnectionState.connecting,
        ));
      } else if (state == 'CONNECTED') {
        _emit(_snapshot.copyWith(
          connectionState: PatchPumpConnectionState.connected,
        ));
      } else if (state == 'DISCONNECTED') {
        _emit(
          _snapshot.copyWith(
            connectionState: PatchPumpConnectionState.disconnected,
          ),
        );
        onTransportDisconnected?.call('${event['reason'] ?? ''}');
      }
      return;
    }
    if (type == 'sessionReady') {
      _emit(
        _snapshot.copyWith(connectionState: PatchPumpConnectionState.ready),
      );
      onSessionReadyForReconnect?.call();
      unawaited(bootstrapAfterConnected());
      return;
    }
    if (type == 'error') {
      onNativeErrorForReconnect?.call();
      return;
    }
    if (type != 'frame') return;
    _applyFrame(event);
  }

  void _applyFrame(Map<String, dynamic> event) {
    var next = _snapshot;
    final previousInsertedAt = _snapshot.insertedAt;
    final frameType = event['frameType'] as String?;
    final battery = event['batteryPercent'];
    final total = event['totalInfusedX100'];
    if (battery is int) next = next.copyWith(batteryPercent: battery);
    if (event['reservoirUnknown'] == true) {
      next = next.copyWith(reservoirUnknown: true);
    } else if (event['reservoirX100'] is int) {
      next = next.copyWith(reservoirX100: event['reservoirX100'] as int);
    }
    if (total is int) next = next.copyWith(totalInfusedX100: total);
    if (event['filled'] is bool) {
      next = next.copyWith(filled: event['filled'] as bool);
    }
    if (event['infusionRunning'] is bool) {
      next = next.copyWith(infusionRunning: event['infusionRunning'] as bool);
    }
    if (event['personalEdition'] is bool) {
      next = next.copyWith(personalEdition: event['personalEdition'] as bool);
    }

    try {
      if (event['filled'] == true) {
        _markFillCompletedIfWaiting();
      }
      if (frameType == 'deviceEvent') {
        final code = event['eventCode'] as int?;
        if (code != null) {
          final raised = event['eventRaised'] as bool? ?? true;
          _alarmCoordinator.handleEvent(
            code: code,
            name: event['eventName'] as String? ?? 'unknown',
            occurredAt: _clock(),
            raised: raised,
          );
          final sn = _snapshot.sn.trim();
          if (sn.isNotEmpty) {
            unawaited(
              PumpRecordRepository.instance.saveAlertRecords(
                pumpSn: sn,
                records: [
                  PatchPumpRecordMapper.alertFromLiveEvent(
                    eventCode: code,
                    raised: raised,
                    occurredAt: _clock(),
                  ),
                ],
                needUpload: false,
              ),
            );
          }
          if (raised &&
              code == PatchPumpProtocolConstants.eventReservoirLowWarning) {
            // Advisory only; filled state still comes from device status.
          }
          next = next.copyWith(
            activeAlarms: _alarmCoordinator.activeAlarms,
          );
        }
      } else if (frameType == 'primeStatus') {
        final status = event['statusCode'] as int?;
        if (status == PatchPumpProtocolConstants.processStatusStarted) {
          _stateMachine.onPrimeStarted();
        }
        if (status == PatchPumpProtocolConstants.processStatusFinished) {
          _stateMachine.onPrimeFinished();
        }
      } else if (frameType == 'insertStatus') {
        final status = event['statusCode'] as int?;
        if (status == PatchPumpProtocolConstants.processStatusStarted) {
          _stateMachine.onInsertStarted();
        }
        if (status == PatchPumpProtocolConstants.processStatusFinished) {
          _stateMachine.onInsertFinished();
        }
      } else if (frameType == 'bolusStatus') {
        final progress = event['progressPercent'] as int?;
        if (progress != null &&
            PatchPumpProtocolConstants.isInfusionProgressComplete(progress)) {
          next = next.copyWith(clearActiveBolus: true);
          _scheduleTherapyTimer();
        }
      } else if (frameType == 'tempBasalStatus') {
        final progress = event['progressPercent'] as int?;
        if (progress != null &&
            PatchPumpProtocolConstants.isInfusionProgressComplete(progress)) {
          unawaited(_restoreExpiredTempBasal());
        }
      } else if (frameType == 'deviceStatus' || frameType == 'deviceInfo') {
        if (frameType == 'deviceInfo') {
          _syncTelemetryAlarmsFromDeviceInfo(event);
        }
        final stopCode = event['stopReasonEventCode'] as int?;
        if (stopCode != null && stopCode != 0) {
          _alarmCoordinator.handleEvent(
            code: stopCode,
            name: event['stopReasonEventName'] as String? ??
                PatchPumpProtocolConstants.eventName(stopCode),
          );
        }
        next = next.copyWith(
          activeAlarms: _alarmCoordinator.activeAlarms,
          lastUpdatedAt: _clock(),
        );
        final running = event['infusionRunning'] as bool?;
        if (running == true) {
          _stateMachine.restore(PatchPumpLifecycleStage.infusing);
        } else if (event['deviceStatusCode'] ==
            PatchPumpProtocolConstants.deviceStatusInfusionPaused) {
          _stateMachine.restore(PatchPumpLifecycleStage.paused);
        }
      }
    } on StateError {
      _stateMachine.restore(PatchPumpLifecycleStage.reconciliationRequired);
    }
    if (event['deviceStatusCode'] is int) {
      final statusCode = event['deviceStatusCode'] as int;
      if (_shouldApplyDeviceStatusCode(event, statusCode)) {
        _stateMachine.reconcileFromDeviceStatus(statusCode);
        next = next.copyWith(
          deviceStatusCode: statusCode,
          lifecycleStage: _stateMachine.stage,
        );
      }
    }
    if (_runtimePolicy.shouldForceLifecycleStop(
      hasCriticalAlarm: _hasCriticalAlarm,
    )) {
      // 正式流程：0x8001～0x8005 表示设备已失去继续治疗能力。无论告警来自
      // 0x20 实时事件、0x05 停止原因，还是 0x08 耗尽遥测，本地状态
      // 都立即收敛到 07，防止暂停计时到期后尝试自动恢复输注。
      _stateMachine.onStopped();
      _cancelTherapyTimer();
      next = next.copyWith(
        lifecycleStage: PatchPumpLifecycleStage.stopped,
        deviceStatusCode: PatchPumpProtocolConstants.deviceStatusStopped,
        infusionRunning: false,
        clearActiveBolus: true,
        clearActiveTempBasal: true,
        clearActivePause: true,
      );
    }
    next = next.copyWith(lifecycleStage: _stateMachine.stage);
    if (!_pendingNewBindPeriod) {
      next = _withInsertedAt(next);
    }
    final capturedInsert =
        previousInsertedAt == null && next.insertedAt != null;
    _emit(next);
    if (capturedInsert) {
      unawaited(_persistInsertedAtIfNeeded(next.insertedAt));
    }
    unawaited(_persistRuntime());
    _scheduleFillWatch();
  }

  void _syncTelemetryAlarmsFromDeviceInfo(Map<String, dynamic> event) {
    final reservoirUnknown = event['reservoirUnknown'] == true;
    final reported =
        event['eventCode'] as int? ?? event['stopReasonEventCode'] as int?;
    final indicated = patchPumpTelemetryAlarmCodes(
      batteryPercent: event['batteryPercent'] as int?,
      reservoirX100: reservoirUnknown ? null : event['reservoirX100'] as int?,
      reservoirUnknown: reservoirUnknown,
      reportedEventCode: reported,
    );
    _alarmCoordinator.syncTelemetryAlarms(
      indicatedCodes: indicated,
      managedCodes: patchPumpTelemetryManagedAlarmCodes,
      occurredAt: _clock(),
    );
  }

  bool get _waitingForFill =>
      _stateMachine.stage == PatchPumpLifecycleStage.awaitingFill ||
      _stateMachine.stage == PatchPumpLifecycleStage.initializing;

  void _markFillCompletedIfWaiting() {
    if (!_waitingForFill) return;
    _stateMachine.onFillCompleted();
  }

  void _cancelFillWatch() {
    _fillWatchTimer?.cancel();
    _fillWatchTimer = null;
  }

  void _scheduleFillWatch() {
    if (_disposed || !_waitingForFill) {
      _cancelFillWatch();
      return;
    }
    if (_fillWatchTimer != null) return;
    if (!_snapshot.isReady) return;
    _fillWatchTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => unawaited(_pollFillStatus()),
    );
  }

  void _cancelTherapyTimer() {
    _therapyTimer?.cancel();
    _therapyTimer = null;
  }

  void _scheduleTherapyTimer() {
    _cancelTherapyTimer();
    if (_disposed) return;
    final now = _clock();
    DateTime? next;
    final bolus = _snapshot.activeBolus;
    if (bolus != null && bolus.isActiveAt(now)) {
      next = bolus.endsAt;
    } else if (bolus != null && !bolus.isActiveAt(now)) {
      _emit(_snapshot.copyWith(clearActiveBolus: true));
      unawaited(_persistRuntime());
    }
    final temp = _snapshot.activeTempBasal;
    if (temp != null && temp.isActiveAt(now)) {
      if (next == null || temp.endsAt.isBefore(next)) {
        next = temp.endsAt;
      }
    } else if (temp != null && !temp.isActiveAt(now)) {
      unawaited(_restoreExpiredTempBasal());
      return;
    }
    final pause = _snapshot.activePause;
    if (pause != null && pause.isActiveAt(now)) {
      if (next == null || pause.resumeAt.isBefore(next)) {
        next = pause.resumeAt;
      }
    } else if (pause != null && !pause.isActiveAt(now)) {
      unawaited(_resumeExpiredPause());
      return;
    }
    if (next == null) return;
    var delay = next.difference(now);
    if (delay.isNegative) delay = Duration.zero;
    _therapyTimer = Timer(delay, () => unawaited(_onTherapyTimer()));
  }

  Future<void> _onTherapyTimer() async {
    if (_disposed) return;
    final now = _clock();
    if (_snapshot.activeBolus != null &&
        !_snapshot.activeBolus!.isActiveAt(now)) {
      _emit(_snapshot.copyWith(clearActiveBolus: true));
      await _persistRuntime();
    }
    if (_snapshot.activeTempBasal != null &&
        !_snapshot.activeTempBasal!.isActiveAt(now)) {
      await _restoreExpiredTempBasal();
      return;
    }
    if (_snapshot.activePause != null &&
        !_snapshot.activePause!.isActiveAt(now)) {
      await _resumeExpiredPause();
      return;
    }
    _scheduleTherapyTimer();
  }

  Future<void> _reconcileTimedTherapy() async {
    if (_disposed) return;
    final now = _clock();
    if (_snapshot.activeBolus != null &&
        !_snapshot.activeBolus!.isActiveAt(now)) {
      _emit(_snapshot.copyWith(clearActiveBolus: true));
    }
    if (_snapshot.activeTempBasal != null &&
        !_snapshot.activeTempBasal!.isActiveAt(now)) {
      await _restoreExpiredTempBasal();
      return;
    }
    if (_snapshot.activePause != null &&
        !_snapshot.activePause!.isActiveAt(now)) {
      await _resumeExpiredPause();
      return;
    }
    _scheduleTherapyTimer();
    await _persistRuntime();
  }

  Future<void> _restoreExpiredTempBasal() async {
    final active = _snapshot.activeTempBasal;
    if (active == null) return;
    if (!_snapshot.isReady) {
      _scheduleTherapyTimer();
      return;
    }
    try {
      await _repository.applyBasalProfile(active.standardProfile);
      _emit(
        _snapshot.copyWith(
          appliedBasalProfile: active.standardProfile,
          clearActiveTempBasal: true,
        ),
      );
      await _persistRuntime();
    } on Object {
      _scheduleTherapyTimer();
      return;
    }
    _scheduleTherapyTimer();
  }

  Future<void> _resumeExpiredPause() async {
    if (_snapshot.activePause == null) return;
    if (_stateMachine.stage != PatchPumpLifecycleStage.paused) {
      _emit(_snapshot.copyWith(clearActivePause: true));
      await _persistRuntime();
      _scheduleTherapyTimer();
      return;
    }
    if (!_snapshot.isReady) {
      _scheduleTherapyTimer();
      return;
    }
    final result = await resumeInfusion();
    if (!result.isSuccess) {
      _scheduleTherapyTimer();
    }
  }

  PatchPumpBasalProfile _buildTempBasalProfile({
    required PatchPumpBasalProfile standard,
    required PatchPumpTempBasalKind kind,
    required int percentDelta,
    required int rateX100,
  }) {
    return PatchPumpBasalProfile(
      standard.segments.map((segment) {
        final nextRate = kind == PatchPumpTempBasalKind.percent
            ? (segment.rateX100 * (100 + percentDelta) / 100).round()
            : rateX100;
        return PatchPumpBasalSegment(
          sequence: segment.sequence,
          startSecond: segment.startSecond,
          endSecond: segment.endSecond,
          rateX100: nextRate.clamp(0, 0xffff),
        );
      }),
    );
  }

  int _resolveTempBasalRateX100({
    required PatchPumpTempBasalKind kind,
    required int percentDelta,
    required int rateX100,
    required PatchPumpBasalProfile standard,
    required DateTime at,
  }) {
    if (kind == PatchPumpTempBasalKind.absolute) return rateX100;
    final midnight = DateTime(at.year, at.month, at.day);
    final second = at.difference(midnight).inSeconds;
    final baseline = _rateAtSecond(standard, second);
    return (baseline * (100 + percentDelta) / 100).round().clamp(0, 0xffff);
  }

  int _rateAtSecond(PatchPumpBasalProfile profile, int second) {
    for (final segment in profile.segments) {
      if (second >= segment.startSecond && second < segment.endSecond) {
        return segment.rateX100;
      }
    }
    if (profile.segments.isEmpty) return 0;
    return profile.segments.last.rateX100;
  }

  int _bolusInfusionFlag(PatchPumpBolusMode mode) => switch (mode) {
        PatchPumpBolusMode.regular =>
          PatchPumpProtocolConstants.infusionFlagBolusRegular,
        PatchPumpBolusMode.square =>
          PatchPumpProtocolConstants.infusionFlagBolusSquare,
        PatchPumpBolusMode.dual =>
          PatchPumpProtocolConstants.infusionFlagBolusDual,
      };

  Future<void> _pollFillStatus() async {
    if (_disposed || !_waitingForFill) return;
    try {
      final filled = await _repository.queryFillStatus();
      if (!filled || !_waitingForFill) return;
      var next = _snapshot.copyWith(
        filled: true,
        lifecycleStage: _stateMachine.stage,
      );
      try {
        final reading = await _repository.queryReservoir();
        next = next.copyWith(
          reservoirX100: reading.amountX100,
          reservoirUnknown: reading.unknown,
        );
      } on Object {
        // 灌药状态已确认时，药量读取失败不阻断「已灌药」展示。
      }
      _markFillCompletedIfWaiting();
      _emit(next.copyWith(lifecycleStage: _stateMachine.stage));
      await _persistRuntime();
      _cancelFillWatch();
    } on Object {
      // 轮询失败时继续等待 0x20/0x08 完成注药事件。
    }
  }

  Future<PatchPumpOperationResult<void>?> _requireReady() async {
    if (_snapshot.isReady && await _transport.isSessionReady()) return null;
    return const PatchPumpOperationResult(
      code: PatchPumpOperationCode.notConnected,
      message: '贴敷泵未连接，当前操作不能下发',
    );
  }

  PatchPumpOperationResult<void>? _therapyUnavailable() {
    if (_snapshot.canSendTherapy) return null;
    return PatchPumpOperationResult(
      code: _snapshot.isReady
          ? PatchPumpOperationCode.invalidState
          : PatchPumpOperationCode.notConnected,
      message: _snapshot.therapyTemplateOnlyReason,
    );
  }

  PatchPumpOperationResult<T>? _validationFailure<T>(
    PatchPumpValidationResult validation,
    Set<String> confirmedWarningCodes,
  ) {
    if (validation.hasBlockers) {
      return PatchPumpOperationResult<T>(
        code: PatchPumpOperationCode.invalidInput,
        message: validation.issues
            .where((issue) =>
                issue.severity == PatchPumpValidationSeverity.blocking)
            .map((issue) => issue.message)
            .join('；'),
        validation: validation,
      );
    }
    if (!validation.warningsConfirmed(confirmedWarningCodes)) {
      return PatchPumpOperationResult<T>(
        code: PatchPumpOperationCode.confirmationRequired,
        message: validation.warnings.map((issue) => issue.message).join('；'),
        validation: validation,
      );
    }
    return null;
  }

  PatchPumpOperationResult<T> _failure<T>(Object error) {
    if (error is PatchPumpCommandException) {
      final code = switch (error.kind) {
        PatchPumpCommandFailureKind.notReady =>
          PatchPumpOperationCode.notConnected,
        PatchPumpCommandFailureKind.timeout => PatchPumpOperationCode.timeout,
        PatchPumpCommandFailureKind.deviceRejected =>
          PatchPumpOperationCode.deviceRejected,
        PatchPumpCommandFailureKind.encryptionUnsupported =>
          PatchPumpOperationCode.missingConfiguration,
        _ => PatchPumpOperationCode.transportError,
      };
      return PatchPumpOperationResult(code: code, message: error.message);
    }
    if (error is TimeoutException) {
      return PatchPumpOperationResult(
        code: PatchPumpOperationCode.timeout,
        message: error.message ?? '等待设备状态超时',
      );
    }
    return PatchPumpOperationResult(
      code: PatchPumpOperationCode.transportError,
      message: error.toString(),
    );
  }

  PatchPumpOperationResult<void> _invalidStage(String message) =>
      PatchPumpOperationResult(
        code: PatchPumpOperationCode.invalidState,
        message: message,
      );

  PatchPumpOperationResult<void> _criticalAlarmFailure() =>
      const PatchPumpOperationResult(
        code: PatchPumpOperationCode.invalidState,
        message: '存在紧急设备告警，除消音外禁止继续控制',
      );

  bool get _hasCriticalAlarm => _alarmCoordinator.activeAlarms.any(
        (alarm) => alarm.severity == PatchPumpAlarmSeverity.critical,
      );

  bool get _criticalAlarmBlocksControl =>
      _runtimePolicy.shouldBlockControl(hasCriticalAlarm: _hasCriticalAlarm);

  bool _shouldApplyDeviceStatusCode(
      Map<String, dynamic> event, int statusCode) {
    return _runtimePolicy.shouldApplyStoppedDeviceStatus(
      statusCode: statusCode,
      stopReasonEventCode: _frameEventCode(event),
      batteryPercent: event['batteryPercent'] as int?,
      reservoirX100: event['reservoirX100'] as int?,
      reservoirUnknown: event['reservoirUnknown'] == true,
      hasCriticalAlarm: _hasCriticalAlarm,
      endWearInProgress: _endWearInProgress,
    );
  }

  int? _frameEventCode(Map<String, dynamic> event) {
    final stop = event['stopReasonEventCode'] as int?;
    if (stop != null && stop != 0) return stop;
    final code = event['eventCode'] as int?;
    if (code != null && code != 0) return code;
    return null;
  }

  Future<void> _waitForStage(
    PatchPumpLifecycleStage expected, {
    required Duration timeout,
  }) async {
    if (_stateMachine.stage == expected) return;
    await snapshots
        .firstWhere((value) => value.lifecycleStage == expected)
        .timeout(timeout);
  }

  void _emit(PatchPumpSnapshot snapshot) {
    _snapshot = snapshot.copyWith(lastUpdatedAt: _clock());
    if (!_snapshotController.isClosed) _snapshotController.add(_snapshot);
  }

  PatchPumpBolusRecord? get _currentLastBolus =>
      _snapshot.lastBolus ?? _persisted?.lastBolus;

  Future<void> _reloadTodayBolusCache() async {
    final sn = _snapshot.sn.trim();
    if (sn.isEmpty) {
      _cachedTodayBolusRecords = [];
      return;
    }
    _cachedTodayBolusRecords = await DBUtil().getPumpBolus(sn);
  }

  Future<void> _syncHistorySinceBind({
    required PatchPumpFrameMode mode,
  }) async {
    final sn = _snapshot.sn.trim();
    final boundAt = _snapshot.boundAt ?? _persisted?.boundAt;
    if (sn.isEmpty || boundAt == null) return;
    final end = _clock();
    if (boundAt.isAfter(end)) return;
    try {
      await _repository.syncInfusionHistory(
        pumpSn: sn,
        start: boundAt,
        end: end,
        mode: mode,
      );
      await _repository.syncDeviceEventHistory(
        pumpSn: sn,
        start: boundAt,
        end: end,
        mode: mode,
      );
      await _reloadTodayBolusCache();
    } on Object {
      // 后台同步失败不阻断连接流程。
    }
  }

  Future<List<PumpAlertData>> _loadLocalAlerts({
    required String sn,
    required DateTime start,
    required DateTime end,
  }) async {
    final rows = await _loadAllLocalAlerts(sn);
    return List<PumpAlertData>.unmodifiable(
      rows.where((row) => _isRecordTimeInWindow(row.alertTime, start, end)),
    );
  }

  Future<List<PumpAlertData>> _loadAllLocalAlerts(String sn) async {
    if (sn.isEmpty) return const [];
    final rows = List<PumpAlertData>.from(await DBUtil().getPumpAlert(sn));
    rows.sort((a, b) {
      return PumpDateUtils.parseRecordEpochMs(b.alertTime).compareTo(
        PumpDateUtils.parseRecordEpochMs(a.alertTime),
      );
    });
    return rows;
  }

  List<PumpAlertData> _alertDataFromMaps(
    String sn,
    List<Map<String, dynamic>> maps,
  ) {
    final rows = <PumpAlertData>[];
    for (final raw in maps) {
      final alertType = raw['alertType'] is int
          ? raw['alertType'] as int
          : int.tryParse('${raw['alertType']}') ?? 0;
      final alertTime = '${raw['alertTime'] ?? ''}';
      if (alertType <= 0 || alertTime.isEmpty) continue;
      rows.add(
        PumpAlertData(
          pumpSN: sn,
          alertTime: alertTime,
          alertType: alertType,
          alarmStatus: raw['alarmStatus'] as int? ?? 1,
          needUpload: false,
        ),
      );
    }
    return rows;
  }

  Future<PatchPumpLocalInfusionRecords> _loadLocalInfusionRecords({
    required String sn,
    required DateTime start,
    required DateTime end,
  }) async {
    if (sn.isEmpty) {
      return const PatchPumpLocalInfusionRecords(
        basalRecords: [],
        bolusRecords: [],
      );
    }
    final basalRows = await DBUtil().getPumpBasal(sn);
    final bolusRows = await DBUtil().getPumpBolus(sn);
    return PatchPumpLocalInfusionRecords(
      basalRecords: basalRows
          .where(
            (row) =>
                _isRecordTimeInWindow(row.startTime, start, end) ||
                _isRecordTimeInWindow(row.endTime, start, end),
          )
          .toList(growable: false),
      bolusRecords: bolusRows
          .where((row) => _isRecordTimeInWindow(row.measureTime, start, end))
          .toList(growable: false),
    );
  }

  bool _isRecordTimeInWindow(String timeText, DateTime start, DateTime end) {
    final ms = PumpDateUtils.parseRecordEpochMs(timeText);
    if (ms <= 0) return false;
    final time = DateTime.fromMillisecondsSinceEpoch(ms);
    return _isTimestampInWindow(time, start, end);
  }

  Future<void> _persistRuntime() async {
    final sn = _snapshot.sn.trim();
    if (sn.isEmpty ||
        _stateMachine.stage == PatchPumpLifecycleStage.disconnected) {
      return;
    }
    _persisted = PatchPumpPersistedState(
      stage: _stateMachine.stage,
      mac: _snapshot.mac,
      appliedBasalProfile: _snapshot.appliedBasalProfile,
      basalPreset: _snapshot.basalPreset,
      lastBolus: _currentLastBolus,
      activeBolus: _snapshot.activeBolus,
      activeTempBasal: _snapshot.activeTempBasal,
      activePause: _snapshot.activePause,
      safetyPolicy: _safetyPolicy,
      boundAt: _snapshot.boundAt,
      insertedAt: _snapshot.insertedAt,
    );
    await _localStore.save(sn, _persisted!);
    final mac = _snapshot.mac.trim().toUpperCase();
    if (sn.isNotEmpty) {
      await _localStore.saveLastIdentity(
        PatchPumpBoundIdentity(sn: sn, mac: mac),
      );
    }
  }

  ({DateTime start, DateTime end}) _visibleHistoryWindow({
    required DateTime start,
    required DateTime end,
  }) {
    final now = _clock();
    var from = start;
    var to = end.isAfter(now) ? now : end;
    final boundAt = _snapshot.boundAt;
    if (boundAt != null && boundAt.isAfter(from)) {
      from = boundAt;
    }
    if (from.isAfter(to)) {
      from = to;
    }
    return (start: from, end: to);
  }

  bool _isTimestampInWindow(DateTime time, DateTime start, DateTime end) {
    return !time.isBefore(start) && !time.isAfter(end);
  }

  /// 用户再次走绑定流程时，丢弃上一期绑定数据并重记绑定时刻（单次清库）。
  Future<void> _startNewBindPeriod() async {
    final sn = _snapshot.sn.trim();
    await _clearBindRecords(sn);
    final boundAt = _clock();
    _emit(
      _snapshot.copyWith(
        boundAt: boundAt,
        clearInsertedAt: true,
        clearLastBolus: true,
        activeAlarms: const <PatchPumpAlarm>[],
      ),
    );
    if (sn.isNotEmpty) {
      await PumpBindTimeHelper.saveBindTimeOnNewBind(
        sn,
        epochMs: boundAt.millisecondsSinceEpoch,
      );
    }
    await _persistRuntime();
  }

  Future<void> _clearBindRecords(String sn) async {
    _cachedTodayBolusRecords = [];
    _persisted = null;
    _alarmCoordinator.clear();
    if (sn.isEmpty) return;
    await _localStore.clear(sn);
    await PumpBindTimeHelper.clearLocalPumpHistory(sn);
    await PumpBindTimeHelper.clearBindTimeMs(sn);
    await DBUtil().deletePatchPumpInsertedAt(sn);
  }

  Future<void> _ensureBoundAt() async {
    var boundAt = _snapshot.boundAt ?? _persisted?.boundAt;
    final isNewBind = boundAt == null;
    boundAt ??= _clock();
    if (_snapshot.boundAt != boundAt) {
      _emit(_snapshot.copyWith(boundAt: boundAt));
    }
    final sn = _snapshot.sn.trim();
    if (sn.isEmpty) return;
    if (isNewBind) {
      await PumpBindTimeHelper.prepareLocalHistoryForBindSession(
        sn,
        newBindEpochMs: boundAt.millisecondsSinceEpoch,
      );
      await PumpBindTimeHelper.saveBindTimeOnNewBind(
        sn,
        epochMs: boundAt.millisecondsSinceEpoch,
      );
      return;
    }
    final existing = await PumpBindTimeHelper.resolveBindTimeMs(sn);
    if (existing <= 0) {
      await PumpBindTimeHelper.saveBindTimeOnNewBind(
        sn,
        epochMs: boundAt.millisecondsSinceEpoch,
      );
    }
  }

  Future<DateTime?> _resolveInsertedAt(String sn) async {
    if (sn.trim().isEmpty) {
      return _snapshot.insertedAt ?? _persisted?.insertedAt;
    }
    final fromDb = await DBUtil().getPatchPumpInsertedAt(sn);
    return fromDb ?? _snapshot.insertedAt ?? _persisted?.insertedAt;
  }

  PatchPumpSnapshot _withInsertedAt(PatchPumpSnapshot snapshot) {
    if (snapshot.insertedAt != null) return snapshot;
    if (!snapshot.lifecycleStage.capturesInsertedAt) return snapshot;
    return snapshot.copyWith(insertedAt: _clock());
  }

  Future<void> _persistInsertedAtIfNeeded(DateTime? insertedAt) async {
    final sn = _snapshot.sn.trim();
    if (sn.isEmpty || insertedAt == null) return;
    await DBUtil().savePatchPumpInsertedAtIfAbsent(sn, insertedAt);
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _cancelFillWatch();
    _cancelTherapyTimer();
    await _eventSubscription.cancel();
    await _commandRunner.dispose();
    await _alarmCoordinator.dispose();
    await _snapshotController.close();
    await _scanController.close();
  }
}
