import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/common/persistence/pump_record_repository.dart';

import '../compose/pump_basal_segment_record_persist.dart';
import '../execution/pump_execution_record_builder.dart';
import '../execution/pump_execution_uploader.dart';
import '../model/pump_basal_segment_history_record.dart';
import '../model/pump_bolus_indexed_history_record.dart';
import '../model/pump_business_data.dart';
import '../model/pump_history_index_summary.dart';
import '../model/pump_history_stream_ack.dart';
import '../model/pump_wall_time.dart';
import '../protocol/pump_constants.dart';
import '../protocol/pump_protocol_util.dart';
import 'package:ecare_health_flutter/pump/common/storage/pump_bind_time_helper.dart';
import '../storage/pump_history_index_store.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_byte_util.dart';
import 'pump_indexed_history_handler.dart';

enum _IncrementalStep { basalSegment, bolus, finished }

/// 收到 0x0283 后与本地 index 比较，增量拉取基础率分段与大剂量历史。
class PumpHistoryIndexIncrementalSync {
  PumpHistoryIndexIncrementalSync._({
    UtouchPumpChannel? channel,
  }) : _channel = channel ?? UtouchPumpChannel.instance;

  static final PumpHistoryIndexIncrementalSync instance =
      PumpHistoryIndexIncrementalSync._();

  static const String _tag = 'PumpHistIdxSync';

  /// 增量基础率分段落库后由 [UtouchPumpService] 注入：补查 §5.10 `0x02B3`。
  /// 返回 true 表示已触发实时刷新（调用方无需再发 UI 刷新）。
  static Future<bool> Function(String pumpSn, int savedCount)?
      onBasalSegmentsPersisted;

  final UtouchPumpChannel _channel;

  _IncrementalStep _step = _IncrementalStep.finished;
  bool _running = false;
  bool _collecting = false;
  bool _fetchBasal = false;
  bool _fetchBolus = false;
  String _pumpSn = '';
  String _pumpMac = '';

  final List<PumpBasalSegmentHistoryRecord> _basalSegmentHistory = [];
  final List<PumpBolusIndexedHistoryRecord> _bolusHistory = [];

  bool get isRunning => _running;

  bool get isCollecting => _collecting;

  void cancel() {
    _running = false;
    _collecting = false;
    _step = _IncrementalStep.finished;
    _resetPayload();
  }

  /// 对齐 cgm_dev [PumpSyncManager.onTempBasalInfusionStarted]：临时基础率开始后按 index 补拉分段历史。
  Future<void> pullBasalSegmentOnDemand({
    required String pumpSn,
    required String pumpMac,
    bool fullSyncRunning = false,
  }) async {
    if (pumpSn.isEmpty) {
      return;
    }
    if (!await _channel.isSessionReady()) {
      LogUtil().logW(
        tag: _tag,
        msg: 'temp basal pull skip: session not ready',
      );
      return;
    }
    if (fullSyncRunning) {
      LogUtil().logI(
        tag: _tag,
        msg: 'temp basal pull skip: full sync running',
      );
      return;
    }
    if (_running) {
      LogUtil().logI(
        tag: _tag,
        msg: 'temp basal pull skip: incremental already running at $_step',
      );
      return;
    }

    _basalSegmentHistory.clear();
    _bolusHistory.clear();
    _pumpSn = pumpSn;
    _pumpMac = pumpMac;
    _running = true;
    _collecting = true;
    _fetchBasal = true;
    _fetchBolus = false;
    _step = _IncrementalStep.basalSegment;
    LogUtil().logI(
      tag: _tag,
      msg: 'temp basal infusion -> pull basal segment history',
    );
    await _dispatchCurrentStep();
  }

  Future<void> onHistoryIndexReceived({
    required String pumpSn,
    required String pumpMac,
    required PumpHistoryIndexSummary summary,
    required bool fullSyncRunning,
  }) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await PumpHistoryIndexStore.applyPumpHistoryIndexSummary(pumpSn, summary);

