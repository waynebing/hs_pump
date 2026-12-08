import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/utouch/model/pump_history_index_summary.dart';
import 'package:ecare_health_flutter/pump/utouch/protocol/pump_history_index_types.dart';

/// 联影泵：按 pumpSN 保存各类型历史记录已同步的最大 index（用于 0x0293 增量拉取）。
abstract final class PumpHistoryIndexStore {
  static const String _tag = 'PumpHistoryIndex';
  static const String _keyPrefix = 'utouch_pump_hist_idx_v1_';
  static const String _keyPumpMaxPrefix = 'utouch_pump_hist_pumpmax_v1_';

  /// 与 [PumpHistoryIndexTypes.recordIndexUnset] 相同，保留便于现有调用。
  static const int recordIndexUnset = PumpHistoryIndexTypes.recordIndexUnset;

  /// 与 [PumpHistoryIndexTypes.invalidSentinel] 相同。
  static const int invalidHistoryIndexSentinel = PumpHistoryIndexTypes.invalidSentinel;

  /// 非空表示该 SN 正在做重连全量历史拉取（从 0 起，且不从 DB 回填游标）。
  static String _forceFromZeroPumpSn = '';

  static String _key(String pumpSn, int historyType) => '$_keyPrefix${pumpSn}_$historyType';

  static String _pumpMaxKey(String pumpSn, int historyType) => '$_keyPumpMaxPrefix${pumpSn}_$historyType';

