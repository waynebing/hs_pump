import 'dart:math' as math;

import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 底栏 AI 图标逻辑尺寸（375 设计稿 dp，展示用 `.w`）。
class AiNavIconDesign {
  AiNavIconDesign._();

  static const double healthWidth = 39;
  static const double healthHeight = 30;
  static const double sopWidth = 47;
  static const double sopHeight = 47;
}

/// 底栏 AI Tab 推送提示：固定 selected 图标 + 单道向外水波纹（大拖尾）。
class AiNavBreathingIcon extends StatefulWidget {
  const AiNavBreathingIcon({super.key});

  @override
  State<AiNavBreathingIcon> createState() => _AiNavBreathingIconState();
}

class _AiNavBreathingIconState extends State<AiNavBreathingIcon>
    with SingleTickerProviderStateMixin {
  static const Duration _rippleDuration = Duration(milliseconds: 2000);

  late final AnimationController _rippleController;

  @override
  void initState() {
    super.initState();
    _rippleController = AnimationController(
      vsync: this,
      duration: _rippleDuration,
    )..repeat();
  }

  @override
  void dispose() {
    _rippleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double slotW = AiNavIconDesign.sopWidth.w;
    final double slotH = AiNavIconDesign.sopHeight.w;
    final double healthW = AiNavIconDesign.healthWidth.w;
    final double healthH = AiNavIconDesign.healthHeight.w;
    final double iconRadius = math.max(healthW, healthH) / 2 * 1.2;
    final double rippleSpread = 5.w;
    final double rippleExtent = (iconRadius + rippleSpread) * 2 + 4.w;

    return SizedBox(
      width: slotW,
      height: slotH,
      child: OverflowBox(
        maxWidth: rippleExtent,
        maxHeight: rippleExtent,
        alignment: Alignment.center,
        child: SizedBox(
          width: rippleExtent,
          height: rippleExtent,
          child: AnimatedBuilder(
            animation: _rippleController,
            builder: (context, child) {
              return Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  CustomPaint(
                    size: Size(rippleExtent, rippleExtent),
                    painter: _AiNavRipplePainter(
                      progress: _rippleController.value,
                      color: COLOR_B3D1FF,
                      iconRadius: iconRadius,
                      rippleSpread: rippleSpread,
                      strokeWidth: 1.w,
                      maxOpacity: 0.28,
                    ),
                  ),
                  child!,
                ],
              );
            },
            child: Image.asset(
              ImageConfig.aiHealthSelected,
              width: healthW,
              height: healthH,
              fit: BoxFit.fill,
            ),
          ),
        ),
      ),
    );
  }
}

/// 单道连续波纹：仅向外扩散，加长拖尾。
class _AiNavRipplePainter extends CustomPainter {
  _AiNavRipplePainter({
    required this.progress,
    required this.color,
    required this.iconRadius,
    required this.rippleSpread,
    required this.strokeWidth,
    required this.maxOpacity,
  });

  static const int _trailSegments = 30;
  static const double _trailPhaseLength = 0.9;

  final double progress;
  final Color color;
  final double iconRadius;
  final double rippleSpread;
  final double strokeWidth;
  final double maxOpacity;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double minRadius = iconRadius + strokeWidth * 0.2;
    final double maxRadius = iconRadius + rippleSpread;
    final double radiusRange = maxRadius - minRadius;

    final double front = progress;
    if (front < 0.03) {
      return;
    }

    double? previousRadius;

    for (int segment = 0; segment < _trailSegments; segment++) {
      final double lag = segment / (_trailSegments - 1) * _trailPhaseLength;
      final double phase = front - lag;
      if (phase < 0.03 || phase > 1.0) {
        continue;
      }

      final double eased = Curves.easeOut.transform(phase);
      final double radius = minRadius + radiusRange * eased;
      final double trailFade = 1.0 - segment / _trailSegments;
      final double opacity = maxOpacity *
          (1.0 - phase) *
          trailFade *
          trailFade *
          trailFade;

      if (opacity <= 0.015) {
        previousRadius = radius;
        continue;
      }

      final double? prevR = previousRadius;
      if (prevR != null && radius > prevR) {
        final Paint bandPaint = Paint()
          ..color = color.withValues(alpha: opacity * 0.3)
          ..style = PaintingStyle.fill
          ..isAntiAlias = true;
        final Path band = Path()
          ..fillType = PathFillType.evenOdd
          ..addOval(Rect.fromCircle(center: center, radius: radius))
          ..addOval(Rect.fromCircle(center: center, radius: prevR));
        canvas.drawPath(band, bandPaint);
      }

      final Paint ringPaint = Paint()
        ..color = color.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth * (0.75 + trailFade * 0.35)
        ..isAntiAlias = true;

      canvas.drawCircle(center, radius, ringPaint);
      previousRadius = radius;
    }
  }

  @override
  bool shouldRepaint(covariant _AiNavRipplePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.iconRadius != iconRadius ||
        oldDelegate.rippleSpread != rippleSpread ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.maxOpacity != maxOpacity;
  }
}
