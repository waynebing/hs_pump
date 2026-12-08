import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

/// Libre2 蓝牙分钟级血糖修正。
///
/// 规则：收到最新一条数据时，若「上一分钟」相对「上上一分钟→当前」趋势
/// 出现向上/向下尖刺，且满足尖刺幅度条件时，
/// 将上一分钟修正为（上上一分钟 + 当前值）/ 2。
///
/// 尖刺幅度：|当前−上一分钟|≥0.3 **且** |上一分钟−上上一分钟|≥0.3 才修正；
/// 单调上升或下降（上一分钟落在两端点之间）不修正，例如 8.0→7.5→6.0。
class Libre2BluetoothGlucoseCorrector {
  static const String _tag = 'Libre2BleGluCorrector';

  /// 触发上一分钟修正的差值阈值（mmol/L）
  static const double spikeThreshold = 0.3;

  /// 上一分钟是否处于上上一分钟与当前值之间的正常升降趋势上（非尖刺）。
  static bool isPreviousMinuteOnTrend({
    required double previousMinuteValue,
    required double twoMinutesAgoValue,
    required double latestValue,
  }) {
    final double lo = twoMinutesAgoValue < latestValue
        ? twoMinutesAgoValue
        : latestValue;
    final double hi = twoMinutesAgoValue > latestValue
        ? twoMinutesAgoValue
        : latestValue;
    return previousMinuteValue >= lo && previousMinuteValue <= hi;
  }

  /// 判断是否需要修正上一分钟，并返回修正结果；无需修正时返回 null。
  static Libre2MinuteGlucoseCorrectionResult? evaluate({
    required double latestValue,
    required double previousMinuteValue,
    required double twoMinutesAgoValue,
  }) {
    if (latestValue <= 0 || previousMinuteValue <= 0 || twoMinutesAgoValue <= 0) {
      return null;
    }
    if (isPreviousMinuteOnTrend(
      previousMinuteValue: previousMinuteValue,
      twoMinutesAgoValue: twoMinutesAgoValue,
      latestValue: latestValue,
    )) {
      return null;
    }
    final double diffToLatest = (latestValue - previousMinuteValue).abs();
    final double diffToTwoMinutesAgo =
        (previousMinuteValue - twoMinutesAgoValue).abs();
    if (diffToLatest < spikeThreshold || diffToTwoMinutesAgo < spikeThreshold) {
      return null;
    }
    final double corrected = double.parse(
      ((twoMinutesAgoValue + latestValue) / 2).toStringAsFixed(1),
    );
    return Libre2MinuteGlucoseCorrectionResult(
      originalPreviousMinuteValue: previousMinuteValue,
      correctedPreviousMinuteValue: corrected,
      latestValue: latestValue,
      twoMinutesAgoValue: twoMinutesAgoValue,
      diffToLatest: diffToLatest,
      diffToTwoMinutesAgo: diffToTwoMinutesAgo,
    );
  }

  /// 根据最新测量时间推算上一分钟、上上一分钟的 measureTime。
  static ({String previousMinute, String twoMinutesAgo}) measureTimesForCorrection(
    String latestMeasureTime,
  ) {
    final DateTime latest = DateTime.parse(latestMeasureTime);
    final DateTime normalized = latest.copyWith(
      second: 0,
      millisecond: 0,
      microsecond: 0,
    );
    final DateTime previous = normalized.subtract(const Duration(minutes: 1));
    final DateTime twoMinutesAgo = normalized.subtract(const Duration(minutes: 2));
    return (
      previousMinute: MyDateUtil.formatyDateMdHmss(previous),
      twoMinutesAgo: MyDateUtil.formatyDateMdHmss(twoMinutesAgo),
    );
  }

  /// 查询数据库并在需要时修正上一分钟已入库数据。
  static Future<bool> applyPreviousMinuteCorrection({
    required String cgmSN,
    required String latestMeasureTime,
    required double latestValue,
  }) async {
    if (cgmSN.isEmpty || latestMeasureTime.isEmpty || latestValue <= 0) {
      return false;
    }

    final times = measureTimesForCorrection(latestMeasureTime);
    final double previousValue = await DBUtil().getCgmGlucoseValueByMeasureTime(
      cgmSN,
      times.previousMinute,
    );
    final double twoMinutesAgoValue = await DBUtil().getCgmGlucoseValueByMeasureTime(
      cgmSN,
      times.twoMinutesAgo,
    );

    final Libre2MinuteGlucoseCorrectionResult? result = evaluate(
      latestValue: latestValue,
      previousMinuteValue: previousValue,
      twoMinutesAgoValue: twoMinutesAgoValue,
    );
    if (result == null) {
      return false;
    }

    final bool updated = await DBUtil().correctCgmGlucoseValueByMeasureTime(
      cgmSN,
      times.previousMinute,
      result.correctedPreviousMinuteValue,
    );
    if (updated) {
      LogUtil().logI(
        tag: _tag,
        msg: '修正上一分钟血糖 sn=$cgmSN time=${times.previousMinute} '
            '${result.originalPreviousMinuteValue} -> ${result.correctedPreviousMinuteValue} '
            '(latest=$latestValue, twoMinAgo=$twoMinutesAgoValue, '
            'diffToLatest=${result.diffToLatest}, diffToTwoMinAgo=${result.diffToTwoMinutesAgo})',
      );
    }
    return updated;
  }
}

/// 上一分钟血糖修正结果（纯计算，不含数据库字段）。
class Libre2MinuteGlucoseCorrectionResult {
  final double originalPreviousMinuteValue;
  final double correctedPreviousMinuteValue;
  final double latestValue;
  final double twoMinutesAgoValue;
  final double diffToLatest;
  final double diffToTwoMinutesAgo;

  const Libre2MinuteGlucoseCorrectionResult({
    required this.originalPreviousMinuteValue,
    required this.correctedPreviousMinuteValue,
    required this.latestValue,
    required this.twoMinutesAgoValue,
    required this.diffToLatest,
    required this.diffToTwoMinutesAgo,
  });
}
