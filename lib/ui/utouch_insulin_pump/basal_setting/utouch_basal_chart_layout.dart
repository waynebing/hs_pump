import 'dart:math' as math;

/// 基础率柱图宽度：优先按时长比例；窄段不低于 [minSegmentWidth]。
/// 保底宽度无法同时放下时改为按比例铺满 [totalWidth]，避免分页图右侧溢出。
abstract final class UtouchBasalChartLayout {
  /// 计算各段展示宽度（之和为 [totalWidth]）。
  static List<double> segmentDisplayWidths({
    required double totalWidth,
    required List<int> flexMinutes,
    required double minSegmentWidth,
  }) {
    final count = flexMinutes.length;
    if (count == 0 || totalWidth <= 0) {
      return const [];
    }
    final totalFlex =
        flexMinutes.fold<int>(0, (sum, flex) => sum + math.max(1, flex));
    if (totalFlex <= 0) {
      return _snapToTotalWidth(
        List.filled(count, totalWidth / count),
        totalWidth,
      );
    }

    final proportional = List<double>.generate(
      count,
      (i) => totalWidth * math.max(1, flexMinutes[i]) / totalFlex,
    );
    if (proportional.every((w) => w >= minSegmentWidth)) {
      return _snapToTotalWidth(proportional, totalWidth);
    }

    // 每段保底宽度之和已超过容器：按时长比例铺满，避免分页图右侧溢出。
    if (count * minSegmentWidth > totalWidth + 0.5) {
      return _snapToTotalWidth(proportional, totalWidth);
    }

    final clamped = List.filled(count, false);
    final widths = List<double>.filled(count, minSegmentWidth);

    for (var pass = 0; pass < count; pass++) {
      var fixedWidth = 0.0;
      var remainingFlex = 0;
      for (var i = 0; i < count; i++) {
        if (clamped[i]) {
          fixedWidth += minSegmentWidth;
        } else {
          remainingFlex += math.max(1, flexMinutes[i]);
        }
      }

      final remainingWidth = totalWidth - fixedWidth;
      if (remainingWidth <= 0 || remainingFlex == 0) {
        return _snapToTotalWidth(proportional, totalWidth);
      }

      var clampedMore = false;
      for (var i = 0; i < count; i++) {
        if (clamped[i]) {
          continue;
        }
        final width =
            remainingWidth * math.max(1, flexMinutes[i]) / remainingFlex;
        if (width < minSegmentWidth) {
          clamped[i] = true;
          clampedMore = true;
        } else {
          widths[i] = width;
        }
      }
      if (!clampedMore) {
        break;
      }
    }

    for (var i = 0; i < count; i++) {
      if (clamped[i]) {
        widths[i] = minSegmentWidth;
      }
    }
    return _snapToTotalWidth(widths, totalWidth);
  }

  /// 把浮点舍入误差收到最后一段，保证各段宽度之和等于 [totalWidth]。
  static List<double> _snapToTotalWidth(List<double> widths, double totalWidth) {
    if (widths.isEmpty) {
      return widths;
    }
    final snapped = List<double>.from(widths);
    var used = 0.0;
    for (var i = 0; i < snapped.length - 1; i++) {
      used += snapped[i];
    }
    snapped[snapped.length - 1] = math.max(0, totalWidth - used);
    return snapped;
  }

  static double contentWidth(List<double> segmentWidths) {
    if (segmentWidths.isEmpty) {
      return 0;
    }
    return segmentWidths.fold(0.0, (sum, width) => sum + width);
  }
}
