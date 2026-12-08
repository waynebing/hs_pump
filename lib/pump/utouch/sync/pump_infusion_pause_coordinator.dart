import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/utouch/persistence/utouch_pump_record_repository.dart';

import '../compose/pump_basal_timeline_composer.dart';
import '../model/pump_delivery_status.dart';
import '../model/pump_settings_modification_history_record.dart';
import '../protocol/pump_protocol_util.dart';
import '../execution/pump_execution_uploader.dart';
import '../status/pump_status_uploader.dart';
import '../storage/pump_display_status.dart';
import '../storage/pump_live_status_store.dart';
import '../storage/pump_runtime_pause_store.dart';
import '../sync/pump_reconnect_sync_session.dart';
import '../sync/pump_sync_runner.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';

/// 暂停/恢复输注实时协调（对齐 cgm_dev [PumpInfusionPauseCoordinator]）。
///
/// 0x0303 边沿 → 全量重同步 → 合成基础率；连接不可用时直接裁剪本地基础率。
abstract final class PumpInfusionPauseCoordinator {
  static const String _tag = 'PumpInfusionPauseCoord';

  static PumpSyncRunner? _syncRunner;
  static PumpReconnectSyncSession? _syncSession;
  static UtouchPumpChannel? _channel;

  static void bind({
    required PumpSyncRunner syncRunner,
    required PumpReconnectSyncSession syncSession,
    required UtouchPumpChannel channel,
  }) {
    _syncRunner = syncRunner;
    _syncSession = syncSession;
    _channel = channel;
  }

  /// §4.4.3.7 设置修改（暂停/恢复输注），连接期间实时上报。
  static Future<void> onSettingsModRecord({
    required String pumpSn,
    required String pumpMac,
    required PumpSettingsModificationHistoryRecord record,
  }) async {
    if (pumpSn.isEmpty || (_syncSession?.isCollecting ?? false)) {
      return;
    }
    final eventMs = _resolveEventMs(record);
    if (PumpProtocolUtil.isInfusionPauseSettingsMod(
      record.flag,
      record.controlAction,
    )) {
      LogUtil().logI(
        tag: _tag,
        msg: 'settingsMod PAUSE at '
            '${PumpDateUtils.convertDate(eventMs, PumpDateUtils.yMdHms)} '
            'index=${record.historyIndex}',
      );
      await _onPauseResumeEdge(
        pumpSn: pumpSn,
        pumpMac: pumpMac,
        eventMs: eventMs,
        pauseEdge: true,
        deliveryStatus: await _deliveryStatusForPaused(true, pumpSn),
      );
      return;
    }
    if (PumpProtocolUtil.isInfusionResumeSettingsMod(
      record.flag,
      record.controlAction,
    )) {
      LogUtil().logI(
        tag: _tag,
        msg: 'settingsMod RESUME at '
            '${PumpDateUtils.convertDate(eventMs, PumpDateUtils.yMdHms)} '
            'index=${record.historyIndex}',
      );
      await _onPauseResumeEdge(
        pumpSn: pumpSn,
        pumpMac: pumpMac,
        eventMs: eventMs,
        pauseEdge: false,
        deliveryStatus: await _deliveryStatusForPaused(false, pumpSn),
      );
    }
  }

  /// 0x0303 输注状态主动上报/查询应答：检测暂停/恢复边沿。
  static Future<void> onDeliveryStatusReceived({
    required String pumpSn,
    required String pumpMac,
    required PumpDeliveryStatus status,
  }) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await PumpLiveStatusStore.saveDeliveryStatus(pumpSn, status);
    final wasPaused = await PumpRuntimePauseStore.wasDeliveryPaused(pumpSn);
    await PumpRuntimePauseStore.saveDeliveryPaused(pumpSn, status.paused);
    final collecting = _syncSession?.isCollecting ?? false;

    if (status.paused && !wasPaused) {
      final pauseMs = PumpDateUtils.truncateEpochToMinute(
        DateTime.now().millisecondsSinceEpoch,
      );
      LogUtil().logI(
        tag: _tag,
        msg: 'deliveryStatus -> PAUSE at '
            '${MyDateUtil.formatyDateMdHmss(DateTime.fromMillisecondsSinceEpoch(pauseMs))}',
      );
      if (collecting) {
        await PumpRuntimePauseStore.savePaused(pumpSn, pauseMs);
        _syncSession?.patchDeliveryStatus(status);
        _syncRunner?.queueResyncAfterCurrent();
        EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
        return;
      }
      await _onPauseResumeEdge(
        pumpSn: pumpSn,
        pumpMac: pumpMac,
        eventMs: pauseMs,
        pauseEdge: true,
        deliveryStatus: status,
      );
      return;
    }

