import 'dart:async';

import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

import '../compose/pump_basal_segment_record_persist.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_profile.dart';
import '../model/pump_basal_segment_history_record.dart';
import '../model/pump_basal_segment_status.dart';
import '../model/pump_basic_status.dart';
import '../model/pump_current_basal_rate.dart';
import '../model/pump_bolus_indexed_history_record.dart';
import '../model/pump_business_data.dart';
import '../model/pump_delivery_status.dart';
import '../model/pump_history_stream_ack.dart';
import '../model/pump_parser_support_models.dart';
import '../model/pump_settings_modification_history_record.dart';
import '../protocol/pump_protocol_util.dart';
import 'package:ecare_health_flutter/pump/common/storage/pump_bind_time_helper.dart';
import '../storage/pump_live_status_store.dart';
import '../storage/pump_runtime_pause_store.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';

/// 重连同步会话：串行拉取期间累积应答，结束后批量落库基础率分段。
class PumpReconnectSyncSession {
  PumpReconnectSyncSession._();
  static final PumpReconnectSyncSession instance = PumpReconnectSyncSession._();

  static const String _tag = 'PumpSyncSession';

  /// 设为 true 可切回 §0x0264 作为 live 缓存权威来源。
  static const bool use0264LiveStatusAuthority = false;

  bool _collecting = false;
  String _pumpSn = '';
  String _pumpMac = '';

  PumpBasicStatus? _basicStatus;
  PumpDeliveryStatus? _deliveryStatus;
  bool _basalSegmentStatusReceived = false;

  final List<PumpBasalSegmentHistoryRecord> _basalSegmentHistory = [];
  final List<PumpSettingsModificationHistoryRecord> _settingsMods = [];
  final List<PumpBolusIndexedHistoryRecord> _bolusHistory = [];

  void begin(String pumpSn, String pumpMac) {
    if (_collecting) {
      LogUtil().logW(
        tag: _tag,
        msg: 'sync session begin ignored: already collecting sn=$pumpSn',
      );
      return;
    }
    resetPayload();
    _collecting = true;
    _pumpSn = pumpSn;
    _pumpMac = pumpMac;
    LogUtil().logI(tag: _tag, msg: 'sync session begin sn=$pumpSn');
  }

  void cancel() {
    _collecting = false;
    resetPayload();
  }

  bool get isCollecting => _collecting;

  void markBasalSegmentStatusReceived() {
    if (_collecting) {
      _basalSegmentStatusReceived = true;
    }
  }

  bool get wasBasalSegmentStatusReceived => _basalSegmentStatusReceived;

  /// 实时 0x0303 边沿到达时刷新会话内输注态。
  void patchDeliveryStatus(PumpDeliveryStatus status) {
    if (_collecting) {
      _deliveryStatus = status;
    }
  }

  String get pumpSn => _pumpSn;

  String get pumpMac => _pumpMac;

  PumpBasicStatus? get basicStatus => _basicStatus;

  PumpDeliveryStatus? get deliveryStatus => _deliveryStatus;

  /// 处于同步采集期时返回 true，调用方应跳过按条写入基础率点。
  bool onBusinessData(PumpBusinessData business) {
    if (!_collecting) {
      return false;
    }
    switch (business.kind) {
      case PumpBusinessKind.basicStatus:
        if (business.payload is PumpBasicStatus) {
          _basicStatus = business.payload as PumpBasicStatus;
          if (_pumpSn.isNotEmpty) {
            unawaited(
              PumpLiveStatusStore.saveBasicStatus(
                _pumpSn,
                _basicStatus!,
                updateCurrentBasal: false,
              ),
            );
          }
        }
        break;
      case PumpBusinessKind.currentBasalRate:
        if (use0264LiveStatusAuthority &&
            business.payload is PumpCurrentBasalRate &&
            _pumpSn.isNotEmpty) {
          final live = business.payload as PumpCurrentBasalRate;
          if (live.hasFullMetrics) {
            _basicStatus = live.toBasicStatus();
          }
          unawaited(_applyLiveStatusFrom0264(_pumpSn, live));
        }
        break;
      case PumpBusinessKind.deliveryStatus:
        if (business.payload is PumpDeliveryStatus) {
          _deliveryStatus = business.payload as PumpDeliveryStatus;
          if (_pumpSn.isNotEmpty) {
            unawaited(
              PumpLiveStatusStore.saveDeliveryStatus(_pumpSn, _deliveryStatus!),
            );
          }
        }
        break;
      case PumpBusinessKind.basalProfile:
        if (business.payload is PumpBasalProfile && _pumpSn.isNotEmpty) {
          unawaited(
            PumpLiveStatusStore.saveBasalProfile(
              _pumpSn,
              business.payload as PumpBasalProfile,
            ),
          );
        }
        break;
      case PumpBusinessKind.presetBolus:
        if (business.payload is PumpPresetBolusConfig && _pumpSn.isNotEmpty) {
          unawaited(
            PumpLiveStatusStore.savePresetBolus(
              _pumpSn,
              business.payload as PumpPresetBolusConfig,
            ),
          );
        }
        break;
      case PumpBusinessKind.basalSegmentStatus:
        if (business.payload is PumpBasalSegmentStatus) {
          markBasalSegmentStatusReceived();
        }
        break;
      case PumpBusinessKind.historyStreamAck:
        if (business.payload is PumpHistoryStreamAck) {
          _collectStreamAck(business.payload as PumpHistoryStreamAck);
        }
        break;
      default:
        break;
    }
    return true;
  }

