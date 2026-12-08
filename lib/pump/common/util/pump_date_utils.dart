import 'package:intl/intl.dart';

/// 泵时间工具：落库与接口统一使用 [yMdHms]。
abstract final class PumpDateUtils {
  static const String yMdHms = 'yyyy-MM-dd HH:mm:ss';

  static final DateFormat _fmt = DateFormat(yMdHms);

  static int truncateEpochToMinute(int epochMs) {
    if (epochMs <= 0) {
      return epochMs;
    }
    return epochMs - (epochMs % 60000);
  }

  /// 落库用：基础率区间先截断到分钟边界，再格式化为 [yMdHms]（秒为 :00）。
  static String formatEpochToStorage(int epochMs) {
    if (epochMs <= 0) {
      return '';
    }
    return _fmt.format(
      DateTime.fromMillisecondsSinceEpoch(truncateEpochToMinute(epochMs)),
    );
  }

  /// 落库用：epoch 格式化为 [yMdHms]（保留秒）。
  static String formatEpochToSecondStorage(int epochMs) {
    if (epochMs <= 0) {
      return '';
    }
    return _fmt.format(DateTime.fromMillisecondsSinceEpoch(epochMs));
  }

  /// 落库前校验并规范为 [yMdHms]。
  static String formatForStorage(String? time) {
    if (time == null || time.trim().isEmpty) {
      return '';
    }
    final ms = parseRecordEpochMs(time);
    if (ms <= 0) {
      return time.trim();
    }
    return formatEpochToSecondStorage(ms);
  }

  static String convertDate(int epochMs, String pattern) {
    if (epochMs <= 0) {
      return '';
    }
    final fmt = pattern == yMdHms ? _fmt : DateFormat(pattern);
    return fmt.format(DateTime.fromMillisecondsSinceEpoch(epochMs));
  }

  static int parseRecordEpochMs(String? time) {
    if (time == null || time.trim().isEmpty) {
      return 0;
    }
    try {
      return _fmt.parseStrict(time.trim()).millisecondsSinceEpoch;
    } catch (_) {
      return 0;
    }
  }

  /// 大剂量展示/排序时间：优先结束时间（measureEndTime / endTime），无则回退开始时间。
  static String? bolusDisplayTime({
    String? measureTime,
    String? measureEndTime,
    String? endTime,
  }) {
    for (final candidate in [measureEndTime, endTime, measureTime]) {
      if (candidate != null &&
          candidate.trim().isNotEmpty &&
          parseRecordEpochMs(candidate) > 0) {
        return candidate.trim();
      }
    }
    final start = measureTime?.trim();
    return (start != null && start.isNotEmpty) ? start : null;
  }

  /// 基础率展示/排序/分包时间：优先结束时间，无则回退开始时间。
  static String? basalExecutionTime({
    String? startTime,
    String? endTime,
  }) {
    return bolusDisplayTime(measureTime: startTime, endTime: endTime);
  }
}
