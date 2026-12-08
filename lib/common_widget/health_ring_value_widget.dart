import 'dart:math' as math;

import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 血糖/指标圆环展示：外圈进度弧 + 内圈 + 中部标签/数值/单位。
///
/// 外圈为一段圆弧轨道（非整圆）。[progress] 为 0~1，1 时蓝色铺满整条底色弧。
///
/// 默认：起点 7:00（2π/3），顺时针至 5:00（π/3，与起点同高）。
class HealthRingValueWidget extends StatelessWidget {
  const HealthRingValueWidget({
    super.key,
    this.size = 176,
    this.outerRingRadius,
    this.outerRingStrokeWidth = 8,
    this.outerRingActiveColor = COLOR_PRIMARY,
    this.outerRingInactiveColor = const Color(0xFFE8EBF2),
    this.progress = 1.0,
    this.arcStartAngle,
    this.arcSweepRadians,
    this.showKnob = true,
    this.knobRadius = 6,
    this.knobFillColor = Colors.white,
    this.knobBorderColor = COLOR_PRIMARY,
    this.knobBorderWidth = 2,
    this.showPointer = true,
    this.pointerColor = const Color(0xFFD0D5DE),
    this.pointerBaseHalfWidth,
    this.pointerBaseRadiusFactor = 0.02,
    this.pointerTipRadiusFactor = 0.14,
    this.innerRingRadius,
    this.innerRingStrokeWidth = 1,
    this.innerRingColor = const Color(0xFFE0E4EC),
    this.labelText = '',
    this.labelStyle,
    this.onLabelTap,
    this.showLabelIcon = false,
    this.labelIcon,
    this.labelIconData = Icons.keyboard_arrow_down,
    this.labelIconSize,
    this.labelIconColor,
    this.labelIconSpacing = 2,
    this.valueText = '',
    this.valueStyle,
    this.unitText,
    this.unitTopText,
    this.unitBottomText,
    this.unitStyle,
    this.showUnitDivider = true,
    this.unitDividerWidth = 45,
    this.unitDividerHeight = 1,
    this.unitDividerColor = COLOR_666666,
  });

  /// 组件宽高（正方形）。
  final double size;

  /// 外圈半径；默认 [size] / 2 - [outerRingStrokeWidth]。
  final double? outerRingRadius;
  final double outerRingStrokeWidth;
  final Color outerRingActiveColor;
  final Color outerRingInactiveColor;

  /// 0~1，蓝色弧占外圈轨道 [arcSweepRadians] 的长度比例；1 时与底色轨道重合。
  final double progress;

  /// 外圈起始角（弧度，0 为 3 点钟，顺时针为正）。默认 7:00（2π/3）。
  final double? arcStartAngle;

  /// 外圈轨道扫过弧度（正=顺时针，负=逆时针）。默认 5π/3（7:00 顺时针至 5:00）。
  final double? arcSweepRadians;

  final bool showKnob;
  final double knobRadius;
  final Color knobFillColor;
  final Color knobBorderColor;
  final double knobBorderWidth;

  final bool showPointer;
  final Color pointerColor;

  /// 三角指针底边半宽；默认按内外环间距自动计算。
  final double? pointerBaseHalfWidth;

  /// 底边靠内环：半径 = 内环外侧 - 环带宽度 × 该系数。
  final double pointerBaseRadiusFactor;

  /// 尖端与外环内侧间距：半径 = 外环内侧 - 环带宽度 × 该系数（越大离外环越远）。
  final double pointerTipRadiusFactor;

  /// 内圈半径；默认约为外圈半径减 12。
  final double? innerRingRadius;
  final double innerRingStrokeWidth;
  final Color innerRingColor;

  /// 顶部标签（如「午餐后」），可点击。
  final String labelText;
  final TextStyle? labelStyle;
  final VoidCallback? onLabelTap;

  /// 是否在标签文字右侧显示图标。
  final bool showLabelIcon;

