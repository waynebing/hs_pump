import 'dart:math';

import 'package:flutter/material.dart';

//历史周报界面圆环控件
class CircleScoreProgress extends StatelessWidget {
  final double score;
  final double width;
  final double strokeWidth;

  const CircleScoreProgress({
    super.key,
    required this.score,
    required this.width,
    required this.strokeWidth,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: width,
      child: CustomPaint(
        painter: _CircularProgressPainter(
          progress: score / 100.0,
          strokeWidth: strokeWidth,
        ),
        size: Size(width, width),
      ),
    );
  }
}

class _CircularProgressPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;

  _CircularProgressPainter({
    required this.progress,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 计算中心点和半径
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    // 绘制背景圆环
    final bgPaint = Paint()
      ..color = const Color(0xFFF6F7F9)
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, bgPaint);

    // 根据分数确定进度条颜色
    List<Color> colors;
    if (progress * 100 > 60) {
      // 大于60的渐变色
      colors = [const Color(0xFFA8F04F), const Color(0xFF0ED19C)];
    } else if (progress * 100 == 60) {
      // 等于60的渐变色
      colors = [const Color(0xFFFFEC7E), const Color(0xFFFFB32F)];
    } else {
      // 小于60的渐变色
      colors = [const Color(0xFFFF901B), const Color(0xFFFF551B)];
    }

    // 计算弧度（从顶部开始，顺时针方向）
    final startAngle = -90 * (pi / 180); // 从顶部开始 (-90度)
    final sweepAngle = 360 * progress * (pi / 180); // 进度弧度

    // 创建渐变着色器（使用RadialGradient替代SweepGradient）
    final gradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: colors,
    );

    // 绘制进度圆弧
    final progressPaint = Paint()
      ..shader = gradient.createShader(
        Rect.fromCircle(center: center, radius: radius),
      )
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(rect, startAngle, sweepAngle, false, progressPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate is! _CircularProgressPainter ||
        oldDelegate.progress != progress ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
