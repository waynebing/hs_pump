import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

import 'package:ecare_health_flutter/pump/common/storage/pump_bind_time_helper.dart';
import '../storage/pump_runtime_pause_store.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';

/// 本地基础率时间轴空洞检测（按墙上时钟，不按下标）。
abstract final class PumpBasalSegmentGapDetector {
  static const String _tag = 'PumpBasalGapDetect';

  /// 检测窗口。
  static const Duration lookback = Duration(hours: 24);

  /// 小于该间隔视为分钟截断/同步抖动，不算空洞。
  static const Duration minGap = Duration(minutes: 2);

  /// 若近 [lookback] 内存在需补的空洞，返回首个空洞描述；否则 null。
  static Future<({int startMs, int endMs})?> findGapInRecentWindow(
    String pumpSn, {
    int? nowMs,
  }) async {
    if (pumpSn.isEmpty) {
      return null;
    }
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final bindMs = await PumpBindTimeHelper.resolveBindTimeMs(pumpSn);
    var windowStart = now - lookback.inMilliseconds;
    if (bindMs > 0 && bindMs > windowStart) {
      windowStart = bindMs;
    }
    windowStart = PumpDateUtils.truncateEpochToMinute(windowStart);
    final windowEnd = PumpDateUtils.truncateEpochToMinute(now);
    if (windowEnd <= windowStart) {
      return null;
    }

    final rows = await DBUtil().getPumpBasal(pumpSn);
    final coverage = <({int startMs, int endMs})>[];
    for (final row in rows) {
      final start = PumpDateUtils.parseRecordEpochMs(row.startTime);
      final end = PumpDateUtils.parseRecordEpochMs(row.endTime);
      if (start <= 0 || end <= 0 || end <= start) {
        continue;
      }
      final clippedStart = start > windowStart ? start : windowStart;
      final clippedEnd = end < windowEnd ? end : windowEnd;
      if (clippedEnd > clippedStart) {
        coverage.add((startMs: clippedStart, endMs: clippedEnd));
      }
    }

    final merged = _mergeIntervals(coverage);
    final pauseGaps = await _pauseIntervals(pumpSn, windowStart, windowEnd);
    final hole = _firstUncoveredHole(
      windowStart: windowStart,
      windowEnd: windowEnd,
      coverage: merged,
      excluded: pauseGaps,
      minGapMs: minGap.inMilliseconds,
    );
    if (hole == null) {
      LogUtil().logI(
        tag: _tag,
        msg: 'no basal gap in ${lookback.inHours}h sn=$pumpSn '
            'segments=${merged.length}',
      );
      return null;
    }
    LogUtil().logW(
      tag: _tag,
      msg: 'basal gap in ${lookback.inHours}h sn=$pumpSn '
          'hole=${_fmt(hole.startMs)}~${_fmt(hole.endMs)} '
          '(${((hole.endMs - hole.startMs) / 60000).toStringAsFixed(1)} min)',
    );
    return hole;
  }

  static Future<List<({int startMs, int endMs})>> _pauseIntervals(
    String pumpSn,
    int windowStart,
    int windowEnd,
  ) async {
    final out = <({int startMs, int endMs})>[];
    final completed = await PumpRuntimePauseStore.loadCompletedPauseGaps(
      pumpSn,
      windowStart,
      windowEnd,
    );
    for (final gap in completed) {
      final start = gap.$1 > windowStart ? gap.$1 : windowStart;
      final end = gap.$2 < windowEnd ? gap.$2 : windowEnd;
      if (end > start) {
        out.add((startMs: start, endMs: end));
      }
    }
    if (await PumpRuntimePauseStore.isPaused(pumpSn)) {
      final pauseStart = await PumpRuntimePauseStore.getPauseStartMs(pumpSn);
      final start = pauseStart > windowStart ? pauseStart : windowStart;
      if (windowEnd > start) {
        out.add((startMs: start, endMs: windowEnd));
      }
    }
    return _mergeIntervals(out);
  }

  static List<({int startMs, int endMs})> _mergeIntervals(
    List<({int startMs, int endMs})> raw,
  ) {
    if (raw.isEmpty) {
      return const [];
    }
    final sorted = [...raw]..sort((a, b) => a.startMs.compareTo(b.startMs));
    final out = <({int startMs, int endMs})>[];
    var cur = sorted.first;
    for (var i = 1; i < sorted.length; i++) {
      final next = sorted[i];
      if (next.startMs <= cur.endMs) {
        cur = (
          startMs: cur.startMs,
          endMs: next.endMs > cur.endMs ? next.endMs : cur.endMs,
        );
      } else {
        out.add(cur);
        cur = next;
      }
    }
    out.add(cur);
    return out;
  }

  static ({int startMs, int endMs})? _firstUncoveredHole({
    required int windowStart,
    required int windowEnd,
    required List<({int startMs, int endMs})> coverage,
    required List<({int startMs, int endMs})> excluded,
    required int minGapMs,
  }) {
    var cursor = windowStart;
    final events = <({int startMs, int endMs})>[
      ...coverage,
      ...excluded,
    ];
    final covered = _mergeIntervals(events);
    for (final iv in covered) {
      if (iv.startMs - cursor >= minGapMs) {
        return (startMs: cursor, endMs: iv.startMs);
      }
      if (iv.endMs > cursor) {
        cursor = iv.endMs;
      }
    }
    if (windowEnd - cursor >= minGapMs) {
      return (startMs: cursor, endMs: windowEnd);
    }
    return null;
  }

  static String _fmt(int epochMs) {
    if (epochMs <= 0) {
      return '-';
    }
    return DateTime.fromMillisecondsSinceEpoch(epochMs).toString();
  }
}