  /// 标签右侧图标；若提供则优先于 [labelIconData]。
  final Widget? labelIcon;
  final IconData? labelIconData;
  final double? labelIconSize;
  final Color? labelIconColor;

  /// 文字与图标间距。
  final double labelIconSpacing;

  /// 中部主数值（如「8.0」）。
  final String valueText;
  final TextStyle? valueStyle;

  /// 底部单位；若同时提供 [unitTopText]/[unitBottomText] 则优先使用分行样式。
  final String? unitText;
  final String? unitTopText;
  final String? unitBottomText;
  final TextStyle? unitStyle;
  final bool showUnitDivider;
  final double unitDividerWidth;
  final double unitDividerHeight;
  final Color unitDividerColor;

  /// 7:00。
  static const double _defaultArcStart = math.pi * 2 / 3;

  /// 顺时针 5π/3 至 5:00（与起点同高，sin 均为 √3/2）。
  static const double _defaultArcSweep = math.pi * 5 / 3;

  @override
  Widget build(BuildContext context) {
    final double ringSize = size.w;
    final double stroke = outerRingStrokeWidth.w;
    final double outerR =
        outerRingRadius ?? (ringSize / 2 - stroke / 2);
    final double innerR = innerRingRadius ?? (outerR - 15.w);
    final double start = arcStartAngle ?? _defaultArcStart;
    final double sweep = arcSweepRadians ?? _defaultArcSweep;
    final double clampedProgress = progress.clamp(0.0, 1.0);

    final TextStyle effectiveLabelStyle = labelStyle ??
        TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_16,
          color: COLOR_666666,
        );
    final TextStyle effectiveValueStyle = valueStyle ??
        TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_35,
          color: COLOR_333333,
          fontWeight: FontWeight.w600,
        );
    final TextStyle effectiveUnitStyle = unitStyle ??
        TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_16,
          color: COLOR_666666,
        );

    final ({String top, String bottom}) unitParts = _resolveUnitParts();

    return SizedBox(
      width: ringSize,
      height: ringSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(ringSize, ringSize),
            painter: _HealthRingGaugePainter(
              gaugeSize: ringSize,
              outerRadius: outerR,
              outerStrokeWidth: stroke,
              outerActiveColor: outerRingActiveColor,
              outerInactiveColor: outerRingInactiveColor,
              progress: clampedProgress,
              arcStartAngle: start,
              arcSweepRadians: sweep,
              innerRadius: innerR,
              innerStrokeWidth: innerRingStrokeWidth.w,
              innerColor: innerRingColor,
              showKnob: showKnob,
              knobRadius: knobRadius.w,
              knobFillColor: knobFillColor,
              knobBorderColor: knobBorderColor,
              knobBorderWidth: knobBorderWidth.w,
              showPointer: showPointer,
              pointerColor: pointerColor,
              pointerBaseHalfWidth: pointerBaseHalfWidth?.w,
              pointerBaseRadiusFactor: pointerBaseRadiusFactor,
              pointerTipRadiusFactor: pointerTipRadiusFactor,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildLabel(effectiveLabelStyle),
              Text(valueText, style: effectiveValueStyle),
              _buildUnit(effectiveUnitStyle, unitParts),
            ],
          ),
        ],
      ),
    );
  }

  ({String top, String bottom}) _resolveUnitParts() {
    if (unitTopText != null || unitBottomText != null) {
      return (
        top: unitTopText ?? '',
        bottom: unitBottomText ?? '',
      );
    }
    final String raw = unitText ?? 'mmol/L';
    if (raw.contains('/')) {
      final List<String> parts = raw.split('/');
      return (top: parts.first, bottom: parts.length > 1 ? parts[1] : '');
    }
    return (top: raw, bottom: '');
  }

  Widget _buildLabel(TextStyle style) {
    final Widget text = Text(
      labelText,
      style: style,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
    );

    final List<Widget> rowChildren = <Widget>[text];
    if (showLabelIcon) {
      rowChildren.add(SizedBox(width: labelIconSpacing.w));
      rowChildren.add(
        labelIcon ??
            Icon(
              labelIconData,
              size: labelIconSize ?? style.fontSize,
              color: labelIconColor ?? style.color,
            ),
      );
    }

    final Widget content = rowChildren.length == 1
        ? text
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: rowChildren,
          );

    if (onLabelTap == null) {
      return Padding(
        padding: EdgeInsets.only(bottom: 2.w),
        child: content,
      );
    }
    return Padding(
      padding: EdgeInsets.only(bottom: 2.w),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onLabelTap,
          splashColor: Colors.transparent,
          highlightColor: COLOR_PRIMARY.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(4.w),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.w),
            child: content,
          ),
        ),
      ),
    );
  }

  Widget _buildUnit(TextStyle style, ({String top, String bottom}) parts) {
    if (parts.top.isEmpty && parts.bottom.isEmpty) {
      return const SizedBox.shrink();
    }
    if (parts.bottom.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(top: 2.w),
        child: Text(parts.top, style: style),
      );
    }
    return Padding(
      padding: EdgeInsets.only(top: 2.w),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(parts.top, style: style),
          if (showUnitDivider)
            Container(
              margin: EdgeInsets.symmetric(vertical: 1.w),
              width: unitDividerWidth.w,
              height: unitDividerHeight.w,
              color: unitDividerColor,
            ),
          Text(parts.bottom, style: style),
        ],
      ),
    );
  }
}

