import 'dart:math';

import 'package:flutter/material.dart';

/// 支持「自动换行 + 同行按宽度比例分配」或「固定列数等宽网格」的通用选项布局。
///
/// 当 [columnsPerRow] 不为 null 时：按固定列数分行，每格等宽（适合对话选项题）。
/// 否则：
/// - 先根据 [estimatedItemWidth] 预估每个选项宽度，尽量将更多选项放入同一行；
/// - 同一行内按预估宽度进行比例分配（短项更窄，长项更宽）；
/// - 某行仅 1 个选项时，按自然宽度显示。
class EvenlyDistributedWrappedOptions<T> extends StatelessWidget {
  const EvenlyDistributedWrappedOptions({
    super.key,
    required this.items,
    required this.itemBuilder,
    required this.estimatedItemWidth,
    this.horizontalSpacing = 8,
    this.verticalSpacing = 8,
    this.columnsPerRow,
  });

  /// 待布局的数据列表。
  final List<T> items;

  /// 每个选项的 UI 构建器。
  final Widget Function(T item) itemBuilder;

  /// 预估单项宽度（用于分行计算），单位与布局一致（逻辑像素）。
  final double Function(T item) estimatedItemWidth;

  /// 同一行内选项间距。
  final double horizontalSpacing;

  /// 行与行之间的间距。
  final double verticalSpacing;

  /// 固定每行列数；设置后每格等宽，末行不足列数时仍保持与上行相同格宽。
  final int? columnsPerRow;

  /// 对话选项题列数。
  /// - 默认（非剂量）：固定 3 列一行三排（末行不足 3 个仍保持格宽）。
  /// - 剂量 [drug_dose_select]：4 个时 2×2，其余规则见实现。
  static int columnsForChoiceCount(
    int count, {
    bool isDoseSelect = false,
  }) {
    if (!isDoseSelect) {
      return 3;
    }
    return 2;
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    if (columnsPerRow != null && columnsPerRow! > 0) {
      return _buildFixedColumnGrid(context);
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width;
        final List<List<T>> rows = _splitItemsIntoRows(items, maxWidth);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: List<Widget>.generate(rows.length, (int rowIndex) {
            final List<T> row = rows[rowIndex];
            final bool singleItemRow = row.length == 1;
            final double? previousRowMinChipWidth =
                singleItemRow ? _nearestPreviousRowMinChipWidth(rows, rowIndex, maxWidth) : null;
            return Padding(
              padding: EdgeInsets.only(
                bottom: rowIndex == rows.length - 1 ? 0 : verticalSpacing,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: List<Widget>.generate(row.length, (int index) {
                  final Widget child = Padding(
                    padding: EdgeInsets.only(
                      right: index == row.length - 1 ? 0 : horizontalSpacing,
                    ),
                    child: itemBuilder(row[index]),
                  );
                  if (singleItemRow) {
                    if (previousRowMinChipWidth != null) {
                      final double singleRequiredWidth =
                          estimatedItemWidth(row[index]);
                      return SizedBox(
                        width: max(previousRowMinChipWidth, singleRequiredWidth),
                        child: child,
                      );
                    }
                    return child;
                  }
                  final int flex = _flexForItem(row[index]);
                  return Expanded(flex: flex, child: child);
                }),
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildFixedColumnGrid(BuildContext context) {
    final int cols = columnsPerRow!;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width;
        final double cellWidth =
            (maxWidth - (cols - 1) * horizontalSpacing) / cols;
        final List<List<T>> rows = <List<T>>[];
        for (int i = 0; i < items.length; i += cols) {
          rows.add(
            items.sublist(i, min(i + cols, items.length)),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: List<Widget>.generate(rows.length, (int rowIndex) {
            final List<T> row = rows[rowIndex];
            return Padding(
              padding: EdgeInsets.only(
                bottom: rowIndex == rows.length - 1 ? 0 : verticalSpacing,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: List<Widget>.generate(row.length, (int index) {
                  return Padding(
                    padding: EdgeInsets.only(
                      right: index == row.length - 1 ? 0 : horizontalSpacing,
                    ),
                    child: SizedBox(
                      width: cellWidth,
                      child: itemBuilder(row[index]),
                    ),
                  );
                }),
              ),
            );
          }),
        );
      },
    );
  }

  List<List<T>> _splitItemsIntoRows(List<T> options, double maxWidth) {
    final List<List<T>> rows = <List<T>>[];
    List<T> currentRow = <T>[];
    double currentWidth = 0;
    for (final T option in options) {
      final double optionWidth = estimatedItemWidth(option);
      final double nextWidth = currentRow.isEmpty
          ? optionWidth
          : currentWidth + horizontalSpacing + optionWidth;
      final List<T> trialRow = <T>[...currentRow, option];
      final bool canStaySameRow = currentRow.isEmpty ||
          (nextWidth <= maxWidth &&
              _canRenderWithoutInternalWrap(trialRow, maxWidth));
      if (!canStaySameRow && currentRow.isNotEmpty) {
        rows.add(currentRow);
        currentRow = <T>[option];
        currentWidth = optionWidth;
      } else {
        currentRow.add(option);
        currentWidth = nextWidth;
      }
    }
    if (currentRow.isNotEmpty) {
      rows.add(currentRow);
    }
    return rows;
  }

  bool _canRenderWithoutInternalWrap(List<T> row, double maxWidth) {
    if (row.isEmpty) return true;
    final int count = row.length;
    final double available = maxWidth - (count - 1) * horizontalSpacing;
    if (available <= 0) return false;
    final List<int> flexes = row.map(_flexForItem).toList(growable: false);
    final int totalFlex = flexes.fold<int>(0, (a, b) => a + b);
    if (totalFlex <= 0) return false;
    for (int i = 0; i < row.length; i++) {
      final double allocatedWidth = available * flexes[i] / totalFlex;
      final double allocatedChipWidth =
          allocatedWidth - (i == row.length - 1 ? 0 : horizontalSpacing);
      final double requiredWidth = estimatedItemWidth(row[i]);
      if (allocatedChipWidth + 0.5 < requiredWidth) {
        return false;
      }
    }
    return true;
  }

  double? _nearestPreviousRowMinChipWidth(
    List<List<T>> rows,
    int rowIndex,
    double maxWidth,
  ) {
    for (int i = rowIndex - 1; i >= 0; i--) {
      final List<T> row = rows[i];
      if (row.length <= 1) continue;
      final double? minWidth = _rowMinChipWidth(row, maxWidth);
      if (minWidth != null) {
        return minWidth;
      }
    }
    return null;
  }

  double? _rowMinChipWidth(List<T> row, double maxWidth) {
    if (row.length <= 1) return null;
    final int count = row.length;
    final double available = maxWidth - (count - 1) * horizontalSpacing;
    if (available <= 0) return null;
    final List<int> flexes = row.map(_flexForItem).toList(growable: false);
    final int totalFlex = flexes.fold<int>(0, (a, b) => a + b);
    if (totalFlex <= 0) return null;
    double minChipWidth = double.infinity;
    for (int i = 0; i < row.length; i++) {
      final double allocatedWidth = available * flexes[i] / totalFlex;
      final double chipWidth =
          allocatedWidth - (i == row.length - 1 ? 0 : horizontalSpacing);
      minChipWidth = min(minChipWidth, chipWidth);
    }
    return minChipWidth.isFinite ? minChipWidth : null;
  }

  int _flexForItem(T item) {
    final double w = estimatedItemWidth(item);
    return max(1, (w / 10).round());
  }
}