  static Future<void> applyPumpHistoryIndexSummary(
    String pumpSn,
    PumpHistoryIndexSummary summary,
  ) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await _reconcileTypeOnPumpSummary(
      pumpSn,
      PumpHistoryIndexTypes.basalTemp,
      summary.tempBasalCount,
    );
    await _reconcileTypeOnPumpSummary(
      pumpSn,
      PumpHistoryIndexTypes.bolus,
      summary.bolusCount,
    );
    await _reconcileTypeOnPumpSummary(
      pumpSn,
      PumpHistoryIndexTypes.alarm,
      summary.alarmCount,
    );
    await _reconcileTypeOnPumpSummary(
      pumpSn,
      PumpHistoryIndexTypes.dailyTotal,
      summary.dailyTotalCount,
    );
    await _reconcileTypeOnPumpSummary(
      pumpSn,
      PumpHistoryIndexTypes.resetFill,
      summary.resetFillCount,
    );
    await _reconcileTypeOnPumpSummary(
      pumpSn,
      PumpHistoryIndexTypes.basalSegment,
      summary.basalSegmentCount,
    );
  }

  static Future<void> _reconcileTypeOnPumpSummary(
    String pumpSn,
    int historyType,
    int pumpMaxIndex,
  ) async {
    if (pumpMaxIndex < 0) {
      return;
    }
    await _savePumpReportedMaxIndex(pumpSn, historyType, pumpMaxIndex);
    final localSynced = await getLastSavedIndex(pumpSn, historyType);
    if (localSynced > pumpMaxIndex) {
      await _clearLastSavedIndex(pumpSn, historyType);
      LogUtil().logW(
        tag: _tag,
        msg: '0x0283 reset invalid local index sn=$pumpSn '
            'type=${PumpHistoryIndexTypes.label(historyType)} '
            'local=$localSynced pumpMax=$pumpMaxIndex',
      );
    }
  }

  /// 重连全量拉取：清游标并从 0 拉历史；不删本地库，避免已上报数据再标 needUpload。
  ///
  /// 开启后 [resolveLastSavedIndex] 不再用 DB recordIndex 抬游标，直到
  /// [endReconnectFullHistoryPull]。
  static Future<void> beginReconnectFullHistoryPull(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await clearForPump(pumpSn);
    _forceFromZeroPumpSn = pumpSn;
    LogUtil().logI(
      tag: _tag,
      msg: 'begin reconnect full history pull sn=$pumpSn (indexes cleared, keep DB)',
    );
  }

  static void endReconnectFullHistoryPull({String reason = 'done'}) {
    if (_forceFromZeroPumpSn.isEmpty) {
      return;
    }
    LogUtil().logI(
      tag: _tag,
      msg: 'end reconnect full history pull sn=$_forceFromZeroPumpSn reason=$reason',
    );
    _forceFromZeroPumpSn = '';
  }

  static bool get isReconnectFullHistoryPullActive => _forceFromZeroPumpSn.isNotEmpty;

  static Future<int> getNextStartIndex(String pumpSn, int historyType) async {
    final last = await resolveLastSavedIndex(pumpSn, historyType);
    if (last < 0) {
      return 0;
    }
    final next = last + 1;
    return next > 0x7fffffff ? 0x7fffffff : next;
  }

  /// §4.4.2：基础率分段从 last 起查（非 last+1）。
  static Future<int> getQueryStartIndex(String pumpSn, int historyType) async {
    final last = await resolveLastSavedIndex(pumpSn, historyType);
    if (last < 0) {
      return 0;
    }
    return last > 0x7fffffff ? 0x7fffffff : last;
  }

  static Future<int> resolveLastSavedIndex(
    String pumpSn,
    int historyType,
  ) async {
    var last = await getLastSavedIndex(pumpSn, historyType);
    if (pumpSn.isEmpty) {
      return last;
    }
    // 重连全量：禁止用 DB 最大 index 把游标抬回去，否则 from 又会停在旧值。
    if (_forceFromZeroPumpSn == pumpSn) {
      return last;
    }
    if (historyType == PumpHistoryIndexTypes.basalSegment) {
      final fromDb = await DBUtil().getLatestBasalSegmentHistoryIndex(pumpSn);
      if (fromDb > last) {
        await LocalStorage.save(_key(pumpSn, historyType), '$fromDb');
        LogUtil().logI(
          tag: _tag,
          msg: 'index synced from db -> $fromDb sn=$pumpSn '
              'type=${PumpHistoryIndexTypes.label(historyType)}',
        );
        last = fromDb;
      }
    }
    return last;
  }

  static Future<int> getLastSavedIndex(String pumpSn, int historyType) async {
    if (pumpSn.isEmpty) {
      return -1;
    }
    final raw = await LocalStorage.get(_key(pumpSn, historyType));
    if (raw == null || raw.isEmpty) {
      return -1;
    }
    return int.tryParse(raw) ?? -1;
  }

  static Future<int> getPumpReportedMaxIndex(
    String pumpSn,
    int historyType,
  ) async {
    if (pumpSn.isEmpty) {
      return -1;
    }
    final raw = await LocalStorage.get(_pumpMaxKey(pumpSn, historyType));
    if (raw == null || raw.isEmpty) {
      return -1;
    }
    return int.tryParse(raw) ?? -1;
  }

  static bool hasNewRecords(int pumpMaxIndex, int localLastIndex) {
    if (pumpMaxIndex < 0) {
      return false;
    }
    if (localLastIndex < 0) {
      return true;
    }
    return pumpMaxIndex > localLastIndex;
  }

  static Future<bool> isAcceptableHistoryIndex(
    String pumpSn,
    int historyType,
    int index,
  ) async {
    if (index < 0 || index >= invalidHistoryIndexSentinel) {
      return false;
    }
    final pumpMax = await getPumpReportedMaxIndex(pumpSn, historyType);
    if (pumpMax >= 0 && index > pumpMax) {
      return false;
    }
    return true;
  }

  static Future<({int prev, int index})?> updateMaxIndex(
    String pumpSn,
    int historyType,
    int index, {
    bool logChange = true,
  }) async {
    if (pumpSn.isEmpty || index < 0) {
      return null;
    }
    if (!await isAcceptableHistoryIndex(pumpSn, historyType, index)) {
      return null;
    }
    final prev = await getLastSavedIndex(pumpSn, historyType);
    if (index <= prev) {
      return null;
    }
    await LocalStorage.save(_key(pumpSn, historyType), '$index');
    if (logChange) {
      LogUtil().logI(
        tag: _tag,
        msg: 'sn=$pumpSn type=${PumpHistoryIndexTypes.label(historyType)} '
            'lastIndex $prev -> $index',
      );
    }
    return (prev: prev, index: index);
  }

  static Future<void> clearForPump(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return;
    }
    for (final type in PumpHistoryIndexTypes.allClearTypes) {
      await LocalStorage.save(_key(pumpSn, type), '');
      await LocalStorage.save(_pumpMaxKey(pumpSn, type), '');
    }
  }

  static Future<void> _savePumpReportedMaxIndex(
    String pumpSn,
    int historyType,
    int pumpMaxIndex,
  ) async {
    await LocalStorage.save(
      _pumpMaxKey(pumpSn, historyType),
      '$pumpMaxIndex',
    );
  }

  static Future<void> _clearLastSavedIndex(
    String pumpSn,
    int historyType,
  ) async {
    await LocalStorage.save(_key(pumpSn, historyType), '');
  }
}
