import 'dart:async';

import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:ecare_health_flutter/pump/utouch/persistence/utouch_pump_record_repository.dart';

import 'package:ecare_health_flutter/pump/common/storage/pump_bind_time_helper.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';

import 'alarm/pump_alarm_coordinator.dart';
import 'alarm/pump_alarm_uploader.dart';
import 'compose/pump_basal_segment_record_persist.dart';
import 'model/pump_basal_segment_status.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_profile.dart';
import 'model/pump_basal_segment_history_record.dart';
import 'model/pump_basal_profile_set_result.dart';
import 'model/pump_current_basal_rate.dart';
import 'model/pump_basic_status.dart';
import 'model/pump_bolus_history_record.dart';
import 'model/pump_business_data.dart';
import 'model/pump_delivery_status.dart';
import 'model/pump_history_index_summary.dart';
import 'model/pump_history_stream_ack.dart';
import 'model/pump_infusion_control_result.dart';
import 'model/pump_absolute_temp_basal_status.dart';
import 'model/pump_parser_support_models.dart';
import 'model/pump_percent_temp_basal_status.dart';
import 'model/pump_settings_modification_history_record.dart';
import 'model/pump_wall_time.dart';
import 'protocol/pump_constants.dart';
import 'protocol/pump_business_parser.dart';
import 'protocol/pump_protocol_util.dart';
import 'storage/pump_alarm_status_store.dart';
import 'storage/pump_display_status.dart';
import 'storage/pump_foreground_gap_pull_cooldown.dart';
import 'storage/pump_history_index_store.dart';
import 'storage/utouch_pump_local_storage.dart';
import 'storage/pump_live_status_store.dart';
import 'storage/pump_runtime_pause_store.dart';
import 'storage/pump_runtime_temp_basal_store.dart';
import 'execution/pump_execution_uploader.dart';
import 'execution/pump_execution_record_builder.dart';
import 'upload/pump_preset_value_uploader.dart';
import 'status/pump_basal_segment_live_rate.dart';
import 'status/pump_status_uploader.dart';
import 'sync/pump_basal_segment_gap_detector.dart';
import 'sync/pump_history_index_incremental_sync.dart';
import 'sync/pump_infusion_pause_coordinator.dart';
import 'sync/pump_indexed_history_handler.dart';
import 'sync/pump_reconnect_sync_session.dart';
import 'sync/pump_sync_runner.dart';
import 'util/pump_temp_basal_window.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_byte_util.dart';

/// 联影泵 Flutter 侧业务编排：解析明文帧、驱动同步状态机、合成后落库。
class UtouchPumpService {
  UtouchPumpService._({
    UtouchPumpChannel? channel,
    PumpReconnectSyncSession? syncSession,
    UtouchPumpRecordRepository? repository,
  })  : _syncSession = syncSession ?? PumpReconnectSyncSession.instance,
        _repository = repository ?? UtouchPumpRecordRepository.instance,
        _syncRunner = PumpSyncRunner(
          channel: channel ?? UtouchPumpChannel.instance,
          syncSession: syncSession ?? PumpReconnectSyncSession.instance,
        ) {
    _syncRunner.onSyncFinished = _onSyncFinished;
    PumpHistoryIndexIncrementalSync.onBasalSegmentsPersisted =
        _onIncrementalBasalSegmentsPersisted;
    PumpInfusionPauseCoordinator.bind(
      syncRunner: _syncRunner,
      syncSession: _syncSession,
      channel: channel ?? UtouchPumpChannel.instance,
    );
  }

  static final UtouchPumpService instance = UtouchPumpService._();

  static const String _tag = 'UtouchPumpService';

  final PumpReconnectSyncSession _syncSession;
  final UtouchPumpRecordRepository _repository;
  final PumpSyncRunner _syncRunner;
  final PumpHistoryIndexIncrementalSync _incremental =
      PumpHistoryIndexIncrementalSync.instance;

  String _pumpSn = '';
  String _pumpMac = '';
  int _pumpClockEpochMs = -1;
  bool _sessionBootstrapped = false;
  /// 本轮重连已因空洞触发过一次全量历史拉取，避免反复全量。
  bool _reconnectGapFullPullDone = false;
  bool _foregroundGapCheckPending = false;
  Completer<PumpInfusionControlResult>? _infusionControlCompleter;
  /// 最近一次 0x02E3 请求方向：true=暂停，false=恢复。
  bool? _pendingInfusionControlPauseRequest;
  Completer<PumpPresetBolusConfig>? _presetBolusSetCompleter;
  Completer<PumpBasalProfileSetResult>? _basalProfileSetCompleter;
  Completer<PumpMaxLimits>? _maxLimitsCompleter;
  List<double>? _pendingBasalProfileSave;
  bool _resumeSyncAfterUserHostCommand = false;
  bool _ensurePipelineInFlight = false;
  Future<void>? _syncFinishedPipeline;
  Completer<void>? _basalSegmentQueryCompleter;

  PumpSyncRunner get syncRunner => _syncRunner;

  /// 全量同步或增量历史拉取进行中。
  bool get isPumpDataSyncing =>
      _syncRunner.isRunning || _incremental.isRunning;

  bool get isIncrementalSyncRunning => _incremental.isRunning;

  /// 用户主动下发主机指令前：增量同步中拒绝；全量同步则取消并清空原生指令队列。
  Future<bool> _prepareForUserHostCommand(String caller) async {
    if (_incremental.isRunning) {
      LogUtil().logW(
        tag: _tag,
        msg: '$caller blocked: incremental sync running',
      );
      return false;
    }
    if (_syncRunner.isRunning) {
      LogUtil().logI(
        tag: _tag,
        msg: '$caller: cancel active sync to prioritize host cmd',
      );
      _syncRunner.cancel();
    }
    await UtouchPumpChannel.instance.clearPendingHostCommands();
    _resumeSyncAfterUserHostCommand = true;
    return true;
  }

  /// 基础率/大剂量等用户指令结束后恢复定时同步并拉取最新泵数据。
  Future<void> _resumeSyncAfterUserHostCommandIfNeeded() async {
    if (!_resumeSyncAfterUserHostCommand) {
      return;
    }
    _resumeSyncAfterUserHostCommand = false;
    if (!await UtouchPumpChannel.instance.isSessionReady()) {
      return;
    }
    if (_incremental.isRunning) {
      return;
    }
    _syncRunner.bindPump(_pumpSn, _pumpMac);
    _syncRunner.startPeriodicSync();
    await _syncRunner.tryStartDataSync('afterUserHostCommand');
  }

  /// 7.3 下发 48 段基础率（0x0243）。
  Future<String?> basalProfileLimitExceededMessage(
    List<double> segmentsUnitsPerHour,
  ) async {
    if (segmentsUnitsPerHour.length < PumpBasalProfile.segmentCount) {
      return null;
    }
    final limits = await queryMaxLimits();
    if (limits == null) {
      return null;
    }
    return _basalProfileLimitExceededMessage(
      segmentsUnitsPerHour,
      limits.maxBasalUnitsPerHour,
    );
  }

  String? _basalProfileLimitExceededMessage(
    List<double> segmentsUnitsPerHour,
    double maxBasalUph,
  ) {
    final ranges = PumpProtocolUtil.findBasalProfileExceedingRanges(
      segmentsUnitsPerHour,
      maxBasalUph,
    );
    if (ranges.isEmpty) {
      return null;
    }
    return PumpProtocolUtil.formatBasalProfileLimitExceededMessage(
      maxBasalUph,
      ranges,
    );
  }

