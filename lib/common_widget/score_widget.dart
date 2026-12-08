import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;

class ArcScaleProgressPainter extends CustomPainter {
  final Color backgroundColor;
  final List<Color> progressGradientColors; // 渐变颜色列表
  final List<double>? progressGradientStops; // 渐变停止点
  final Color scaleLineColor;     // 刻度线颜色
  final Color scaleTextColor;     // 刻度文字颜色
  final double strokeWidth;
  final double arcHeight;
  final double progress; // 0.0 to 1.0
  final double scaleLineWidth;
  final double scaleLineHeight;
  final bool showProgressBall;    // 是否显示进度球
  final Color progressBallInnerColor;  // 进度球内部颜色
  final Color progressBallOuterColor;  // 进度球外部边框颜色
  final double progressBallRadius; // 进度球半径
  final double progressBallBorderWidth; // 进度球边框宽度
  final ui.Image? progressBallImage; // 自定义进度球图片
  final double shadowBlurRadius;    // 阴影模糊半径
  final Offset shadowOffset;        // 阴影偏移量
  final Color shadowColor;          // 阴影颜色

  ArcScaleProgressPainter({
    required this.backgroundColor,
    required this.progressGradientColors,
    this.progressGradientStops,
    required this.scaleLineColor,
    required this.scaleTextColor,
    this.strokeWidth = 6.0,
    this.arcHeight = 30.0,
    this.progress = 0.0,
    this.scaleLineWidth = 2.0,
    this.scaleLineHeight = 10.0,
    this.showProgressBall = false,
    this.progressBallInnerColor = Colors.green,
    this.progressBallOuterColor = Colors.white,
    this.progressBallRadius = 8.0,
    this.progressBallBorderWidth = 2.0,
    this.progressBallImage,
    this.shadowBlurRadius = 4.0,
    this.shadowOffset = const Offset(0, 2),
    this.shadowColor = const Color.fromRGBO(0, 0, 0, 0.3),
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 绘制背景弧线
    _drawBackgroundArc(canvas, size);

    // 绘制进度弧线
    _drawProgressArc(canvas, size);

    // 最后绘制刻度线和标签，确保它们显示在最上层
    _drawScales(canvas, size);

    // 绘制进度球在进度末尾
    if (showProgressBall && progress > 0) {
      _drawProgressBall(canvas, size);
    }
  }

  void _drawBackgroundArc(Canvas canvas, Size size) {
    final backgroundPaint = Paint()
      ..color = backgroundColor
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.butt; // 设置为butt，使端点平直

    final path = Path();
    path.moveTo(0, size.height);
    path.quadraticBezierTo(
      size.width / 2,
      size.height - arcHeight,
      size.width,
      size.height,
    );

    canvas.drawPath(path, backgroundPaint);
  }

  void _drawProgressArc(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final endX = size.width * progress;

    // 创建渐变着色器
    final gradientShader = ui.Gradient.linear(
      Offset(0, size.height), // 起始点
      Offset(size.width, size.height), // 结束点
      progressGradientColors,
      progressGradientStops,
    );

    final progressPaint = Paint()
      ..shader = gradientShader
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.butt; // 设置为butt，使端点平直

    final path = Path();

    // 使用参数方程精确绘制弧线的一部分
    path.moveTo(0, size.height);

    // 分段绘制，提高精度
    for (int i = 1; i <= 100; i++) {
      final segmentProgress = i / 100.0;
      final currentX = size.width * segmentProgress;

      // 如果当前点超出进度范围，则停止绘制
      if (currentX > endX) break;

      final currentY = _getYPositionForX(size, currentX);
      path.lineTo(currentX, currentY);
    }

    canvas.drawPath(path, progressPaint);
  }

  void _drawScales(Canvas canvas, Size size) {
    // 定义刻度位置：25%, 50%, 75%
    const scalePositions = [0.25, 0.5, 0.75];

    for (double position in scalePositions) {
      final x = size.width * position;
      final y = _getYPositionForX(size, x);

      // 计算该点的切线角度
      final tangentAngle = _getTangentAngleAtX(size, x);

      // 刻度线应该是垂直于弧线的，即垂直于切线方向
      final scaleAngle = tangentAngle + math.pi / 2; // 加π/2得到垂直方向

      // 绘制按弧线法线方向（垂直方向）倾斜的刻度线
      _drawRotatedScaleLine(canvas, x, y, scaleAngle);

      // 绘制刻度标签在刻度线上方（保持水平）
      _drawScaleLabel(canvas, size, position, x, y - scaleLineHeight / 2 - 8);
    }
  }

  // 绘制旋转后的刻度线
  void _drawRotatedScaleLine(Canvas canvas, double centerX, double centerY, double angle) {
    final scalePaint = Paint()
      ..color = scaleLineColor
      ..strokeWidth = scaleLineWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // 计算旋转后的起点和终点
    final halfLength = scaleLineHeight / 2;

    // 使用角度计算起点和终点
    final dx = halfLength * math.cos(angle);
    final dy = halfLength * math.sin(angle);

    // 起点和终点相对于中心点
    final startX = centerX - dx;
    final startY = centerY - dy;
    final endX = centerX + dx;
    final endY = centerY + dy;

    canvas.drawLine(Offset(startX, startY), Offset(endX, endY), scalePaint);
  }

  // 计算弧线上某点的切线角度
  double _getTangentAngleAtX(Size size, double x) {
    // 二次贝塞尔曲线的导数（切线向量）
    // B'(t) = 2(1-t)(P1-P0) + 2t(P2-P1)
    // P0 = (0, size.height), P1 = (size.width/2, size.height - arcHeight), P2 = (size.width, size.height)
    final t = x / size.width;

    // 计算切线向量
    final dx = 2 * (1 - t) * (size.width / 2 - 0) + 2 * t * (size.width - size.width / 2);
    final dy = 2 * (1 - t) * (size.height - arcHeight - size.height) + 2 * t * (size.height - (size.height - arcHeight));

    // 计算角度（弧度）
    final angle = math.atan2(dy, dx);

    return angle;
  }

  // 二次贝塞尔曲线上的点计算
  double _getYPositionForX(Size size, double x) {
    // 二次贝塞尔曲线公式: B(t) = (1-t)²P0 + 2(1-t)tP1 + t²P2
    // P0 = (0, size.height), P1 = (size.width/2, size.height - arcHeight), P2 = (size.width, size.height)
    // 其中t是参数，从0到1
    final t = x / size.width;

    // 计算二次贝塞尔曲线上的y坐标
    final y = (1-t)*(1-t)*size.height + 2*(1-t)*t*(size.height - arcHeight) + t*t*size.height;
    return y;
  }

  // 绘制进度球 - 白色边框+绿色内圈+阴影效果
  void _drawProgressBall(Canvas canvas, Size size) {
    final endX = size.width * progress;
    final endY = _getYPositionForX(size, endX);

    if (progressBallImage != null) {
      // 如果提供了自定义图片，则绘制图片
      final paint = Paint()..filterQuality = FilterQuality.high;
      final rect = Rect.fromLTWH(
        endX - progressBallRadius + shadowOffset.dx,
        endY - progressBallRadius + shadowOffset.dy,
        progressBallRadius * 2,
        progressBallRadius * 2,
      );
      canvas.drawImageRect(progressBallImage!,
          Rect.fromLTWH(0, 0, progressBallImage!.width.toDouble(), progressBallImage!.height.toDouble()),
          rect,
          paint
      );
    } else {
      // 绘制阴影
      final shadowPaint = Paint()
        ..color = shadowColor
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadowBlurRadius)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(
          Offset(endX + shadowOffset.dx, endY + shadowOffset.dy),
          progressBallRadius,
          shadowPaint
      );

      // 绘制带边框的圆形
      // 外圈（白色边框）
      final outerPaint = Paint()
        ..color = progressBallOuterColor
        ..style = PaintingStyle.fill;

      canvas.drawCircle(Offset(endX, endY), progressBallRadius, outerPaint);

      // 内圈（绿色填充）
      final innerPaint = Paint()
        ..color = progressBallInnerColor
        ..style = PaintingStyle.fill;

      canvas.drawCircle(
          Offset(endX, endY),
          progressBallRadius - progressBallBorderWidth,
          innerPaint
      );
    }
  }