  void _collectStreamAck(PumpHistoryStreamAck ack) {
    if (!ack.hasRecords) {
      return;
    }
    for (final rec in ack.records) {
      if (rec is PumpBasalSegmentHistoryRecord) {
        _basalSegmentHistory.add(rec);
      } else if (rec is PumpSettingsModificationHistoryRecord) {
        _settingsMods.add(rec);
        _applyInfusionSettingsModToSession(rec);
      } else if (rec is PumpBolusIndexedHistoryRecord) {
        _bolusHistory.add(rec);
      }
      // 索引推进由 UtouchPumpService.historyStreamAck 统一处理，避免重复更新与双份日志。
    }
  }

  /// 同步采集到暂停/恢复设置修改记录时，立即刷新会话内输注态，避免 finish 仍用陈旧 0x0303。
  void _applyInfusionSettingsModToSession(
    PumpSettingsModificationHistoryRecord rec,
  ) {
    if (_pumpSn.isEmpty) {
      return;
    }
    final eventMs = rec.time.epochMillis > 0
        ? PumpDateUtils.truncateEpochToMinute(rec.time.epochMillis)
        : PumpDateUtils.truncateEpochToMinute(
            DateTime.now().millisecondsSinceEpoch,
          );
    if (PumpProtocolUtil.isInfusionResumeSettingsMod(
      rec.flag,
      rec.controlAction,
    )) {
      _deliveryStatus = _deliveryStatusForRunning();
      unawaited(_finalizeResumeFromSettingsMod(eventMs));
      LogUtil().logI(
        tag: _tag,
        msg: 'collect settingsMod RESUME index=${rec.historyIndex}',
      );
      return;
    }
    if (PumpProtocolUtil.isInfusionPauseSettingsMod(
      rec.flag,
      rec.controlAction,
    )) {
      _deliveryStatus = _deliveryStatusForPaused();
      if (eventMs > 0) {
        unawaited(PumpRuntimePauseStore.savePaused(_pumpSn, eventMs));
      }
      unawaited(
        PumpLiveStatusStore.saveDeliveryStatus(_pumpSn, _deliveryStatus!),
      );
      LogUtil().logI(
        tag: _tag,
        msg: 'collect settingsMod PAUSE index=${rec.historyIndex}',
      );
    }
  }

  PumpDeliveryStatus _deliveryStatusForRunning() {
    return PumpDeliveryStatus(
      status: 0,
      squareWaveSwitch: _deliveryStatus?.squareWaveSwitch ?? 0,
    );
  }

  PumpDeliveryStatus _deliveryStatusForPaused() {
    return PumpDeliveryStatus(
      status: 1,
      squareWaveSwitch: _deliveryStatus?.squareWaveSwitch ?? 0,
    );
  }

  Future<void> _finalizeResumeFromSettingsMod(int eventMs) async {
    final pauseStartMs = await PumpRuntimePauseStore.getPauseStartMs(_pumpSn);
    if (pauseStartMs > 0 && eventMs > pauseStartMs) {
      await PumpRuntimePauseStore.saveCompletedPauseGap(
        _pumpSn,
        pauseStartMs,
        eventMs,
      );
    }
    await PumpRuntimePauseStore.clearPaused(_pumpSn);
    final delivery = _deliveryStatus ?? _deliveryStatusForRunning();
    await PumpLiveStatusStore.saveDeliveryStatus(_pumpSn, delivery);
  }