  /// 5.x 查询大剂量/基础率上限（0x0532）。
  Future<PumpMaxLimits?> queryMaxLimits({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final channel = UtouchPumpChannel.instance;
    if (!await channel.isSessionReady()) {
      return null;
    }
    if (!await _prepareForUserHostCommand('queryMaxLimits')) {
      return null;
    }
    try {
      if (_maxLimitsCompleter != null && !_maxLimitsCompleter!.isCompleted) {
        return null;
      }
      final completer = Completer<PumpMaxLimits>();
      _maxLimitsCompleter = completer;
      final sent = await channel.sendCommand(
        cmd: PumpConstants.cmdQueryMaxLimits,
      );
      if (!sent) {
        _maxLimitsCompleter = null;
        return null;
      }
      try {
        return await completer.future.timeout(timeout);
      } on TimeoutException {
        LogUtil().logW(tag: _tag, msg: 'queryMaxLimits timeout');
        return null;
      } finally {
        if (identical(_maxLimitsCompleter, completer)) {
          _maxLimitsCompleter = null;
        }
      }
    } finally {
      await _resumeSyncAfterUserHostCommandIfNeeded();
    }
  }

  /// 7.3 下发 48 段基础率（0x0243）。
  Future<PumpBasalProfileSetResult?> setBasalProfile(
    List<double> segmentsUnitsPerHour, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    if (segmentsUnitsPerHour.length < PumpBasalProfile.segmentCount) {
      return null;
    }
    final channel = UtouchPumpChannel.instance;
    if (!await channel.isSessionReady()) {
      return null;
    }
    if (!await _prepareForUserHostCommand('setBasalProfile')) {
      return null;
    }
    try {
      if (_basalProfileSetCompleter != null &&
          !_basalProfileSetCompleter!.isCompleted) {
        return null;
      }
      final completer = Completer<PumpBasalProfileSetResult>();
      _basalProfileSetCompleter = completer;
      _pendingBasalProfileSave = List<double>.from(segmentsUnitsPerHour);
      final payload = PumpProtocolUtil.buildBasalProfile48PayloadFromRates(
        segmentsUnitsPerHour,
      );
      final sent = await channel.sendCommand(
        cmd: PumpConstants.cmdSetBasalProfile48,
        payloadHex: PumpByteUtil.bytesToHexString(payload),
      );
      if (!sent) {
        _basalProfileSetCompleter = null;
        _pendingBasalProfileSave = null;
        return null;
      }
      try {
        return await completer.future.timeout(timeout);
      } on TimeoutException {
        LogUtil().logW(tag: _tag, msg: 'setBasalProfile timeout');
        return null;
      } finally {
        if (identical(_basalProfileSetCompleter, completer)) {
          _basalProfileSetCompleter = null;
        }
        if (!completer.isCompleted) {
          _pendingBasalProfileSave = null;
        }
      }
    } finally {
      await _resumeSyncAfterUserHostCommandIfNeeded();
    }
  }

  /// 7.4 下发预设大剂量（0x0253）。
  Future<PumpPresetBolusConfig?> setPresetBolus({
    required int setOptions,
    required List<PumpPresetBolusMeal> meals,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    if (meals.length != PumpProtocolUtil.presetBolusMealCount) {
      return null;
    }
    final channel = UtouchPumpChannel.instance;
    if (!await channel.isSessionReady()) {
      return null;
    }
    if (!await _prepareForUserHostCommand('setPresetBolus')) {
      return null;
    }
    try {
      if (_presetBolusSetCompleter != null &&
          !_presetBolusSetCompleter!.isCompleted) {
        return null;
      }
      final completer = Completer<PumpPresetBolusConfig>();
      _presetBolusSetCompleter = completer;
      final payload = PumpProtocolUtil.buildPresetBolusSetPayload(
        setOptions: setOptions,
        meals: meals,
      );
      final sent = await channel.sendCommand(
        cmd: PumpConstants.cmdSetPresetBolus,
        payloadHex: PumpByteUtil.bytesToHexString(payload),
      );
      if (!sent) {
        _presetBolusSetCompleter = null;
        return null;
      }
      try {
        return await completer.future.timeout(timeout);
      } on TimeoutException {
        LogUtil().logW(tag: _tag, msg: 'setPresetBolus timeout options=$setOptions');
        return null;
      } finally {
        if (identical(_presetBolusSetCompleter, completer)) {
          _presetBolusSetCompleter = null;
        }
      }
    } finally {
      await _resumeSyncAfterUserHostCommandIfNeeded();
    }
  }

  /// 7.6 下发暂停/恢复输注（0x02E3），等待泵端首条回执。
  Future<PumpInfusionControlResult?> controlInfusion({
    required bool pause,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final channel = UtouchPumpChannel.instance;
    if (!await channel.isSessionReady()) {
      return null;
    }
    if (!await _prepareForUserHostCommand('controlInfusion')) {
      return null;
    }
    if (_infusionControlCompleter != null &&
        !_infusionControlCompleter!.isCompleted) {
      return null;
    }
    final completer = Completer<PumpInfusionControlResult>();
    _infusionControlCompleter = completer;
    _pendingInfusionControlPauseRequest = pause;
    final payload = PumpProtocolUtil.buildInfusionControlPayload(pause);
    final sent = await channel.sendCommand(
      cmd: PumpConstants.cmdControlInfusionPause,
      payloadHex: PumpByteUtil.bytesToHexString(payload),
    );
    if (!sent) {
      _infusionControlCompleter = null;
      _pendingInfusionControlPauseRequest = null;
      return null;
    }
    try {
      return await completer.future.timeout(timeout);
    } on TimeoutException {
      LogUtil().logW(tag: _tag, msg: 'controlInfusion timeout pause=$pause');
      return null;
    } finally {
      if (identical(_infusionControlCompleter, completer)) {
        _infusionControlCompleter = null;
      }
    }
  }

  Future<void> queryDeliveryStatus() async {
    if (!await UtouchPumpChannel.instance.isSessionReady()) {
      return;
    }
    await UtouchPumpChannel.instance.sendCommand(
      cmd: PumpConstants.cmdQueryDeliveryStatus,
    );
  }

  /// §5.10 查询当前基础率分段状态；默认全量同步进行中时跳过（末尾会查）。
  Future<bool> queryBasalSegmentStatus({
    Duration timeout = const Duration(seconds: 8),
    bool allowDuringFullSync = false,
  }) async {
    final channel = UtouchPumpChannel.instance;
    if (!await channel.isSessionReady()) {
      return false;
    }
    if (_syncRunner.isRunning && !allowDuringFullSync) {
      LogUtil().logI(
        tag: _tag,
        msg: 'queryBasalSegmentStatus skip: full sync running',
      );
      return false;
    }
    if (_basalSegmentQueryCompleter != null &&
        !_basalSegmentQueryCompleter!.isCompleted) {
      LogUtil().logI(
        tag: _tag,
        msg: 'queryBasalSegmentStatus skip: query already in flight',
      );
      return false;
    }
    final completer = Completer<void>();
    _basalSegmentQueryCompleter = completer;
    final sent = await channel.sendCommand(
      cmd: PumpConstants.cmdQueryBasalSegmentStatus,
    );
    if (!sent) {
      _basalSegmentQueryCompleter = null;
      return false;
    }
    try {
      await completer.future.timeout(timeout);
      return true;
    } on TimeoutException {
      LogUtil().logW(tag: _tag, msg: 'queryBasalSegmentStatus timeout');
      return false;
    } finally {
      if (identical(_basalSegmentQueryCompleter, completer)) {
        _basalSegmentQueryCompleter = null;
      }
    }
  }

  Future<bool> _onIncrementalBasalSegmentsPersisted(
    String pumpSn,
    int savedCount,
  ) async {
    if (pumpSn.isEmpty || pumpSn != _pumpSn || savedCount <= 0) {
      return false;
    }
    LogUtil().logI(
      tag: _tag,
      msg: 'incremental basal saved=$savedCount -> queryBasalSegmentStatus',
    );
    final patched = await _refreshLiveFromIndexedStandardBasal(pumpSn);
    final queried = await queryBasalSegmentStatus(allowDuringFullSync: true);
    return patched || queried;
  }

  Future<void> handleEvent(Map<String, dynamic> event) async {
    final type = '${event['type'] ?? ''}';
    switch (type) {
      case 'sessionReady':
        await _onSessionReady(event);
        break;
      case 'connectionState':
        await _onConnectionState(event);
        break;
      case 'plainFrame':
        await _onPlainFrame(event);
        break;
      case 'hostCommandFinished':
        await _onHostCommandFinished(event);
        break;
      default:
        break;
    }
  }

  Future<void> resetAfterUnbind() async {
    _syncRunner.cancel();
    _incremental.cancel();
    PumpHistoryIndexStore.endReconnectFullHistoryPull(reason: 'unbind');
    final sn = _pumpSn;
    if (sn.isNotEmpty) {
      await PumpBindTimeHelper.clearBindTimeMs(sn);
      await UtouchPumpLocalStorage.clearForPump(sn);
      await PumpRuntimePauseStore.clearForPump(sn);
      await PumpRuntimeTempBasalStore.clearForPump(sn);
      await PumpLiveStatusStore.clearForPump(sn);
      await PumpAlarmStatusStore.clearForPump(sn);
      PumpStatusUploader.clear(sn);
    }
    _pumpSn = '';
    _pumpMac = '';
    _pumpClockEpochMs = -1;
    _sessionBootstrapped = false;
    _reconnectGapFullPullDone = false;
    _foregroundGapCheckPending = false;
    _infusionControlCompleter = null;
    _presetBolusSetCompleter = null;
    _basalProfileSetCompleter = null;
    _maxLimitsCompleter = null;
    _pendingBasalProfileSave = null;
  }

  /// 会话仍就绪但定时同步已停（如断线 cancel 后原生未上报 DISCONNECTED）时，恢复 2 分钟轮询并立即拉一次。
  Future<void> ensureDataSyncPipeline(String reason) async {
    if (reason == 'appResumed') {
      _foregroundGapCheckPending = true;
    }
    if (_ensurePipelineInFlight) {
      LogUtil().logI(
        tag: _tag,
        msg: 'ensureDataSyncPipeline skip duplicate reason=$reason',
      );
      return;
    }
    _ensurePipelineInFlight = true;
    try {
      if (!await UtouchPumpChannel.instance.isSessionReady()) {
        return;
      }
      if (_pumpSn.isEmpty) {
        final all = await DBUtil()
            .getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_PUMP);
        final bound = all.where(UtouchPumpHelper.isUtouchPump).toList();
        if (bound.isEmpty || bound.first.status != '1') {
          return;
        }
        _pumpSn = UtouchPumpHelper.resolveStorageSn(bound.first);
        _pumpMac = bound.first.deviceMac ?? '';
      }
      if (_pumpMac.isEmpty && _pumpSn.isEmpty) {
        return;
      }
      if (_pumpSn.isEmpty &&
          !await UtouchPumpHelper.isUtouchPumpBoundByMac(_pumpMac)) {
        return;
      }
      _syncRunner.bindPump(_pumpSn, _pumpMac);
      _syncRunner.startPeriodicSync();
      _sessionBootstrapped = true;
      LogUtil().logI(
        tag: _tag,
        msg: 'ensureDataSyncPipeline reason=$reason sn=$_pumpSn',
      );
      await _syncRunner.tryStartDataSync(reason);
    } finally {
      _ensurePipelineInFlight = false;
    }
  }

  /// 绑定弹窗直连等场景：原生会话已就绪但 [sessionReady] 被弹窗 handler 消费时，补触发同步。
  Future<void> bootstrapSessionIfReady({
    required String pumpSn,
    required String pumpMac,
    int pairingCode = 0,
  }) async {
    final sn = UtouchPumpHelper.resolveStorageSnFromParts(
      deviceSn: pumpSn,
      deviceMac: pumpMac,
    );
    if (!await UtouchPumpChannel.instance.isSessionReady()) {
      return;
    }
    if (sn.isEmpty && pumpMac.isEmpty) {
      return;
    }
    if (_sessionBootstrapped && _pumpSn == sn && _pumpMac == pumpMac) {
      LogUtil().logI(
        tag: _tag,
        msg: 'bootstrap skip: session already bootstrapped sn=$pumpSn',
      );
      return;
    }
    LogUtil().logI(tag: _tag, msg: 'bootstrap session sn=$sn mac=$pumpMac');
    await _onSessionReady({
      'sn': sn,
      'mac': pumpMac,
      'pairingCode': pairingCode,
    });
  }

  /// 绑定落库后：重装事件通道并重启同步（绑泵弹窗关闭时可能曾断开 EventChannel）。
  Future<void> recoverDataSyncAfterBind({
    required String pumpSn,
    required String pumpMac,
    int pairingCode = 0,
  }) async {
    final sn = UtouchPumpHelper.resolveStorageSnFromParts(
      deviceSn: pumpSn,
      deviceMac: pumpMac,
    );
    if (!await UtouchPumpChannel.instance.isSessionReady()) {
      return;
    }
    if (sn.isEmpty && pumpMac.isEmpty) {
      return;
    }
    if (_syncRunner.isRunning) {
      LogUtil().logI(
        tag: _tag,
        msg: 'recoverDataSyncAfterBind: cancel stale sync and restart',
      );
      _syncRunner.cancel();
    }
    _sessionBootstrapped = false;
    await bootstrapSessionIfReady(
      pumpSn: sn,
      pumpMac: pumpMac,
      pairingCode: pairingCode,
    );
  }

  Future<bool> _isPumpBoundInDb(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return false;
    }
    final all = await DBUtil()
        .getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_PUMP);
    return all.any(
      (d) =>
          d.deviceSN == pumpSn &&
          d.status == '1' &&
          UtouchPumpHelper.isUtouchPump(d),
    );
  }