  void _drawScaleLabel(Canvas canvas, Size size, double position, double x, double y) {
    final textStyle = TextStyle(
      color: scaleTextColor,       // 使用自定义的文字颜色
      fontSize: 12,
      fontWeight: FontWeight.bold,
    );

    String label;
    switch (position) {
      case 0.25:
        label = '25';
        break;
      case 0.5:
        label = '50';
        break;
      case 0.75:
        label = '75';
        break;
      default:
        label = '${(position * 100).round()}';
    }

    final textSpan = TextSpan(text: label, style: textStyle);
    final textPainter = TextPainter(
      text: textSpan,
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();

    // 将标签绘制在刻度线上方（保持水平）
    final offset = Offset(
      x - textPainter.width / 2,
      y - textPainter.height,
    );
    textPainter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate != this;
  }
}

// 简化的无动画组件
class ArcScaleProgressWidget extends StatefulWidget {
  final double progress;
  final Color backgroundColor;
  final List<Color> progressGradientColors; // 渐变颜色列表
  final List<double>? progressGradientStops; // 渐变停止点
  final Color scaleLineColor;     // 刻度线颜色
  final Color scaleTextColor;     // 刻度文字颜色
  final double strokeWidth;
  final double arcHeight;
  final double scaleLineWidth;
  final double scaleLineHeight;
  final bool showProgressBall;    // 是否显示进度球
  final Color progressBallInnerColor;  // 进度球内部颜色
  final Color progressBallOuterColor;  // 进度球外部边框颜色
  final double progressBallRadius; // 进度球半径
  final double progressBallBorderWidth; // 进度球边框宽度
  final String? progressBallAsset; // 自定义进度球图片资源路径
  final double shadowBlurRadius;    // 阴影模糊半径
  final Offset shadowOffset;        // 阴影偏移量
  final Color shadowColor;          // 阴影颜色