    if (!status.paused && wasPaused) {
      final resumeMs = PumpDateUtils.truncateEpochToMinute(
        DateTime.now().millisecondsSinceEpoch,
      );
      LogUtil().logI(
        tag: _tag,
        msg: 'deliveryStatus -> RESUME at '
            '${MyDateUtil.formatyDateMdHmss(DateTime.fromMillisecondsSinceEpoch(resumeMs))}',
      );
      if (collecting) {
        await PumpRuntimePauseStore.clearPaused(pumpSn);
        _syncSession?.patchDeliveryStatus(status);
        await PumpDisplayStatus.applyForPump(pumpSn);
        _syncRunner?.queueResyncAfterCurrent();
        EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
        return;
      }
      await _onPauseResumeEdge(
        pumpSn: pumpSn,
        pumpMac: pumpMac,
        eventMs: resumeMs,
        pauseEdge: false,
        deliveryStatus: status,
      );
      return;
    }

    if (!collecting) {
      if (!status.paused && await PumpRuntimePauseStore.isPaused(pumpSn)) {
        await PumpRuntimePauseStore.clearPaused(pumpSn);
      }
      if (status.paused && !(await PumpRuntimePauseStore.isPaused(pumpSn))) {
        final pauseMs = PumpDateUtils.truncateEpochToMinute(
          DateTime.now().millisecondsSinceEpoch,
        );
        await PumpRuntimePauseStore.savePaused(pumpSn, pauseMs);
      }
      await PumpDisplayStatus.applyForPump(pumpSn);
      await PumpStatusUploader.onDeliveryStatusSnapshot(
        pumpSn: pumpSn,
        pumpMac: pumpMac,
        status: status,
      );
      EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
    }
  }

  static Future<void> _onPauseResumeEdge({
    required String pumpSn,
    required String pumpMac,
    required int eventMs,
    required bool pauseEdge,
    required PumpDeliveryStatus deliveryStatus,
  }) async {
    final sessionReady = await (_channel?.isSessionReady() ?? Future.value(false));
    if (sessionReady) {
      if (pauseEdge && eventMs > 0) {
        await PumpRuntimePauseStore.savePaused(pumpSn, eventMs);
      } else if (!pauseEdge) {
        final pauseStartMs = await PumpRuntimePauseStore.getPauseStartMs(pumpSn);
        if (pauseStartMs > 0 && eventMs > pauseStartMs) {
          await PumpRuntimePauseStore.saveCompletedPauseGap(
            pumpSn,
            pauseStartMs,
            eventMs,
          );
        }
        await PumpRuntimePauseStore.clearPaused(pumpSn);
      }
      await PumpLiveStatusStore.saveDeliveryStatus(pumpSn, deliveryStatus);
      LogUtil().logI(
        tag: _tag,
        msg: 'infusion ${pauseEdge ? 'PAUSE' : 'RESUME'} during connection '
            '-> sync pump data first',
      );
      await _syncRunner?.startOrQueueForInfusionChange();
      await PumpDisplayStatus.applyForPump(pumpSn);
      await PumpStatusUploader.reportDeliveryStateNow(
        pumpSn: pumpSn,
        pumpMac: pumpMac,
        deliveryStatus: deliveryStatus,
      );
      EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
      return;
    }
    if (pauseEdge) {
      await _applyPauseDirect(pumpSn, eventMs);
    } else {
      await _applyResumeDirect(
        pumpSn: pumpSn,
        pumpMac: pumpMac,
        resumeMs: eventMs,
        deliveryStatus: deliveryStatus,
      );
    }
    await PumpStatusUploader.reportDeliveryStateNow(
      pumpSn: pumpSn,
      pumpMac: pumpMac,
      deliveryStatus: deliveryStatus,
    );
    EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
  }

  static Future<void> _applyPauseDirect(String pumpSn, int pauseMs) async {
    pauseMs = PumpDateUtils.truncateEpochToMinute(pauseMs);
    if (pauseMs <= 0) {
      return;
    }
    if (await PumpRuntimePauseStore.isPaused(pumpSn)) {
      final existing = await PumpRuntimePauseStore.getPauseStartMs(pumpSn);
      if (existing > 0 && existing <= pauseMs) {
        return;
      }
    }
    await DBUtil().deletePumpBasalAfter(pumpSn, pauseMs);
    await PumpRuntimePauseStore.savePaused(pumpSn, pauseMs);
    await PumpDisplayStatus.applyForPump(pumpSn);
    LogUtil().logI(
      tag: _tag,
      msg: 'infusion pause applied at '
          '${PumpDateUtils.convertDate(pauseMs, PumpDateUtils.yMdHms)}',
    );
  }

  static Future<void> _applyResumeDirect({
    required String pumpSn,
    required String pumpMac,
    required int resumeMs,
    PumpDeliveryStatus? deliveryStatus,
  }) async {
    resumeMs = PumpDateUtils.truncateEpochToMinute(resumeMs);
    if (!(await PumpRuntimePauseStore.isPaused(pumpSn))) {
      await PumpDisplayStatus.applyForPump(pumpSn);
      return;
    }
    final pauseStartMs = await PumpRuntimePauseStore.getPauseStartMs(pumpSn);
    if (pauseStartMs > 0 && resumeMs > pauseStartMs) {
      await PumpRuntimePauseStore.saveCompletedPauseGap(
        pumpSn,
        pauseStartMs,
        resumeMs,
      );
    }
    await PumpRuntimePauseStore.clearPaused(pumpSn);
    await PumpDisplayStatus.applyForPump(pumpSn);
    LogUtil().logI(
      tag: _tag,
      msg: 'infusion resume at '
          '${PumpDateUtils.convertDate(resumeMs, PumpDateUtils.yMdHms)}',
    );
    await _composeBasalAfterResume(
      pumpSn: pumpSn,
      pumpMac: pumpMac,
      deliveryStatus: deliveryStatus,
    );
  }

  /// 未连接泵时的兜底：恢复输注后从恢复时刻起补齐基础率记录。
  static Future<void> _composeBasalAfterResume({
    required String pumpSn,
    required String pumpMac,
    PumpDeliveryStatus? deliveryStatus,
  }) async {
    final basic = await PumpLiveStatusStore.getBasicStatus(pumpSn);
    final profile = await PumpLiveStatusStore.getBasalProfile(pumpSn);
    final delivery =
        deliveryStatus ?? await PumpLiveStatusStore.getDeliveryStatus(pumpSn);
    final result = await PumpBasalTimelineComposer.compose(
      pumpSn: pumpSn,
      pumpMac: pumpMac,
      basicStatus: basic,
      currentProfile: profile,
      profileMods: const [],
      tempBasalHistory: const [],
      percentTempBasal: null,
      absoluteTempBasal: null,
      settingsMods: const [],
      deliveryStatus: delivery,
    );
    if (result.saved <= 0 || result.records.isEmpty) {
      LogUtil().logI(tag: _tag, msg: 'composeBasalAfterResume: no new records');
      return;
    }
    await UtouchPumpRecordRepository.instance.saveBasalRecords({
      'type': 'basalRecords',
      'pumpSN': pumpSn,
      'composeFromMs': result.composeFromMs,
      'replaceFromCompose': true,
      'records': result.records.map((r) => r.toSaveMap()).toList(),
    });
    LogUtil().logI(
      tag: _tag,
      msg: 'composeBasalAfterResume saved=${result.saved}',
    );
    await PumpExecutionUploader.uploadPendingForPump(pumpSn);
  }

  static int _resolveEventMs(PumpSettingsModificationHistoryRecord record) {
    var eventMs = record.time.epochMillis;
    if (eventMs <= 0) {
      eventMs = DateTime.now().millisecondsSinceEpoch;
    }
    return PumpDateUtils.truncateEpochToMinute(eventMs);
  }

  static Future<PumpDeliveryStatus> _deliveryStatusForPaused(
    bool paused,
    String pumpSn,
  ) async {
    final existing = await PumpLiveStatusStore.getDeliveryStatus(pumpSn);
    final squareWave = existing?.squareWaveSwitch ?? 0;
    return PumpDeliveryStatus(
      status: paused ? 1 : 0,
      squareWaveSwitch: squareWave,
    );
  }
}