  Future<PumpSyncComposeResult> finishAndCompose() async {
    final result = PumpSyncComposeResult();
    if (!_collecting) {
      return result;
    }
    _collecting = false;
    if (_pumpSn.isEmpty) {
      resetPayload();
      return result;
    }

    LogUtil().logI(
      tag: _tag,
      msg: 'sync session finish basalSegment=${_basalSegmentHistory.length} '
          'settings=${_settingsMods.length} bolus=${_bolusHistory.length}',
    );

    final liveDelivery = await PumpLiveStatusStore.getDeliveryStatus(_pumpSn);
    if (liveDelivery != null) {
      _deliveryStatus = liveDelivery;
    }

    final bindMs = await PumpBindTimeHelper.resolveBindTimeMs(_pumpSn);
    final settingsCopy = List<PumpSettingsModificationHistoryRecord>.from(
      _settingsMods,
    );
    await _syncRuntimePauseBeforeCompose(settingsCopy, bindMs);
    await _prepareLocalBasalAfterSync(settingsCopy, result);

    result.basalSegmentSaved =
        await PumpBasalSegmentRecordPersist.saveBasalSegmentIndexedBatch(
      pumpSn: _pumpSn,
      records: List<PumpBasalSegmentHistoryRecord>.from(_basalSegmentHistory),
      skipRunningWhenStatusReceived: _basalSegmentStatusReceived,
    );
    result.bolusRecords = List<PumpBolusIndexedHistoryRecord>.from(
      _bolusHistory,
    );

    resetPayload();
    return result;
  }

  Future<void> _syncRuntimePauseBeforeCompose(
    List<PumpSettingsModificationHistoryRecord> records,
    int bindMs,
  ) async {
    final lastInfusion = _findLastInfusionControlMod(records);
    if (lastInfusion != null) {
      if (PumpProtocolUtil.isInfusionPauseSettingsMod(
            lastInfusion.flag,
            lastInfusion.controlAction,
          ) &&
          _deliveryStatus != null &&
          _deliveryStatus!.paused) {
        final pauseMs = lastInfusion.time.epochMillis;
        if (pauseMs > 0) {
          await PumpRuntimePauseStore.savePaused(
            _pumpSn,
            PumpDateUtils.truncateEpochToMinute(pauseMs),
          );
        }
      } else if (PumpProtocolUtil.isInfusionResumeSettingsMod(
        lastInfusion.flag,
        lastInfusion.controlAction,
      )) {
        final resumeMs = PumpDateUtils.truncateEpochToMinute(
          lastInfusion.time.epochMillis,
        );
        final pauseStartMs = await PumpRuntimePauseStore.getPauseStartMs(
          _pumpSn,
        );
        if (pauseStartMs > 0 && resumeMs > pauseStartMs) {
          await PumpRuntimePauseStore.saveCompletedPauseGap(
            _pumpSn,
            pauseStartMs,
            resumeMs,
          );
        }
        await PumpRuntimePauseStore.clearPaused(_pumpSn);
        _deliveryStatus = _deliveryStatusForRunning();
        await PumpLiveStatusStore.saveDeliveryStatus(_pumpSn, _deliveryStatus!);
      }
      return;
    }
    if (_deliveryStatus != null &&
        _deliveryStatus!.paused &&
        !(await PumpRuntimePauseStore.isPaused(_pumpSn))) {
      final pauseMs = bindMs > 0
          ? bindMs
          : PumpDateUtils.truncateEpochToMinute(
              DateTime.now().millisecondsSinceEpoch,
            );
      await PumpRuntimePauseStore.savePaused(_pumpSn, pauseMs);
    }
  }