class _HealthRingGaugePainter extends CustomPainter {
  _HealthRingGaugePainter({
    required this.gaugeSize,
    required this.outerRadius,
    required this.outerStrokeWidth,
    required this.outerActiveColor,
    required this.outerInactiveColor,
    required this.progress,
    required this.arcStartAngle,
    required this.arcSweepRadians,
    required this.innerRadius,
    required this.innerStrokeWidth,
    required this.innerColor,
    required this.showKnob,
    required this.knobRadius,
    required this.knobFillColor,
    required this.knobBorderColor,
    required this.knobBorderWidth,
    required this.showPointer,
    required this.pointerColor,
    this.pointerBaseHalfWidth,
    required this.pointerBaseRadiusFactor,
    required this.pointerTipRadiusFactor,
  });

  final double gaugeSize;
  final double outerRadius;
  final double outerStrokeWidth;
  final Color outerActiveColor;
  final Color outerInactiveColor;
  final double progress;
  final double arcStartAngle;
  final double arcSweepRadians;
  final double innerRadius;
  final double innerStrokeWidth;
  final Color innerColor;
  final bool showKnob;
  final double knobRadius;
  final Color knobFillColor;
  final Color knobBorderColor;
  final double knobBorderWidth;
  final bool showPointer;
  final Color pointerColor;
  final double? pointerBaseHalfWidth;
  final double pointerBaseRadiusFactor;
  final double pointerTipRadiusFactor;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final Rect arcRect = Rect.fromCircle(center: center, radius: outerRadius);

    final double trackSweep = arcSweepRadians;
    final double activeSweep = trackSweep * progress.clamp(0.0, 1.0);

    final Paint inactivePaint = Paint()
      ..color = outerInactiveColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = outerStrokeWidth
      ..strokeCap = StrokeCap.round;

    final Paint activePaint = Paint()
      ..color = outerActiveColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = outerStrokeWidth
      ..strokeCap = StrokeCap.round;

    // 先绘制完整底色轨道，再叠蓝色进度弧（progress=1 时铺满轨道）。
    canvas.drawArc(
      arcRect,
      arcStartAngle,
      trackSweep,
      false,
      inactivePaint,
    );

    if (activeSweep > 0.001) {
      canvas.drawArc(
        arcRect,
        arcStartAngle,
        activeSweep,
        false,
        activePaint,
      );
    }