  const ArcScaleProgressWidget({
    Key? key,
    this.progress = 0.0,
    this.backgroundColor = COLOR_F4F7FC,
    this.progressGradientColors = const [Color(0xff1ebbbf), Color(0xff51e1e2)], // 默认渐变色
    this.progressGradientStops,
    this.scaleLineColor = Colors.black,
    this.scaleTextColor = Colors.black,
    this.strokeWidth = 8.0,
    this.arcHeight = 30.0,
    this.scaleLineWidth = 2.0,
    this.scaleLineHeight = 10.0,
    this.showProgressBall = false,
    this.progressBallInnerColor = Colors.green,
    this.progressBallOuterColor = Colors.white,
    this.progressBallRadius = 8.0,
    this.progressBallBorderWidth = 2.0,
    this.progressBallAsset,
    this.shadowBlurRadius = 4.0,
    this.shadowOffset = const Offset(0, 2),
    this.shadowColor = const Color.fromRGBO(0, 0, 0, 0.3),
  }) : super(key: key);

  @override
  State<ArcScaleProgressWidget> createState() => _ArcScaleProgressWidgetState();
}

class _ArcScaleProgressWidgetState extends State<ArcScaleProgressWidget> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(ArcScaleProgressWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progressBallAsset != widget.progressBallAsset) {
      _loadImage();
    }
  }

  Future<void> _loadImage() async {
    if (widget.progressBallAsset != null) {
      try {
        final data = await DefaultAssetBundle.of(context)
            .load(widget.progressBallAsset!);
        final bytes = data.buffer.asUint8List();
        final image = await decodeImageFromList(bytes);
        setState(() {
          _image = image;
        });
      } catch (e) {
        print('Failed to load progress ball image: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: ArcScaleProgressPainter(
        backgroundColor: widget.backgroundColor,
        progressGradientColors: widget.progressGradientColors,
        progressGradientStops: widget.progressGradientStops,
        scaleLineColor: widget.scaleLineColor,
        scaleTextColor: widget.scaleTextColor,
        strokeWidth: widget.strokeWidth,
        arcHeight: widget.arcHeight,
        progress: widget.progress,
        scaleLineWidth: widget.scaleLineWidth,
        scaleLineHeight: widget.scaleLineHeight,
        showProgressBall: widget.showProgressBall,
        progressBallInnerColor: widget.progressBallInnerColor,
        progressBallOuterColor: widget.progressBallOuterColor,
        progressBallRadius: widget.progressBallRadius,
        progressBallBorderWidth: widget.progressBallBorderWidth,
        progressBallImage: _image,
        shadowBlurRadius: widget.shadowBlurRadius,
        shadowOffset: widget.shadowOffset,
        shadowColor: widget.shadowColor,
      ),
      child: Container(
        height: 100,
      ),
    );
  }
}
