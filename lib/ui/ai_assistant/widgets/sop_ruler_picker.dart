import 'dart:math' as math;

import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 与三角指针一致（0xFF0166FF）
const Color _kSopRulerAccentBlue = Color(0xFF0166FF);

/// SOP 身高/体重刻度尺：横向铺满，每屏 20 格，一格代表 1；中间竖线为当前值。
class SopRulerPicker extends StatefulWidget {
  const SopRulerPicker({
    super.key,
    required this.min,
    required this.max,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.enabled = true,
    this.showScaleText = false,
  });

  final int min;
  final int max;
  final int value;
  final ValueChanged<int> onChanged;
  final ValueChanged<int>? onChangeEnd;
  final bool enabled;

  /// 主刻度下方显示数值
  final bool showScaleText;

  @override
  State<SopRulerPicker> createState() => _SopRulerPickerState();
}

class _SopRulerPickerState extends State<SopRulerPicker> {
  late ScrollController _controller;
  double _itemWidth = 1;
  bool _syncing = false;
  bool _didInitialScroll = false;
  bool _scrolling = false;

  @override
  void initState() {
    super.initState();
    _controller = ScrollController();
    _controller.addListener(_onScrollTick);
  }

  @override
  void didUpdateWidget(SopRulerPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.min != widget.min || oldWidget.max != widget.max) {
      _didInitialScroll = false;
    }
    if ((oldWidget.value != widget.value ||
            oldWidget.min != widget.min ||
            oldWidget.max != widget.max) &&
        !_syncing &&
        !_scrolling) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scrollToValue(widget.value, animate: false);
      });
    }
  }

  void _onScrollTick() {
    if (_syncing || !_controller.hasClients || _itemWidth <= 0) return;
    final int v = _offsetToValue(_controller.offset);
    if (v != widget.value) {
      widget.onChanged(v);
    }
  }

  int _offsetToValue(double offset) {
    final int v = (offset / _itemWidth + 0.5).floor() + widget.min;
    return v.clamp(widget.min, widget.max);
  }

  void _scrollToValue(int v, {required bool animate}) {
    if (!_controller.hasClients || _itemWidth <= 0) return;
    final int clamped = v.clamp(widget.min, widget.max);
    final double target = (clamped - widget.min) * _itemWidth;
    if ((_controller.offset - target).abs() < 0.5) {
      _syncing = false;
      return;
    }
    _syncing = true;
    if (animate) {
      _controller
          .animateTo(
        target,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
      )
          .then((_) {
        if (mounted) _syncing = false;
      });
    } else {
      _controller.jumpTo(target);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncing = false;
      });
    }
  }

  void _snapToNearestTick() {
    if (!_controller.hasClients || _itemWidth <= 0) return;
    final int targetValue = _offsetToValue(_controller.offset);
    if (targetValue != widget.value) {
      widget.onChanged(targetValue);
    }
    widget.onChangeEnd?.call(targetValue);
    _scrollToValue(targetValue, animate: true);
  }

  @override
  void dispose() {
    _controller.removeListener(_onScrollTick);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int count = widget.max - widget.min + 1;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double w = constraints.maxWidth;
        if (w <= 0) {
          return const SizedBox.shrink();
        }
        _itemWidth = w / 20;
        final double pad = (w - _itemWidth) / 2;
        final double contentWidth = count * _itemWidth + pad * 2;
        if (!_didInitialScroll) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || _didInitialScroll) return;
            _didInitialScroll = true;
            _scrollToValue(widget.value, animate: false);
          });
        }
        return NotificationListener<ScrollNotification>(
          onNotification: (ScrollNotification notification) {
            if (!widget.enabled) return false;
            if (notification is ScrollStartNotification) {
              _scrolling = true;
            } else if (notification is ScrollEndNotification) {
              _scrolling = false;
              if (!_syncing) {
                _snapToNearestTick();
              }
            }
            return false;
          },
          child: SizedBox(
            width: constraints.maxWidth,
            height: constraints.maxHeight,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: SingleChildScrollView(
                    controller: _controller,
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.hardEdge,
                    hitTestBehavior: HitTestBehavior.opaque,
                    physics: widget.enabled
                        ? null
                        : const NeverScrollableScrollPhysics(),
                    child: RepaintBoundary(
                      child: SizedBox(
                        width: contentWidth,
                        height: constraints.maxHeight,
                        child: CustomPaint(
                          painter: _RulerTicksPainter(
                            min: widget.min,
                            count: count,
                            itemWidth: _itemWidth,
                            padding: pad,
                            majorTickHeight: 14.w,
                            minorTickHeight: 8.w,
                            majorTickWidth: math.max(2.5, 3.w),
                            minorTickWidth: math.max(2.0, 2.w),
                            color: _kSopRulerAccentBlue,
                            showScaleText: widget.showScaleText,
                            labelFontSize: 9.w,
                            labelBottomGap: 2.w,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _RulerDownTrianglePointerPainter(
                        color: _kSopRulerAccentBlue,
                        majorTickHeight: 14.w,
                        gapAboveTicks: 20.w,
                        triangleWidth: math.max(18.0, 20.w),
                        triangleHeight: math.max(12.0, 14.w),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 刻度绘制层：用一次 CustomPaint 替代每格一个 widget，减少滑动时构建/布局成本。
class _RulerTicksPainter extends CustomPainter {
  _RulerTicksPainter({
    required this.min,
    required this.count,
    required this.itemWidth,
    required this.padding,
    required this.majorTickHeight,
    required this.minorTickHeight,
    required this.majorTickWidth,
    required this.minorTickWidth,
    required this.color,
    required this.showScaleText,
    required this.labelFontSize,
    required this.labelBottomGap,
  });

  final int min;
  final int count;
  final double itemWidth;
  final double padding;
  final double majorTickHeight;
  final double minorTickHeight;
  final double majorTickWidth;
  final double minorTickWidth;
  final Color color;
  final bool showScaleText;
  final double labelFontSize;
  final double labelBottomGap;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint majorPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final Paint minorPaint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final TextStyle labelStyle = TextStyle(
      fontSize: labelFontSize,
      height: 1,
      color: color.withValues(alpha: 0.8),
    );

    for (int i = 0; i < count; i++) {
      final int val = min + i;
      final bool major = val % 5 == 0;
      final double tickHeight = major ? majorTickHeight : minorTickHeight;
      final double tickWidth = major ? majorTickWidth : minorTickWidth;
      final double centerX = padding + i * itemWidth + itemWidth / 2;
      final Rect rect = Rect.fromLTWH(
        centerX - tickWidth / 2,
        size.height - tickHeight,
        tickWidth,
        tickHeight,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(tickWidth / 2)),
        major ? majorPaint : minorPaint,
      );

      if (showScaleText && major) {
        final TextPainter tp = TextPainter(
          text: TextSpan(text: '$val', style: labelStyle),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        tp.paint(
          canvas,
          Offset(
            centerX - tp.width / 2,
            size.height - tickHeight - labelBottomGap - tp.height,
          ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RulerTicksPainter oldDelegate) {
    return oldDelegate.min != min ||
        oldDelegate.count != count ||
        oldDelegate.itemWidth != itemWidth ||
        oldDelegate.padding != padding ||
        oldDelegate.majorTickHeight != majorTickHeight ||
        oldDelegate.minorTickHeight != minorTickHeight ||
        oldDelegate.majorTickWidth != majorTickWidth ||
        oldDelegate.minorTickWidth != minorTickWidth ||
        oldDelegate.color != color ||
        oldDelegate.showScaleText != showScaleText ||
        oldDelegate.labelFontSize != labelFontSize ||
        oldDelegate.labelBottomGap != labelBottomGap;
  }
}

/// 刻度尺中间选中指示：倒三角（底边在上、尖端朝下），对准当前刻度。
class _RulerDownTrianglePointerPainter extends CustomPainter {
  _RulerDownTrianglePointerPainter({
    required this.color,
    required this.majorTickHeight,
    required this.gapAboveTicks,
    required this.triangleWidth,
    required this.triangleHeight,
  });

  final Color color;
  final double majorTickHeight;
  final double gapAboveTicks;
  final double triangleWidth;
  final double triangleHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final double cx = size.width / 2;
    final double tipY = (size.height - majorTickHeight - gapAboveTicks)
        .clamp(triangleHeight, size.height);
    final double topY = tipY - triangleHeight;
    final double halfW = triangleWidth / 2;
    final Path path = Path()
      ..moveTo(cx - halfW, topY)
      ..lineTo(cx + halfW, topY)
      ..lineTo(cx, tipY)
      ..close();
    final Paint fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(path, fill);
  }

  @override
  bool shouldRepaint(covariant _RulerDownTrianglePointerPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.majorTickHeight != majorTickHeight ||
        oldDelegate.gapAboveTicks != gapAboveTicks ||
        oldDelegate.triangleWidth != triangleWidth ||
        oldDelegate.triangleHeight != triangleHeight;
  }
}

/// 带标签、数值与单位的身高/体重行（刻度尺铺满宽度）
class SopNumberRulerRow extends StatefulWidget {
  const SopNumberRulerRow({
    super.key,
    required this.label,
    required this.unit,
    required this.min,
    required this.max,
    required this.initialValue,
    required this.onChanged,
    this.onChanging,
    this.enabled = true,
    this.showScaleText = false,
  });

  final String label;
  final String unit;
  final int min;
  final int max;
  final int initialValue;
  final ValueChanged<int> onChanged;
  final ValueChanged<int>? onChanging;
  final bool enabled;
  final bool showScaleText;

  @override
  State<SopNumberRulerRow> createState() => _SopNumberRulerRowState();
}

class _SopNumberRulerRowState extends State<SopNumberRulerRow> {
  late int _value;

  @override
  void initState() {
    super.initState();
    _value = widget.initialValue.clamp(widget.min, widget.max);
  }

  @override
  void didUpdateWidget(SopNumberRulerRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.min != widget.min || oldWidget.max != widget.max) {
      _value = _value.clamp(widget.min, widget.max);
    }
  }

  void _updateValue(int v, {bool notify = false}) {
    final int next = v.clamp(widget.min, widget.max);
    if (next != _value) {
      setState(() => _value = next);
    }
    if (notify) {
      widget.onChanged(next);
    } else {
      widget.onChanging?.call(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.w),
        border: Border.all(color: COLOR_D5D8DE, width: 1.w),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_13,
                  color: COLOR_6B7280,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              Text(
                '$_value ${widget.unit}',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_15,
                  color: COLOR_131B2E,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          SizedBox(height: 8.w),
          SizedBox(
            height: widget.showScaleText ? 58.w : 50.w,
            child: SopRulerPicker(
              min: widget.min,
              max: widget.max,
              value: _value,
              enabled: widget.enabled,
              showScaleText: widget.showScaleText,
              onChanged: (int v) {
                _updateValue(v);
              },
              onChangeEnd: (int v) {
                _updateValue(v, notify: true);
              },
            ),
          ),
        ],
      ),
    );
  }
}