    final Paint innerPaint = Paint()
      ..color = innerColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = innerStrokeWidth;
    canvas.drawCircle(center, innerRadius, innerPaint);

    if (activeSweep > 0.001) {
      final double endAngle = arcStartAngle + activeSweep;
      final Offset knobCenter = _offsetOnCircle(center, outerRadius, endAngle);
      if (showPointer) {
        _drawAnnulusPointer(canvas, center, endAngle);
      }
      if (showKnob) {
        final Paint knobFill = Paint()..color = knobFillColor;
        final Paint knobBorder = Paint()
          ..color = knobBorderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = knobBorderWidth;
        canvas.drawCircle(knobCenter, knobRadius, knobFill);
        canvas.drawCircle(knobCenter, knobRadius, knobBorder);
      }
    }
  }

  /// 内外环之间的径向三角：底边靠内环，尖端朝外圆环（与产品图一致）。
  void _drawAnnulusPointer(Canvas canvas, Offset center, double angle) {
    final double cosA = math.cos(angle);
    final double sinA = math.sin(angle);
    final Offset radial = Offset(cosA, sinA);
    final Offset tangent = Offset(-sinA, cosA);

    final double outerInnerEdge = outerRadius - outerStrokeWidth / 2;
    final double innerOuterEdge = innerRadius + innerStrokeWidth / 2;
    final double channelWidth = outerInnerEdge - innerOuterEdge;
    if (channelWidth <= 2) {
      return;
    }

    // 尖端朝外环，但与外环内侧保留间隙，不贴死。
    final double tipInset = math.max(
      channelWidth * pointerTipRadiusFactor.clamp(0.0, 0.45),
      gaugeSize * 0.012,
    );
    final double tipR = outerInnerEdge - tipInset;
    // 底边靠内环外侧，可略向内延伸以加大三角。
    final double baseR =
        innerOuterEdge - channelWidth * pointerBaseRadiusFactor.clamp(0.0, 0.35);
    if (tipR <= baseR + 0.5) {
      return;
    }

    final double halfW = pointerBaseHalfWidth ??
        math.max(channelWidth * 0.85, gaugeSize * 0.058);

    final Offset tip = center + radial * tipR;
    final Offset base = center + radial * baseR;

    final Path path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(
        base.dx + tangent.dx * halfW,
        base.dy + tangent.dy * halfW,
      )
      ..lineTo(
        base.dx - tangent.dx * halfW,
        base.dy - tangent.dy * halfW,
      )
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = pointerColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  Offset _offsetOnCircle(Offset center, double radius, double angle) {
    return Offset(
      center.dx + radius * math.cos(angle),
      center.dy + radius * math.sin(angle),
    );
  }

  @override
  bool shouldRepaint(covariant _HealthRingGaugePainter oldDelegate) {
    return gaugeSize != oldDelegate.gaugeSize ||
        outerRadius != oldDelegate.outerRadius ||
        outerStrokeWidth != oldDelegate.outerStrokeWidth ||
        outerActiveColor != oldDelegate.outerActiveColor ||
        outerInactiveColor != oldDelegate.outerInactiveColor ||
        progress != oldDelegate.progress ||
        arcStartAngle != oldDelegate.arcStartAngle ||
        arcSweepRadians != oldDelegate.arcSweepRadians ||
        innerRadius != oldDelegate.innerRadius ||
        innerStrokeWidth != oldDelegate.innerStrokeWidth ||
        innerColor != oldDelegate.innerColor ||
        showKnob != oldDelegate.showKnob ||
        knobRadius != oldDelegate.knobRadius ||
        showPointer != oldDelegate.showPointer ||
        pointerColor != oldDelegate.pointerColor ||
        pointerBaseHalfWidth != oldDelegate.pointerBaseHalfWidth ||
        pointerBaseRadiusFactor != oldDelegate.pointerBaseRadiusFactor ||
        pointerTipRadiusFactor != oldDelegate.pointerTipRadiusFactor;
  }
}