  Future<void> _prepareLocalBasalAfterSync(
    List<PumpSettingsModificationHistoryRecord> settingsMods,
    PumpSyncComposeResult scratch,
  ) async {
    final lastInfusion = _findLastInfusionControlMod(settingsMods);
    final resumeMs = _resolveResumeMs(lastInfusion);
    if (resumeMs > 0) {
      await _applyInfusionResumeAt(resumeMs);
      _deliveryStatus = _deliveryStatusForRunning();
      await PumpLiveStatusStore.saveDeliveryStatus(_pumpSn, _deliveryStatus!);
      return;
    }
    if (!(await PumpRuntimePauseStore.isPaused(_pumpSn)) &&
        _deliveryStatus != null &&
        _deliveryStatus!.paused) {
      _deliveryStatus = _deliveryStatusForRunning();
      await PumpLiveStatusStore.saveDeliveryStatus(_pumpSn, _deliveryStatus!);
      return;
    }
    if (_deliveryStatus != null && _deliveryStatus!.paused) {
      final pauseMs = await _resolvePauseStartMs(lastInfusion);
      if (pauseMs > 0) {
        await DBUtil().deletePumpBasalAfter(_pumpSn, pauseMs);
        await PumpRuntimePauseStore.savePaused(_pumpSn, pauseMs);
        scratch.basalTrimmedForPause = true;
      }
      return;
    }
    if (await PumpRuntimePauseStore.isPaused(_pumpSn)) {
      await _applyInfusionResumeAt(
        PumpDateUtils.truncateEpochToMinute(
          DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }
  }

  Future<void> _applyInfusionResumeAt(int resumeMs) async {
    final pauseStartMs = await PumpRuntimePauseStore.getPauseStartMs(_pumpSn);
    if (pauseStartMs > 0 && resumeMs > pauseStartMs) {
      await PumpRuntimePauseStore.saveCompletedPauseGap(
        _pumpSn,
        pauseStartMs,
        resumeMs,
      );
    }
    await PumpRuntimePauseStore.clearPaused(_pumpSn);
  }

  Future<int> _resolvePauseStartMs(
    PumpSettingsModificationHistoryRecord? lastInfusion,
  ) async {
    if (lastInfusion != null &&
        lastInfusion.time.epochMillis > 0 &&
        PumpProtocolUtil.isInfusionPauseSettingsMod(
          lastInfusion.flag,
          lastInfusion.controlAction,
        )) {
      return PumpDateUtils.truncateEpochToMinute(lastInfusion.time.epochMillis);
    }
    if (await PumpRuntimePauseStore.isPaused(_pumpSn)) {
      return PumpRuntimePauseStore.getPauseStartMs(_pumpSn);
    }
    return 0;
  }

  int _resolveResumeMs(PumpSettingsModificationHistoryRecord? lastInfusion) {
    if (lastInfusion != null &&
        lastInfusion.time.epochMillis > 0 &&
        PumpProtocolUtil.isInfusionResumeSettingsMod(
          lastInfusion.flag,
          lastInfusion.controlAction,
        )) {
      return PumpDateUtils.truncateEpochToMinute(lastInfusion.time.epochMillis);
    }
    return 0;
  }

  PumpSettingsModificationHistoryRecord? _findLastInfusionControlMod(
    List<PumpSettingsModificationHistoryRecord> records,
  ) {
    PumpSettingsModificationHistoryRecord? last;
    var lastMs = 0;
    for (final record in records) {
      if (!PumpProtocolUtil.isInfusionControlSettingsMod(
        record.flag,
        record.controlAction,
      )) {
        continue;
      }
      final ms = record.time.epochMillis;
      if (ms >= lastMs) {
        lastMs = ms;
        last = record;
      }
    }
    return last;
  }

  void resetPayload() {
    _basicStatus = null;
    _deliveryStatus = null;
    _basalSegmentStatusReceived = false;
    _basalSegmentHistory.clear();
    _settingsMods.clear();
    _bolusHistory.clear();
    _pumpSn = '';
    _pumpMac = '';
  }

  /// 保留 §0x0264 → live 缓存写入逻辑；由 [use0264LiveStatusAuthority] 控制是否启用。
  static Future<void> _applyLiveStatusFrom0264(
    String pumpSn,
    PumpCurrentBasalRate live,
  ) async {
    if (live.hasFullMetrics) {
      await PumpLiveStatusStore.applyAuthoritativeLiveStatus(
        pumpSn,
        live.toBasicStatus(),
      );
      return;
    }
    if (live.rateUnitsPerHour >= 0) {
      await PumpLiveStatusStore.patchCurrentBasal(
        pumpSn,
        live.rateUnitsPerHour,
      );
    }
  }
}

class PumpSyncComposeResult {
  int basalSegmentSaved = 0;
  List<PumpBolusIndexedHistoryRecord> bolusRecords = [];
  bool basalTrimmedForPause = false;
}