    if (!await _channel.isSessionReady()) {
      LogUtil().logW(tag: _tag, msg: '0x0283 skip fetch: session not ready');
      return;
    }
    if (fullSyncRunning) {
      LogUtil().logI(tag: _tag, msg: '0x0283 skip fetch: full sync running');
      return;
    }
    if (_running) {
      LogUtil().logI(
        tag: _tag,
        msg: '0x0283 skip fetch: incremental already running at $_step',
      );
      return;
    }

    final localBasal = await PumpHistoryIndexStore.resolveLastSavedIndex(
      pumpSn,
      PumpProtocolUtil.indexTypeBasalSegment,
    );
    final localBolus = await PumpHistoryIndexStore.getLastSavedIndex(
      pumpSn,
      PumpProtocolUtil.indexTypeBolus,
    );
    _fetchBasal = PumpHistoryIndexStore.hasNewRecords(
      summary.basalSegmentCount,
      localBasal,
    );
    _fetchBolus = PumpHistoryIndexStore.hasNewRecords(
      summary.bolusCount,
      localBolus,
    );

    if (!_fetchBasal && !_fetchBolus) {
      LogUtil().logI(
        tag: _tag,
        msg: '0x0283 no delta basal pump=${summary.basalSegmentCount} '
            'local=$localBasal bolus pump=${summary.bolusCount} local=$localBolus',
      );
      return;
    }

