import 'dart:math';

import 'package:flutter/material.dart';

/// 带脉冲波纹的条形动画画家
class VolumeWavePainter extends CustomPainter {
  final List<RipplePulse> pulses;
  final double volume;
  final double speed;
  final double decayTime;
  final double sigma;
  final int stripeCount;
  final Color color;
  final double defaultHeight;
  final double maxAge;

  VolumeWavePainter({
    required this.pulses,
    required this.volume,
    required this.speed,
    required this.decayTime,
    required this.sigma,
    required this.stripeCount,
    required this.color,
    required this.defaultHeight,
    required this.maxAge,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final double centerX = size.width / 2;
    final double centerY = size.height / 2;
    final double maxHeight = size.height * 0.8;

    final double usableWidth = size.width * 0.9;
    final double leftMargin = (size.width - usableWidth) / 2;
    final double stripeStep = usableWidth / stripeCount;
    final double stripeWidth = stripeStep * 0.3;

    double cornerRadius = stripeWidth * 0.55; // 圆角半径较大看着更圆润

    for (int i = 0; i < stripeCount; i++) {
      final double stripeCenterX = leftMargin + (i + 0.5) * stripeStep;
      double total = 0.0;

      for (final pulse in pulses) {
        double peakOffset = (pulse.direction == 0)
            ? 0
            : pulse.direction * speed * pulse.age;
        double peakX = centerX + peakOffset;
        final double distance = (stripeCenterX - peakX).abs();

        final double aDecay = exp(-pulse.age / decayTime);
        final double dynamicSigma = sigma * (1 + pulse.age / (decayTime * 2));
        final double gauss = exp(-distance * distance / (2 * dynamicSigma * dynamicSigma));

        if (pulse.direction == 0) {
          // 中心回落脉冲（只有volume不是最大时才会有center-reverse pulse）
          // 回落不小于默认高度
          total -= aDecay * gauss * pulse.amplitude * 0.51;
        } else {
          // 对称扩散主脉冲
          total += aDecay * gauss * pulse.amplitude;
        }
      }

      total = total.clamp(-1.2, 2.6);

      double norm = defaultHeight + total;
      // 回落条纹高度不能小于 defaultHeight
      if (norm < defaultHeight) norm = defaultHeight;

      norm = norm.clamp(0.0, 1.0);
      final double stripeHeight = norm * maxHeight;
      final double topY = centerY - stripeHeight / 2;

      // 条形带圆角
      final RRect rrect = RRect.fromRectAndCorners(
        Rect.fromLTWH(
          stripeCenterX - stripeWidth / 2,
          topY,
          stripeWidth,
          stripeHeight,
        ),
        topLeft: Radius.circular(cornerRadius),
        topRight: Radius.circular(cornerRadius),
        bottomLeft: Radius.circular(cornerRadius),
        bottomRight: Radius.circular(cornerRadius),
      );
      canvas.drawRRect(rrect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant VolumeWavePainter oldDelegate) {
    return oldDelegate.pulses != pulses ||
        oldDelegate.volume != volume ||
        oldDelegate.speed != speed ||
        oldDelegate.decayTime != decayTime ||
        oldDelegate.sigma != sigma ||
        oldDelegate.stripeCount != stripeCount ||
        oldDelegate.color != color ||
        oldDelegate.defaultHeight != defaultHeight ||
        oldDelegate.maxAge != maxAge;
  }
}

class RipplePulse {
  double age;
  final int direction; // 1:右, -1:左, 0:中心回落
  final double amplitude;

  RipplePulse({
    required this.age,
    required this.direction,
    required this.amplitude,
  });
}