  Future<bool> _isSessionBoundInDb() async {
    final sn = UtouchPumpHelper.normalizedHardwarePumpSn(_pumpSn);
    if (sn.isNotEmpty && await _isPumpBoundInDb(sn)) {
      return true;
    }
    if (_pumpMac.isNotEmpty) {
      return UtouchPumpHelper.isUtouchPumpBoundByMac(_pumpMac);
    }
    return false;
  }

  Future<void> _onSessionReady(Map<String, dynamic> event) async {
    _pumpMac = '${event['mac'] ?? ''}';
    _pumpSn = UtouchPumpHelper.resolveStorageSnFromParts(
      deviceSn: '${event['sn'] ?? ''}',
      deviceMac: _pumpMac,
    );
    if (_pumpSn.isEmpty) {
      final all = await DBUtil()
          .getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_PUMP);
      final bound = all.where(UtouchPumpHelper.isUtouchPump).toList();
      if (bound.isNotEmpty && bound.first.status == '1') {
        _pumpSn = UtouchPumpHelper.resolveStorageSn(bound.first);
        if (_pumpMac.isEmpty) {
          _pumpMac = bound.first.deviceMac ?? '';
        }
      }
    }
    _syncRunner.bindPump(_pumpSn, _pumpMac);
    if (!await _isSessionBoundInDb()) {
      LogUtil().logI(
        tag: _tag,
        msg: 'sessionReady skip sync: pump not bound in db sn=$_pumpSn mac=$_pumpMac',
      );
      return;
    }
    if (_pumpSn.isNotEmpty) {
      await PumpBindTimeHelper.ensureBindTimeCached(_pumpSn);
    }
    _reconnectGapFullPullDone = false;
    _foregroundGapCheckPending = false;
    // 平时重连走增量；同步结束后再检测近 24h 空洞，有洞才全量拉一次。
    await _syncRunner.tryStartDataSync('sessionReady');
    _syncRunner.startPeriodicSync();
    _sessionBootstrapped = true;
  }

  Future<void> _onConnectionState(Map<String, dynamic> event) async {
    final state = '${event['state'] ?? ''}';
    if (state == 'DISCONNECTED') {
      _sessionBootstrapped = false;
      _reconnectGapFullPullDone = false;
      _foregroundGapCheckPending = false;
      PumpHistoryIndexStore.endReconnectFullHistoryPull(reason: 'disconnected');
      _syncRunner.stopPeriodicSync();
      _syncRunner.cancel();
      _incremental.cancel();
    }
  }

  Future<void> _onPlainFrame(Map<String, dynamic> event) async {
    final frameHex = '${event['frameHex'] ?? ''}';
    if (frameHex.isEmpty) {
      return;
    }
    List<int> frame;
    try {
      frame = PumpByteUtil.hexToBytes(frameHex);
    } catch (e) {
      LogUtil().logW(tag: _tag, msg: 'plainFrame hex parse failed: $e');
      return;
    }

    final sn = '${event['pumpSN'] ?? _pumpSn}';
    final mac = '${event['pumpMac'] ?? _pumpMac}';
    if (sn.isNotEmpty) {
      _pumpSn = sn;
    }
    if (mac.isNotEmpty) {
      _pumpMac = mac;
    }

    final instant = PumpBusinessParser.peekInstantAlarmStatus(frame);
    if (instant != null && instant.instantAlarmCode >= 0 && _pumpSn.isNotEmpty) {
      await PumpAlarmCoordinator.onInstantAlarmReceived(
        pumpSn: _pumpSn,
        pumpMac: _pumpMac,
        alarmCode: instant.instantAlarmCode,
      );
      EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
    }

    final business = PumpBusinessParser.parseBytes(frame);
    if (business == null) {
      return;
    }

    if (_syncSession.isCollecting) {
      _syncSession.onBusinessData(business);
    }
    if (_incremental.isCollecting) {
      _incremental.onBusinessData(business);
    }

    if (business.payload == null) {
      return;
    }

    final collecting = _syncSession.isCollecting;
    final incrementalCollecting = _incremental.isCollecting;
    switch (business.kind) {
      case PumpBusinessKind.basicStatus:
        if (business.payload is PumpBasicStatus) {
          await _emitBasicStatus(business.payload as PumpBasicStatus);
        }
        break;
      case PumpBusinessKind.currentBasalRate:
        if (business.payload is PumpCurrentBasalRate) {
          await _emitCurrentBasalRate(business.payload as PumpCurrentBasalRate);
        }
        break;
      case PumpBusinessKind.deliveryStatus:
        if (business.payload is PumpDeliveryStatus && _pumpSn.isNotEmpty) {
          await PumpInfusionPauseCoordinator.onDeliveryStatusReceived(
            pumpSn: _pumpSn,
            pumpMac: _pumpMac,
            status: business.payload as PumpDeliveryStatus,
          );
        }
        break;
      case PumpBusinessKind.basalProfile:
        if (business.payload is PumpBasalProfile && _pumpSn.isNotEmpty) {
          await PumpLiveStatusStore.saveBasalProfile(
            _pumpSn,
            business.payload as PumpBasalProfile,
          );
        }
        break;
      case PumpBusinessKind.setBasalProfileResult:
        if (business.payload is PumpBasalProfileSetResult) {
          await _onBasalProfileSetResult(
            business.payload as PumpBasalProfileSetResult,
          );
        }
        break;
      case PumpBusinessKind.maxLimits:
        if (business.payload is PumpMaxLimits) {
          final pending = _maxLimitsCompleter;
          if (pending != null && !pending.isCompleted) {
            pending.complete(business.payload as PumpMaxLimits);
          }
        }
        break;
      case PumpBusinessKind.presetBolus:
        if (business.payload is PumpPresetBolusConfig) {
          await _onPresetBolusReceived(
            business.cmd,
            business.payload as PumpPresetBolusConfig,
          );
        }
        break;
      case PumpBusinessKind.infusionControlResult:
        if (business.payload is PumpInfusionControlResult) {
          await _onInfusionControlResult(
            business.payload as PumpInfusionControlResult,
          );
        }
        break;
      case PumpBusinessKind.basalSegmentStatus:
        if (business.payload is PumpBasalSegmentStatus && _pumpSn.isNotEmpty) {
          await _applyBasalSegmentLiveStatus(
            business.payload as PumpBasalSegmentStatus,
          );
        }
        break;
      case PumpBusinessKind.percentTempBasalStatus:
        if (business.payload is PumpPercentTempBasalStatus &&
            _pumpSn.isNotEmpty &&
            !collecting) {
          await _onPercentTempBasalStatus(
            business.payload as PumpPercentTempBasalStatus,
          );
        }
        break;
      case PumpBusinessKind.absoluteTempBasalStatus:
        if (business.payload is PumpAbsoluteTempBasalStatus &&
            _pumpSn.isNotEmpty &&
            !collecting) {
          await _onAbsoluteTempBasalStatus(
            business.payload as PumpAbsoluteTempBasalStatus,
          );
        }
        break;
      case PumpBusinessKind.alarmStatus:
        if (business.payload is PumpAlarmStatus && _pumpSn.isNotEmpty) {
          await PumpAlarmCoordinator.onAlarmStatusReceived(
            pumpSn: _pumpSn,
            pumpMac: _pumpMac,
            status: business.payload as PumpAlarmStatus,
          );
          EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
        }
        break;
      case PumpBusinessKind.alarmHistory:
        break;
      case PumpBusinessKind.pumpClock:
        if (business.payload is PumpWallTime) {
          final pumpTime = business.payload as PumpWallTime;
          if (pumpTime.epochMillis > 0) {
            _pumpClockEpochMs = pumpTime.epochMillis;
            _syncRunner.onPumpClock(pumpTime.epochMillis);
          }
        }
        break;
      case PumpBusinessKind.historyIndex:
        if (business.payload is PumpHistoryIndexSummary && _pumpSn.isNotEmpty) {
          await _incremental.onHistoryIndexReceived(
            pumpSn: _pumpSn,
            pumpMac: _pumpMac,
            summary: business.payload as PumpHistoryIndexSummary,
            fullSyncRunning: _syncRunner.isRunning,
          );
        }
        break;
      case PumpBusinessKind.historyStreamAck:
        if (business.payload is PumpHistoryStreamAck && _pumpSn.isNotEmpty) {
          final ack = business.payload as PumpHistoryStreamAck;
          if (ack.hasRecords) {
            await PumpIndexedHistoryHandler.updateIndexesFromStreamAck(
              _pumpSn,
              ack,
              deferBasalSegmentIndex:
                  collecting || incrementalCollecting,
            );
            if (!collecting && !incrementalCollecting) {
              for (final rec in ack.records) {
                if (rec is PumpSettingsModificationHistoryRecord) {
                  await PumpInfusionPauseCoordinator.onSettingsModRecord(
                    pumpSn: _pumpSn,
                    pumpMac: _pumpMac,
                    record: rec,
                  );
                }
              }
              final saved = await PumpIndexedHistoryHandler.persistOrphanStreamAck(
                _pumpSn,
                _pumpMac,
                ack,
              );
              if (saved) {
                EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
              }
            }
          }
        }
        break;
      case PumpBusinessKind.bolusHistory:
        if (!collecting &&
            !incrementalCollecting &&
            _pumpSn.isNotEmpty &&
            business.payload is List<PumpBolusHistoryRecord>) {
          final saved = await PumpIndexedHistoryHandler.persistLegacyBolusHistory(
            _pumpSn,
            business.payload as List<PumpBolusHistoryRecord>,
          );
          if (saved) {
            EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
          }
        }
        break;
      default:
        break;
    }
  }

  Future<void> _onHostCommandFinished(Map<String, dynamic> event) async {
    final cmd = event['cmd'];
    if (cmd is! int) {
      return;
    }
    final sn = '${event['pumpSN'] ?? _pumpSn}';
    final mac = '${event['pumpMac'] ?? _pumpMac}';
    if (sn.isNotEmpty) {
      _pumpSn = sn;
    }
    if (mac.isNotEmpty) {
      _pumpMac = mac;
    }
    _syncRunner.bindPump(_pumpSn, _pumpMac);
    if (_incremental.isRunning) {
      await _incremental.onHostCommandFinished(cmd);
      return;
    }
    await _syncRunner.onHostCommandFinished(cmd);
  }

  Future<void> _onSyncFinished() async {
    final previous = _syncFinishedPipeline ?? Future.value();
    final current = previous.then((_) => _runSyncFinishedPipeline());
    _syncFinishedPipeline = current;
    await current;
  }

  Future<void> _runSyncFinishedPipeline() async {
    LogUtil().logI(tag: _tag, msg: 'sync finished, persisting...');
    var triggerGapFullPull = false;
    var gapFullPullReason = 'basalGapFullPull';
    var reconnectGapChecked = false;
    try {
      final result = await _syncSession.finishAndCompose();
      await _persistComposeResult(result);
      if (_pumpSn.isNotEmpty) {
        await PumpBindTimeHelper.purgeLocalRecordsBeforeBind(_pumpSn);
        await PumpBasalSegmentRecordPersist.reconcileStoredOverlaps(_pumpSn);
        await DBUtil().dedupeStandardBasalSameEndAndRate(_pumpSn);
        await PumpAlarmUploader.uploadPendingForPump(_pumpSn);
        await PumpExecutionUploader.uploadPendingForPump(_pumpSn);
        await PumpPresetValueUploader.uploadFromLiveCache(_pumpSn);
        await PumpStatusUploader.reportAfterReconnectSync(
          pumpSn: _pumpSn,
          pumpMac: _pumpMac,
        );
      }
      if (_pumpSn.isNotEmpty && await _isPumpBoundInDb(_pumpSn)) {
        await PumpBindTimeHelper.saveBindTimeMs(_pumpSn);
      }
      if (_pumpSn.isNotEmpty) {
        await PumpDisplayStatus.applyForPump(_pumpSn);
      }
      EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);

      if (_pumpSn.isNotEmpty && !_reconnectGapFullPullDone) {
        reconnectGapChecked = true;
        final nowMs = _pumpClockEpochMs > 0
            ? _pumpClockEpochMs
            : DateTime.now().millisecondsSinceEpoch;
        final gap = await PumpBasalSegmentGapDetector.findGapInRecentWindow(
          _pumpSn,
          nowMs: nowMs,
        );
        if (gap != null) {
          _reconnectGapFullPullDone = true;
          await PumpHistoryIndexStore.beginReconnectFullHistoryPull(_pumpSn);
          triggerGapFullPull = true;
          LogUtil().logI(
            tag: _tag,
            msg: 'basal gap -> one-shot full history pull sn=$_pumpSn',
          );
        }
      }
      if (_foregroundGapCheckPending && _pumpSn.isNotEmpty) {
        _foregroundGapCheckPending = false;
        if (reconnectGapChecked) {
          LogUtil().logI(
            tag: _tag,
            msg: 'foreground basal gap check covered by reconnect check '
                'sn=$_pumpSn',
          );
        } else if (!triggerGapFullPull) {
          final gapNowMs = _pumpClockEpochMs > 0
              ? _pumpClockEpochMs
              : DateTime.now().millisecondsSinceEpoch;
          final gap = await PumpBasalSegmentGapDetector.findGapInRecentWindow(
            _pumpSn,
            nowMs: gapNowMs,
          );
          if (gap != null) {
            final cooldownNowMs = DateTime.now().millisecondsSinceEpoch;
            final lastStartedMs =
                await PumpForegroundGapPullCooldown.getLastStartedMs(_pumpSn);
            if (PumpForegroundGapPullCooldown.isCoolingDown(
              lastStartedMs: lastStartedMs,
              nowMs: cooldownNowMs,
            )) {
              final remaining = PumpForegroundGapPullCooldown.remaining(
                lastStartedMs: lastStartedMs,
                nowMs: cooldownNowMs,
              );
              LogUtil().logI(
                tag: _tag,
                msg: 'foreground basal gap full pull skipped by cooldown '
                    'sn=$_pumpSn remainingMin=${remaining.inMinutes + 1}',
              );
            } else {
              await PumpForegroundGapPullCooldown.markStarted(
                _pumpSn,
                nowMs: cooldownNowMs,
              );
              await PumpHistoryIndexStore.beginReconnectFullHistoryPull(
                _pumpSn,
              );
              triggerGapFullPull = true;
              gapFullPullReason = 'foregroundBasalGapFullPull';
              LogUtil().logI(
                tag: _tag,
                msg: 'foreground basal gap -> full history pull sn=$_pumpSn',
              );
            }
          }
        }
      }
    } finally {
      if (!triggerGapFullPull) {
        PumpHistoryIndexStore.endReconnectFullHistoryPull(reason: 'syncFinished');
      }
    }
    if (triggerGapFullPull) {
      await _syncRunner.tryStartDataSync(gapFullPullReason);
    }
  }

  Future<void> _persistComposeResult(PumpSyncComposeResult result) async {
    if (result.basalSegmentSaved > 0 && _pumpSn.isNotEmpty) {
      LogUtil().logI(
        tag: _tag,
        msg: 'sync saved basalSegment=${result.basalSegmentSaved}',
      );
    }

    if (result.bolusRecords.isNotEmpty && _pumpSn.isNotEmpty) {
      final records = <Map<String, dynamic>>[];
      for (final r in result.bolusRecords) {
        if (!await PumpIndexedHistoryHandler.shouldPersistBolusIndexed(
          _pumpSn,
          r,
        )) {
          continue;
        }
        final dose = r.effectiveDoseUnits;
        if (dose <= 0) {
          continue;
        }
        records.add(
          PumpExecutionRecordBuilder.bolusFromIndexed(r, _formatWallTime),
        );
        if (r.historyIndex >= 0) {
          await PumpHistoryIndexStore.updateMaxIndex(
            _pumpSn,
            PumpProtocolUtil.indexTypeBolus,
            r.historyIndex,
          );
        }
      }
      if (records.isNotEmpty) {
        await _repository.saveBolusRecords({
          'type': 'bolusRecords',
          'pumpSN': _pumpSn,
          'records': records,
        });
      }
    }
  }

  /// 对齐 cgm_dev [PumpCoordinator.onStatusReceived]：§5.6 后查 §5.10，并补拉分段历史。
  Future<void> _onPercentTempBasalStatus(
    PumpPercentTempBasalStatus status,
  ) async {
    if (_pumpSn.isEmpty) {
      return;
    }
    LogUtil().logI(tag: _tag, msg: '0x0502 percent temp basal: $status');

    final nowMs = _pumpClockEpochMs > 0
        ? _pumpClockEpochMs
        : DateTime.now().millisecondsSinceEpoch;

    if (!status.running) {
      await PumpRuntimeTempBasalStore.clearRunning(_pumpSn);
      final refreshed = await queryBasalSegmentStatus(
        allowDuringFullSync: true,
      );
      if (!refreshed && _syncRunner.isRunning) {
        _syncRunner.queueResyncAfterCurrent();
      }
      return;
    }
    if (_syncSession.isCollecting || status.percent <= 0) {
      return;
    }

    await _saveRuntimeFromPercentStatus(status, nowMs);
    await _patchInterimPercentTempBasal(status.percent);
    await _incremental.pullBasalSegmentOnDemand(
      pumpSn: _pumpSn,
      pumpMac: _pumpMac,
      fullSyncRunning: _syncRunner.isRunning,
    );

    final refreshed = await queryBasalSegmentStatus(
      allowDuringFullSync: true,
    );
    if (!refreshed && _syncRunner.isRunning) {
      _syncRunner.queueResyncAfterCurrent();
    }
  }

  /// 对齐 cgm_dev：§5.7 绝对值临时基础率运行中直接写入 live 速率并查 §5.10。
  Future<void> _onAbsoluteTempBasalStatus(
    PumpAbsoluteTempBasalStatus status,
  ) async {
    if (_pumpSn.isEmpty) {
      return;
    }
    LogUtil().logI(tag: _tag, msg: '0x0D02 absolute temp basal: $status');

    final nowMs = _pumpClockEpochMs > 0
        ? _pumpClockEpochMs
        : DateTime.now().millisecondsSinceEpoch;

    if (!status.running) {
      await PumpRuntimeTempBasalStore.clearRunning(_pumpSn);
      final refreshed = await queryBasalSegmentStatus(
        allowDuringFullSync: true,
      );
      if (!refreshed && _syncRunner.isRunning) {
        _syncRunner.queueResyncAfterCurrent();
      }
      return;
    }
    if (_syncSession.isCollecting) {
      return;
    }

    if (status.rateUnitsPerHour > 0) {
      final window = PumpTempBasalWindow.resolve(
        durationHalfHours: status.durationHalfHours,
        elapsedSeconds: status.elapsedSeconds,
        nowMs: nowMs,
      );
      final restoredStd = await _resolveStandardBaseRate(window.$1);
      await PumpRuntimeTempBasalStore.saveAbsoluteRunning(
        pumpSn: _pumpSn,
        startMs: window.$1,
        endMs: window.$2,
        restoredStdRate: restoredStd,
        tempRate: status.rateUnitsPerHour,
      );
      await PumpLiveStatusStore.patchCurrentBasal(
        _pumpSn,
        status.rateUnitsPerHour,
      );
      EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
      await _incremental.pullBasalSegmentOnDemand(
        pumpSn: _pumpSn,
        pumpMac: _pumpMac,
        fullSyncRunning: _syncRunner.isRunning,
      );
    }

    final refreshed = await queryBasalSegmentStatus(
      allowDuringFullSync: true,
    );
    if (!refreshed && _syncRunner.isRunning) {
      _syncRunner.queueResyncAfterCurrent();
    }
  }

  /// 收到 0x0502 且泵尚未回 0x02B3 时，先用 profile×% 乐观刷新首页当前基础率。
  Future<void> _patchInterimPercentTempBasal(int percent) async {
    if (_pumpSn.isEmpty || percent <= 0) {
      return;
    }
    final profile = await PumpLiveStatusStore.getBasalProfile(_pumpSn);
    if (profile == null) {
      return;
    }
    final epochMs = _pumpClockEpochMs > 0
        ? _pumpClockEpochMs
        : DateTime.now().millisecondsSinceEpoch;
    final base = profile.rateAtEpochMs(epochMs);
    if (base < 0) {
      return;
    }
    final rate = base * percent / 100;
    if (rate <= 0) {
      return;
    }
    await PumpLiveStatusStore.patchCurrentBasal(_pumpSn, rate);
    EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
    LogUtil().logI(
      tag: _tag,
      msg: '0x0502 interim basal=$rate U/h ($percent% of $base)',
    );
  }

  Future<void> _saveRuntimeFromPercentStatus(
    PumpPercentTempBasalStatus status,
    int nowMs,
  ) async {
    if (_pumpSn.isEmpty || status.percent <= 0) {
      return;
    }
    final window = PumpTempBasalWindow.resolve(
      durationHalfHours: status.durationHalfHours,
      elapsedSeconds: status.elapsedSeconds,
      nowMs: nowMs,
    );
    final restoredStd = await _resolveStandardBaseRate(window.$1);
    final profile = await PumpLiveStatusStore.getBasalProfile(_pumpSn);
    final base = profile?.rateAtEpochMs(window.$1) ?? restoredStd;
    final tempRate = base > 0 ? (base * status.percent / 100).toDouble() : 0.0;
    if (tempRate <= 0) {
      return;
    }
    await PumpRuntimeTempBasalStore.savePercentRunning(
      pumpSn: _pumpSn,
      startMs: window.$1,
      endMs: window.$2,
      percent: status.percent,
      restoredStdRate: base > 0 ? base : restoredStd,
      tempRate: tempRate,
    );
  }

  Future<double> _resolveStandardBaseRate(int epochMs) async {
    final profile = await PumpLiveStatusStore.getBasalProfile(_pumpSn);
    final fromProfile = profile?.rateAtEpochMs(epochMs);
    if (fromProfile != null && fromProfile >= 0) {
      return fromProfile;
    }
    final cached = await PumpLiveStatusStore.getCurrentBasal(_pumpSn);
    return cached > 0 ? cached : 0;
  }

  Future<bool> _isStaleStandardSegmentDuringTemp(
    PumpBasalSegmentStatus status,
    int epochMs,
  ) async {
    if (status.recordType != PumpBasalSegmentHistoryRecord.recordTypeStandard ||
        !status.isRunning) {
      return false;
    }
    if (!await PumpRuntimeTempBasalStore.isRunning(_pumpSn)) {
      return false;
    }
    final tempStartMs = await PumpRuntimeTempBasalStore.getStartMs(_pumpSn);
    final tempEndMs = await PumpRuntimeTempBasalStore.getEndMs(_pumpSn);
    if (!await PumpRuntimeTempBasalStore.isActiveAt(_pumpSn, epochMs)) {
      await PumpRuntimeTempBasalStore.clearRunning(_pumpSn);
      return false;
    }
    final segmentStartMs = PumpDateUtils.truncateEpochToMinute(
      status.startTime.epochMillis,
    );
    // 临时窗口已结束：泵回传的标准分段即为恢复段，不可再 ignore。
    if (tempEndMs > tempStartMs && epochMs >= tempEndMs) {
      await PumpRuntimeTempBasalStore.clearRunning(_pumpSn);
      return false;
    }
    if (tempEndMs > tempStartMs && segmentStartMs >= tempEndMs) {
      await PumpRuntimeTempBasalStore.clearRunning(_pumpSn);
      return false;
    }
    if (tempStartMs > 0 && segmentStartMs >= tempStartMs) {
      await PumpRuntimeTempBasalStore.clearRunning(_pumpSn);
      return false;
    }
    if (await _hasIndexedStandardRecoveryAfterTemp(_pumpSn, tempStartMs)) {
      await PumpRuntimeTempBasalStore.clearRunning(_pumpSn);
      return false;
    }
    // 仅拒绝：临时仍进行中，且标准分段起始早于临时开始（滞后旧 profile 段）。
    return tempStartMs > 0 && segmentStartMs < tempStartMs;
  }

  /// §0x0293 已落库、起始不早于临时开始的最新标准分段。
  Future<bool> _hasIndexedStandardRecoveryAfterTemp(
    String pumpSn,
    int tempStartMs,
  ) async {
    if (pumpSn.isEmpty || tempStartMs <= 0) {
      return false;
    }
    final rows = await DBUtil().getPumpBasal(pumpSn);
    for (final row in rows) {
      if (row.basalType != 1 ||
          !PumpBasalSegmentRecordPersist.isUploadableRecordIndex(
            row.recordIndex,
          )) {
        continue;
      }
      final startMs = PumpDateUtils.parseRecordEpochMs(row.startTime);
      if (startMs >= tempStartMs) {
        return true;
      }
    }
    return false;
  }

  void _completeBasalSegmentQueryIfPending() {
    final pendingQuery = _basalSegmentQueryCompleter;
    if (pendingQuery != null && !pendingQuery.isCompleted) {
      pendingQuery.complete();
    }
  }

  /// 增量 §0x0293 已落库标准分段、但 live 仍滞留临时基础率时，用历史速率刷新 live。
  Future<bool> _refreshLiveFromIndexedStandardBasal(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return false;
    }
    final nowMs = _pumpClockEpochMs > 0
        ? _pumpClockEpochMs
        : DateTime.now().millisecondsSinceEpoch;
    final live = await PumpLiveStatusStore.getBasalSegmentLiveStatus(pumpSn);
    final liveIsStaleTemp = live != null &&
        (live.recordType ==
                PumpBasalSegmentHistoryRecord.recordTypePercentTemp ||
            live.recordType ==
                PumpBasalSegmentHistoryRecord.recordTypeRateTemp) &&
        PumpBasalSegmentHistoryRecord.isRunEnded(live.runStatus) &&
        live.rateUnitsPerHour <= 0 &&
        live.percent <= 0 &&
        !await PumpRuntimeTempBasalStore.isActiveAt(pumpSn, nowMs);
    final runtimeRunning = await PumpRuntimeTempBasalStore.isRunning(pumpSn);
    if (!runtimeRunning && !liveIsStaleTemp) {
      return false;
    }
    final rows = await DBUtil().getPumpBasal(pumpSn);
    PumpBasalRecord? latestIndexed;
    for (final row in rows) {
      if (!PumpBasalSegmentRecordPersist.isUploadableRecordIndex(
        row.recordIndex,
      )) {
        continue;
      }
      if (latestIndexed == null ||
          _compareBasalRecordIndex(row.recordIndex, latestIndexed.recordIndex) >
              0) {
        latestIndexed = row;
      }
    }
    if (latestIndexed == null || latestIndexed.basalType != 1) {
      return false;
    }
    final rate = latestIndexed.baseRate;
    if (rate == null || rate < 0) {
      return false;
    }
    final startMs = PumpDateUtils.parseRecordEpochMs(latestIndexed.startTime);
    if (startMs <= 0 || startMs > nowMs) {
      return false;
    }
    final tempStartMs = await PumpRuntimeTempBasalStore.getStartMs(pumpSn);
    if (tempStartMs > 0 && startMs < tempStartMs) {
      return false;
    }

    await PumpRuntimeTempBasalStore.clearRunning(pumpSn);
    final endMs = PumpDateUtils.parseRecordEpochMs(latestIndexed.endTime);
    final status = PumpBasalSegmentStatus(
      startTime: _wallTimeFromEpochMs(startMs),
      recordType: PumpBasalSegmentHistoryRecord.recordTypeStandard,
      rateUnitsPerHour: rate,
      percent: 0,
      runStatus: 1,
      endTime: _wallTimeFromEpochMs(endMs > startMs ? endMs : 0),
    );
    final snapshot = await PumpBasalSegmentLiveRate.resolveForPump(
      pumpSn: pumpSn,
      status: status,
      epochMs: nowMs,
    );
    if (!snapshot.isDelivering || snapshot.rateUnitsPerHour < 0) {
      return false;
    }
    final resolvedRate = snapshot.rateUnitsPerHour;
    final effectiveStatus = status.copyWith(rateUnitsPerHour: resolvedRate);
    await PumpLiveStatusStore.saveBasalSegmentLiveStatus(pumpSn, effectiveStatus);
    await PumpLiveStatusStore.patchCurrentBasal(pumpSn, resolvedRate);
    LogUtil().logI(
      tag: _tag,
      msg: 'indexed standard basal restored live rate=$resolvedRate U/h (temp ended)',
    );
    EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
    if (!_syncSession.isCollecting) {
      await PumpStatusUploader.onBasalSegmentLiveRate(
        pumpSn: pumpSn,
        pumpMac: _pumpMac,
      );
    }
    return true;
  }

  int _compareBasalRecordIndex(String a, String b) {
    final ai = int.tryParse(a.trim());
    final bi = int.tryParse(b.trim());
    if (ai != null && bi != null) {
      return ai.compareTo(bi);
    }
    return a.compareTo(b);
  }

  PumpWallTime _wallTimeFromEpochMs(int epochMs) {
    if (epochMs <= 0) {
      return PumpWallTime(0, 0, 0, 0, 0, 0);
    }
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    return PumpWallTime(
      dt.year - PumpProtocolUtil.yearOffset,
      dt.month,
      dt.day,
      dt.hour,
      dt.minute,
      dt.second,
    );
  }

  Future<void> _syncRuntimeTempBasalFromSegment(
    PumpBasalSegmentStatus status,
    int epochMs,
  ) async {
    if (PumpBasalSegmentHistoryRecord.isPauseInfusionType(status.recordType)) {
      return;
    }
    if (PumpBasalSegmentHistoryRecord.isRunEnded(status.runStatus)) {
      if (status.recordType ==
              PumpBasalSegmentHistoryRecord.recordTypePercentTemp ||
          status.recordType ==
              PumpBasalSegmentHistoryRecord.recordTypeRateTemp) {
        // run=0 仅表示分段记录已闭合；窗口未结束时仍保持临时运行态。
        if (await PumpRuntimeTempBasalStore.isActiveAt(_pumpSn, epochMs)) {
          return;
        }
        await PumpRuntimeTempBasalStore.clearRunning(_pumpSn);
        await _refreshLiveFromIndexedStandardBasal(_pumpSn);
      } else if (status.recordType ==
          PumpBasalSegmentHistoryRecord.recordTypeStandard) {
        if (!await PumpRuntimeTempBasalStore.isActiveAt(_pumpSn, epochMs)) {
          await PumpRuntimeTempBasalStore.clearRunning(_pumpSn);
        }
      }
      return;
    }
    final startMs = status.startTime.epochMillis;
    final endMs = status.endTime.epochMillis > startMs
        ? status.endTime.epochMillis
        : 0;
    switch (status.recordType) {
      case PumpBasalSegmentHistoryRecord.recordTypePercentTemp:
        final restoredStd = await _resolveStandardBaseRate(
          startMs > 0 ? startMs : epochMs,
        );
        await PumpRuntimeTempBasalStore.savePercentRunning(
          pumpSn: _pumpSn,
          startMs: startMs > 0 ? startMs : epochMs,
          endMs: endMs,
          percent: status.percent,
          restoredStdRate: restoredStd,
          tempRate: status.rateUnitsPerHour > 0
              ? status.rateUnitsPerHour
              : (restoredStd * status.percent / 100).toDouble(),
        );
        break;
      case PumpBasalSegmentHistoryRecord.recordTypeRateTemp:
        final restoredStd = await _resolveStandardBaseRate(
          startMs > 0 ? startMs : epochMs,
        );
        await PumpRuntimeTempBasalStore.saveAbsoluteRunning(
          pumpSn: _pumpSn,
          startMs: startMs > 0 ? startMs : epochMs,
          endMs: endMs,
          restoredStdRate: restoredStd,
          tempRate: status.rateUnitsPerHour,
        );
        break;
      case PumpBasalSegmentHistoryRecord.recordTypeStandard:
        await PumpRuntimeTempBasalStore.clearRunning(_pumpSn);
        break;
    }
  }

  Future<void> _applyBasalSegmentLiveStatus(PumpBasalSegmentStatus status) async {
    if (_pumpSn.isEmpty) {
      return;
    }
    if (_syncSession.isCollecting) {
      _syncSession.markBasalSegmentStatusReceived();
    }

    final epochMs = _pumpClockEpochMs > 0
        ? _pumpClockEpochMs
        : DateTime.now().millisecondsSinceEpoch;

    if (await _isStaleStandardSegmentDuringTemp(status, epochMs)) {
      LogUtil().logI(
        tag: _tag,
        msg: '0x02b3 ignore stale standard segment while temp basal active',
      );
      await _refreshLiveFromIndexedStandardBasal(_pumpSn);
      _completeBasalSegmentQueryIfPending();
      return;
    }

    final snapshot = await PumpBasalSegmentLiveRate.resolveForPump(
      pumpSn: _pumpSn,
      status: status,
      epochMs: epochMs,
    );
    final effectiveStatus = snapshot.status;

    await _syncRuntimeTempBasalFromSegment(effectiveStatus, epochMs);

    await PumpLiveStatusStore.saveBasalSegmentLiveStatus(
      _pumpSn,
      effectiveStatus,
    );
    LogUtil().logI(tag: _tag, msg: '0x02b3 live basal: $snapshot');

    if (snapshot.isDelivering && snapshot.rateUnitsPerHour >= 0) {
      await PumpLiveStatusStore.patchCurrentBasal(
        _pumpSn,
        snapshot.rateUnitsPerHour,
      );
    } else {
      await PumpLiveStatusStore.clearCurrentBasal(_pumpSn);
    }

    if (!_syncSession.isCollecting) {
      await PumpStatusUploader.onBasalSegmentLiveRate(
        pumpSn: _pumpSn,
        pumpMac: _pumpMac,
      );
    }

    final saved = await PumpBasalSegmentRecordPersist.saveBasalSegmentStatus(
      pumpSn: _pumpSn,
      status: effectiveStatus,
    );
    if (saved) {
      await PumpBasalSegmentRecordPersist.reconcileStoredOverlaps(_pumpSn);
    }
    _completeBasalSegmentQueryIfPending();
    EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
  }

  Future<void> _emitBasicStatus(PumpBasicStatus status) async {
    if (_pumpSn.isNotEmpty) {
      await PumpLiveStatusStore.saveBasicStatus(
        _pumpSn,
        status,
        updateCurrentBasal: false,
      );
    }
    final pumpTime = _formatPumpTimeForDisplay();
    final liveBasal = _pumpSn.isNotEmpty
        ? await PumpBasalSegmentLiveRate.resolveDisplayRateForPump(_pumpSn)
        : -1.0;
    final event = <String, dynamic>{
      'type': 'basicStatus',
      'pumpSN': _pumpSn,
      'pumpMac': _pumpMac,
      'battery': status.batteryPercent,
      'remainingDosage': status.insulinRemainUnits,
      'totalDosage': status.dailyTotalUnits,
      'pumpTime': pumpTime,
    };
    if (liveBasal >= 0) {
      event['currentBasal'] = liveBasal;
    }
    await _repository.saveBasicStatus(event);
    if (_pumpSn.isNotEmpty) {
      await PumpStatusUploader.onBasicStatusReceived(
        pumpSn: _pumpSn,
        pumpMac: _pumpMac,
        status: status,
        pumpTime: pumpTime,
      );
    }
    EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
  }

  /// 保留 §0x0264 响应处理，便于日后切回权威模式；当前仅记录日志。
  Future<void> _emitCurrentBasalRate(PumpCurrentBasalRate live) async {
    if (_pumpSn.isEmpty) {
      return;
    }
    LogUtil().logD(
      tag: _tag,
      msg: '0x0264 received (备用，未写入 live 缓存): $live',
    );
    // 切回 §0x0264 权威时可恢复 applyAuthoritativeLiveStatus / patchCurrentBasal 逻辑。
  }

  String _formatPumpTimeForDisplay() {
    return _pumpClockEpochMs > 0
        ? MyDateUtil.formatyDateMdHmss(
            DateTime.fromMillisecondsSinceEpoch(_pumpClockEpochMs),
          )
        : MyDateUtil.formatyDateMdHmss(DateTime.now());
  }

  Future<void> _onBasalProfileSetResult(
    PumpBasalProfileSetResult result,
  ) async {
    LogUtil().logI(tag: _tag, msg: 'basal profile set ack: $result');
    final pending = _basalProfileSetCompleter;
    if (pending != null && !pending.isCompleted) {
      pending.complete(result);
    }
    if (_pumpSn.isEmpty) {
      _pendingBasalProfileSave = null;
      return;
    }
    if (result.isSuccess && _pendingBasalProfileSave != null) {
      final profile = PumpBasalProfile(_pendingBasalProfileSave!);
      await PumpLiveStatusStore.saveBasalProfile(_pumpSn, profile);
      await _patchCurrentBasalFromProfile(profile);
      // 界面当前基础率以 §0x02B3 为准；下发后主动刷新分段状态，避免等周期同步。
      final refreshed = await queryBasalSegmentStatus();
      if (!refreshed) {
        EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
      }
    }
    _pendingBasalProfileSave = null;
  }

  Future<void> _patchCurrentBasalFromProfile(PumpBasalProfile profile) async {
    if (_pumpSn.isEmpty) {
      return;
    }
    final epochMs = _pumpClockEpochMs > 0
        ? _pumpClockEpochMs
        : DateTime.now().millisecondsSinceEpoch;
    final rate = profile.rateAtEpochMs(epochMs);
    await PumpLiveStatusStore.patchCurrentBasal(_pumpSn, rate);
    LogUtil().logI(
      tag: _tag,
      msg: 'patch currentBasal from profile slot rate=$rate epochMs=$epochMs',
    );
  }

  Future<void> _onPresetBolusReceived(
    int cmd,
    PumpPresetBolusConfig config,
  ) async {
    if (cmd == PumpConstants.cmdSetPresetBolus) {
      LogUtil().logI(
        tag: _tag,
        msg: 'preset bolus set ack: options=0x'
            '${PumpProtocolUtil.formatByteHex(config.setOptionsFlag)} '
            'result=0x${PumpProtocolUtil.formatByteHex(config.setResultFlag)}',
      );
      final pending = _presetBolusSetCompleter;
      if (pending != null && !pending.isCompleted) {
        pending.complete(config);
      }
    }
    if (_pumpSn.isEmpty) {
      return;
    }
    if (cmd == PumpConstants.cmdGetPresetBolus ||
        (cmd == PumpConstants.cmdSetPresetBolus && config.isSetSuccess)) {
      await PumpLiveStatusStore.savePresetBolus(_pumpSn, config);
      EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
    }
  }

  Future<void> _onInfusionControlResult(
    PumpInfusionControlResult result,
  ) async {
    LogUtil().logI(tag: _tag, msg: 'infusion control ack: $result');
    final requestedPause = _pendingInfusionControlPauseRequest;
    _pendingInfusionControlPauseRequest = null;
    final pending = _infusionControlCompleter;
    if (pending != null && !pending.isCompleted) {
      pending.complete(result);
    }
    if (_pumpSn.isEmpty || !result.accepted) {
      return;
    }
    if (result.isAwaitingPumpConfirm && requestedPause == false) {
      // 恢复需泵端二次确认：ack 里 paused 仍为 1，勿据此覆盖本地暂停态。
      LogUtil().logI(
        tag: _tag,
        msg: 'infusion resume awaiting pump confirm, keep paused until 0x0303',
      );
      return;
    }
    final existing = await PumpLiveStatusStore.getDeliveryStatus(_pumpSn);
    final deliveryStatus = PumpDeliveryStatus(
      status: result.paused ? 1 : 0,
      squareWaveSwitch: existing?.squareWaveSwitch ?? 0,
    );
    await PumpLiveStatusStore.saveDeliveryStatus(_pumpSn, deliveryStatus);
    if (result.isExecuted || result.isAwaitingPumpConfirm) {
      if (result.paused) {
        await PumpRuntimePauseStore.savePaused(
          _pumpSn,
          PumpDateUtils.truncateEpochToMinute(
            DateTime.now().millisecondsSinceEpoch,
          ),
        );
      } else {
        final pauseStartMs = await PumpRuntimePauseStore.getPauseStartMs(_pumpSn);
        final resumeMs = PumpDateUtils.truncateEpochToMinute(
          DateTime.now().millisecondsSinceEpoch,
        );
        if (pauseStartMs > 0 && resumeMs > pauseStartMs) {
          await PumpRuntimePauseStore.saveCompletedPauseGap(
            _pumpSn,
            pauseStartMs,
            resumeMs,
          );
        }
        await PumpRuntimePauseStore.clearPaused(_pumpSn);
      }
      await PumpDisplayStatus.applyForPump(_pumpSn);
      EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
      return;
    }
    if (result.errorCode == 0xF2 || result.errorCode == 0xF5) {
      await PumpInfusionPauseCoordinator.onDeliveryStatusReceived(
        pumpSn: _pumpSn,
        pumpMac: _pumpMac,
        status: deliveryStatus,
      );
    }
  }

  String _formatWallTime(PumpWallTime time) {
    if (time.epochMillis <= 0) {
      return MyDateUtil.formatyDateMdHmss(DateTime.now());
    }
    return MyDateUtil.formatyDateMdHmss(
      DateTime.fromMillisecondsSinceEpoch(time.epochMillis),
    );
  }
}