    _basalSegmentHistory.clear();
    _bolusHistory.clear();
    _pumpSn = pumpSn;
    _pumpMac = pumpMac;
    _running = true;
    _collecting = true;
    _step =
        _fetchBasal ? _IncrementalStep.basalSegment : _IncrementalStep.bolus;
    LogUtil().logI(
      tag: _tag,
      msg: '0x0283 delta fetch basal=$_fetchBasal '
          '(pump=${summary.basalSegmentCount} local=$localBasal) '
          'bolus=$_fetchBolus (pump=${summary.bolusCount} local=$localBolus)',
    );
    await _dispatchCurrentStep();
  }

  void onBusinessData(PumpBusinessData business) {
    if (!_collecting || business.kind != PumpBusinessKind.historyStreamAck) {
      return;
    }
    if (business.payload is! PumpHistoryStreamAck) {
      return;
    }
    _collectStreamAck(business.payload as PumpHistoryStreamAck);
  }

  void _collectStreamAck(PumpHistoryStreamAck ack) {
    if (!ack.hasRecords) {
      return;
    }
    for (final rec in ack.records) {
      if (rec is PumpBasalSegmentHistoryRecord) {
        _basalSegmentHistory.add(rec);
      } else if (rec is PumpBolusIndexedHistoryRecord) {
        _bolusHistory.add(rec);
      }
      // 索引推进由 UtouchPumpService.historyStreamAck 统一处理。
    }
  }

  Future<void> onHostCommandFinished(int completedCmd16) async {
    if (!_running || _step == _IncrementalStep.finished) {
      return;
    }
    if (completedCmd16 != PumpConstants.cmdQueryHistoryFromIndex) {
      return;
    }
    LogUtil().logI(tag: _tag, msg: '0x0293 host cmd finished at step=$_step');
    await _advanceAfterStepDone();
  }

  Future<void> _advanceAfterStepDone() async {
    if (_step == _IncrementalStep.basalSegment) {
      if (_fetchBolus) {
        _step = _IncrementalStep.bolus;
        await _dispatchCurrentStep();
      } else {
        await _finishAll();
      }
      return;
    }
    if (_step == _IncrementalStep.bolus) {
      await _finishAll();
    }
  }

  Future<void> _dispatchCurrentStep() async {
    if (!await _channel.isSessionReady()) {
      LogUtil().logW(tag: _tag, msg: 'incremental dispatch abort: session lost');
      cancel();
      return;
    }
    switch (_step) {
      case _IncrementalStep.basalSegment:
        final start = await PumpHistoryIndexStore.getQueryStartIndex(
          _pumpSn,
          PumpProtocolUtil.indexTypeBasalSegment,
        );
        final localLast = await PumpHistoryIndexStore.resolveLastSavedIndex(
          _pumpSn,
          PumpProtocolUtil.indexTypeBasalSegment,
        );
        LogUtil().logI(
          tag: _tag,
          msg: 'incremental -> basal segment from $start (localLast=$localLast)',
        );
        await _sendIndexedHistory(PumpProtocolUtil.indexTypeBasalSegment, start);
        break;
      case _IncrementalStep.bolus:
        final start = await PumpHistoryIndexStore.getNextStartIndex(
          _pumpSn,
          PumpProtocolUtil.indexTypeBolus,
        );
        final localLast = await PumpHistoryIndexStore.getLastSavedIndex(
          _pumpSn,
          PumpProtocolUtil.indexTypeBolus,
        );
        LogUtil().logI(
          tag: _tag,
          msg: 'incremental -> bolus from $start (localLast=$localLast)',
        );
        await _sendIndexedHistory(PumpProtocolUtil.indexTypeBolus, start);
        break;
      case _IncrementalStep.finished:
        await _finishAll();
        break;
    }
  }

  Future<void> _sendIndexedHistory(int historyType, int start) async {
    final payload = PumpProtocolUtil.buildHistoryFromIndex(historyType, start);
    await _channel.sendCommand(
      cmd: PumpConstants.cmdQueryHistoryFromIndex,
      payloadHex: PumpByteUtil.bytesToHexString(payload),
    );
  }

  Future<void> _finishAll() async {
    _running = false;
    _collecting = false;
    _step = _IncrementalStep.finished;

    final sn = _pumpSn;
    final fetchedBasal = _fetchBasal;
    final segments =
        List<PumpBasalSegmentHistoryRecord>.from(_basalSegmentHistory);
    final boluses = List<PumpBolusIndexedHistoryRecord>.from(_bolusHistory);
    _resetPayload();

    if (sn.isEmpty) {
      return;
    }

    LogUtil().logI(
      tag: _tag,
      msg: 'incremental done basalSegment=${segments.length} '
          'bolus=${boluses.length}',
    );

    var refreshed = false;
    var uiRefreshedByLiveQuery = false;

    if (fetchedBasal && segments.isNotEmpty) {
      final saved = await PumpBasalSegmentRecordPersist.saveBasalSegmentIndexedBatch(
        pumpSn: sn,
        records: segments,
      );
      if (saved > 0) {
        refreshed = true;
        final hook = onBasalSegmentsPersisted;
        if (hook != null) {
          uiRefreshedByLiveQuery = await hook(sn, saved);
        }
      }
      await PumpBasalSegmentRecordPersist.reconcileStoredOverlaps(sn);
      await DBUtil().dedupeStandardBasalSameEndAndRate(sn);
    }

    if (boluses.isNotEmpty) {
      final records = <Map<String, dynamic>>[];
      for (final r in boluses) {
        if (!await PumpIndexedHistoryHandler.shouldPersistBolusIndexed(sn, r)) {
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
            sn,
            PumpProtocolUtil.indexTypeBolus,
            r.historyIndex,
          );
        }
      }
      if (records.isNotEmpty) {
        await PumpRecordRepository.instance.saveBolusRecords({
          'type': 'bolusRecords',
          'pumpSN': sn,
          'records': records,
        });
        refreshed = true;
      }
    }

    if (refreshed) {
      await PumpBindTimeHelper.purgeLocalRecordsBeforeBind(sn);
      await PumpExecutionUploader.uploadPendingForPump(sn);
      if (!uiRefreshedByLiveQuery) {
        EventBus().emit(EventBusName.UTOUCH_PUMP_DATA_REFRESH);
      }
    }
  }

  void _resetPayload() {
    _basalSegmentHistory.clear();
    _bolusHistory.clear();
    _fetchBasal = false;
    _fetchBolus = false;
    _pumpSn = '';
    _pumpMac = '';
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
