import 'package:flutter/material.dart';

/// 对照原型 `prototype.html` 内联 SVG 绘制，避免 Material 人像/占位图标。
class PatchPumpGearIcon extends StatelessWidget {
  const PatchPumpGearIcon({
    super.key,
    required this.color,
    this.size = 20,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _StrokeIconPainter(color: color, drawer: _drawGear),
    );
  }
}

/// 安全参数设置：原型 sliders 图标。
class PatchPumpSlidersIcon extends StatelessWidget {
  const PatchPumpSlidersIcon({
    super.key,
    required this.color,
    this.size = 16,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _StrokeIconPainter(color: color, drawer: _drawSliders),
    );
  }
}

/// 服务协议：原型文档图标。
class PatchPumpDocIcon extends StatelessWidget {
  const PatchPumpDocIcon({
    super.key,
    required this.color,
    this.size = 16,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _StrokeIconPainter(color: color, drawer: _drawDoc),
    );
  }
}

/// 抽屉安全码：原型锁图标。
class PatchPumpDrawerLockIcon extends StatelessWidget {
  const PatchPumpDrawerLockIcon({
    super.key,
    required this.color,
    this.size = 14,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _StrokeIconPainter(color: color, drawer: _drawLock),
    );
  }
}

/// 抽屉泵固件版本：原型芯片图标。
class PatchPumpDrawerChipIcon extends StatelessWidget {
  const PatchPumpDrawerChipIcon({
    super.key,
    required this.color,
    this.size = 14,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _StrokeIconPainter(color: color, drawer: _drawChip),
    );
  }
}

/// 安全码显示/隐藏：原型眼睛图标。
class PatchPumpEyeIcon extends StatelessWidget {
  const PatchPumpEyeIcon({
    super.key,
    required this.color,
    required this.visible,
    this.size = 22,
  });

  final Color color;
  final bool visible;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _StrokeIconPainter(
        color: color,
        drawer: visible ? _drawEyeOff : _drawEyeOn,
      ),
    );
  }
}

/// 隐私政策：原型盾牌图标。
class PatchPumpShieldIcon extends StatelessWidget {
  const PatchPumpShieldIcon({
    super.key,
    required this.color,
    this.size = 16,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _StrokeIconPainter(color: color, drawer: _drawShield),
    );
  }
}

/// 抽屉设备图标：原型 drawer-pump-icon。
class PatchPumpDrawerDeviceIcon extends StatelessWidget {
  const PatchPumpDrawerDeviceIcon({
    super.key,
    required this.color,
    this.size = 22,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _StrokeIconPainter(color: color, drawer: _drawPumpBody),
    );
  }
}

/// 绑定弹窗扫码入口：原型 bind-scan-icon-btn。
class PatchPumpScanFrameIcon extends StatelessWidget {
  const PatchPumpScanFrameIcon({
    super.key,
    required this.color,
    this.size = 20,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _StrokeIconPainter(color: color, drawer: _drawScanFrame),
    );
  }
}

enum PatchPumpAlarmGlyph { syringe, battery, warning, bell }

class PatchPumpAlarmGlyphIcon extends StatelessWidget {
  const PatchPumpAlarmGlyphIcon({
    super.key,
    required this.glyph,
    required this.color,
    this.size = 18,
  });

  final PatchPumpAlarmGlyph glyph;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _StrokeIconPainter(
        color: color,
        drawer: switch (glyph) {
          PatchPumpAlarmGlyph.syringe => _drawSyringe,
          PatchPumpAlarmGlyph.battery => _drawBattery,
          PatchPumpAlarmGlyph.warning => _drawWarning,
          PatchPumpAlarmGlyph.bell => _drawBell,
        },
      ),
    );
  }
}

class _StrokeIconPainter extends CustomPainter {
  const _StrokeIconPainter({required this.color, required this.drawer});

  final Color color;
  final void Function(Canvas canvas, Size size, Paint stroke) drawer;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * (2 / 24)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    drawer(canvas, size, stroke);
  }

  @override
  bool shouldRepaint(covariant _StrokeIconPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.drawer != drawer;
}

Offset _p(Size size, double x, double y) =>
    Offset(x / 24 * size.width, y / 24 * size.height);

void _drawGear(Canvas canvas, Size size, Paint stroke) {
  canvas.drawCircle(_p(size, 12, 12), size.width * (3 / 24), stroke);
  final center = _p(size, 12, 12);
  for (var i = 0; i < 8; i++) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(i * 3.141592653589793 / 4);
    canvas.translate(-center.dx, -center.dy);
    canvas.drawLine(_p(size, 12, 2.2), _p(size, 12, 5.4), stroke);
    canvas.restore();
  }
}

void _drawSliders(Canvas canvas, Size size, Paint stroke) {
  canvas.drawLine(_p(size, 4, 21), _p(size, 4, 14), stroke);
  canvas.drawLine(_p(size, 4, 10), _p(size, 4, 3), stroke);
  canvas.drawLine(_p(size, 12, 21), _p(size, 12, 12), stroke);
  canvas.drawLine(_p(size, 12, 8), _p(size, 12, 3), stroke);
  canvas.drawLine(_p(size, 20, 21), _p(size, 20, 16), stroke);
  canvas.drawLine(_p(size, 20, 12), _p(size, 20, 3), stroke);
  canvas.drawLine(_p(size, 1, 14), _p(size, 7, 14), stroke);
  canvas.drawLine(_p(size, 9, 8), _p(size, 15, 8), stroke);
  canvas.drawLine(_p(size, 17, 16), _p(size, 23, 16), stroke);
}

void _drawLock(Canvas canvas, Size size, Paint stroke) {
  final body = RRect.fromLTRBR(
    _p(size, 3, 11).dx,
    _p(size, 3, 11).dy,
    _p(size, 21, 22).dx,
    _p(size, 21, 22).dy,
    Radius.circular(size.width * (2 / 24)),
  );
  canvas.drawRRect(body, stroke);
  canvas.drawArc(
    Rect.fromCircle(center: _p(size, 12, 7), radius: size.width * (5 / 24)),
    3.141592653589793,
    3.141592653589793,
    false,
    stroke,
  );
  canvas.drawLine(_p(size, 7, 11), _p(size, 7, 7), stroke);
  canvas.drawLine(_p(size, 17, 11), _p(size, 17, 7), stroke);
}

void _drawChip(Canvas canvas, Size size, Paint stroke) {
  final body = RRect.fromLTRBR(
    _p(size, 5, 5).dx,
    _p(size, 5, 5).dy,
    _p(size, 19, 19).dx,
    _p(size, 19, 19).dy,
    Radius.circular(size.width * (2 / 24)),
  );
  canvas.drawRRect(body, stroke);
  canvas.drawLine(_p(size, 9, 2), _p(size, 9, 5), stroke);
  canvas.drawLine(_p(size, 15, 2), _p(size, 15, 5), stroke);
  canvas.drawLine(_p(size, 9, 19), _p(size, 9, 22), stroke);
  canvas.drawLine(_p(size, 15, 19), _p(size, 15, 22), stroke);
  canvas.drawLine(_p(size, 2, 9), _p(size, 5, 9), stroke);
  canvas.drawLine(_p(size, 2, 15), _p(size, 5, 15), stroke);
  canvas.drawLine(_p(size, 19, 9), _p(size, 22, 9), stroke);
  canvas.drawLine(_p(size, 19, 15), _p(size, 22, 15), stroke);
}

void _drawEyeOn(Canvas canvas, Size size, Paint stroke) {
  final eye = Path()
    ..moveTo(_p(size, 1, 12).dx, _p(size, 1, 12).dy)
    ..cubicTo(
      _p(size, 5, 4).dx,
      _p(size, 5, 4).dy,
      _p(size, 19, 4).dx,
      _p(size, 19, 4).dy,
      _p(size, 23, 12).dx,
      _p(size, 23, 12).dy,
    )
    ..cubicTo(
      _p(size, 19, 20).dx,
      _p(size, 19, 20).dy,
      _p(size, 5, 20).dx,
      _p(size, 5, 20).dy,
      _p(size, 1, 12).dx,
      _p(size, 1, 12).dy,
    );
  canvas.drawPath(eye, stroke);
  canvas.drawCircle(_p(size, 12, 12), size.width * (3 / 24), stroke);
}

void _drawEyeOff(Canvas canvas, Size size, Paint stroke) {
  canvas.drawLine(_p(size, 1, 1), _p(size, 23, 23), stroke);
  canvas.drawPath(
    Path()
      ..moveTo(_p(size, 17.94, 17.94).dx, _p(size, 17.94, 17.94).dy)
      ..cubicTo(
        _p(size, 16.2, 19.4).dx,
        _p(size, 16.2, 19.4).dy,
        _p(size, 14.2, 20).dx,
        _p(size, 14.2, 20).dy,
        _p(size, 12, 20).dx,
        _p(size, 12, 20).dy,
      )
      ..cubicTo(
        _p(size, 5, 20).dx,
        _p(size, 5, 20).dy,
        _p(size, 1, 12).dx,
        _p(size, 1, 12).dy,
        _p(size, 1, 12).dx,
        _p(size, 1, 12).dy,
      ),
    stroke,
  );
  canvas.drawCircle(_p(size, 12, 12), size.width * (3 / 24), stroke);
}

void _drawPumpBody(Canvas canvas, Size size, Paint stroke) {
  final body = RRect.fromLTRBR(
    _p(size, 6, 3).dx,
    _p(size, 6, 3).dy,
    _p(size, 18, 21).dx,
    _p(size, 18, 21).dy,
    Radius.circular(size.width * (3 / 24)),
  );
  canvas.drawRRect(body, stroke);
  canvas.drawCircle(_p(size, 12, 12), size.width * (2.2 / 24), stroke);
  canvas.drawLine(_p(size, 12, 7.2), _p(size, 12, 8.4), stroke);
  canvas.drawLine(_p(size, 12, 15.6), _p(size, 12, 16.8), stroke);
}

void _drawScanFrame(Canvas canvas, Size size, Paint stroke) {
  canvas.drawLine(_p(size, 7, 3), _p(size, 4, 3), stroke);
  canvas.drawLine(_p(size, 4, 3), _p(size, 4, 7), stroke);
  canvas.drawLine(_p(size, 17, 3), _p(size, 20, 3), stroke);
  canvas.drawLine(_p(size, 20, 3), _p(size, 20, 7), stroke);
  canvas.drawLine(_p(size, 7, 21), _p(size, 4, 21), stroke);
  canvas.drawLine(_p(size, 4, 21), _p(size, 4, 17), stroke);
  canvas.drawLine(_p(size, 17, 21), _p(size, 20, 21), stroke);
  canvas.drawLine(_p(size, 20, 21), _p(size, 20, 17), stroke);
  canvas.drawLine(_p(size, 4, 12), _p(size, 20, 12), stroke);
}

void _drawDoc(Canvas canvas, Size size, Paint stroke) {
  final page = Path()
    ..moveTo(_p(size, 14, 2).dx, _p(size, 14, 2).dy)
    ..lineTo(_p(size, 6, 2).dx, _p(size, 6, 2).dy)
    ..cubicTo(
      _p(size, 4.9, 2).dx,
      _p(size, 4.9, 2).dy,
      _p(size, 4, 2.9).dx,
      _p(size, 4, 2.9).dy,
      _p(size, 4, 4).dx,
      _p(size, 4, 4).dy,
    )
    ..lineTo(_p(size, 4, 20).dx, _p(size, 4, 20).dy)
    ..cubicTo(
      _p(size, 4, 21.1).dx,
      _p(size, 4, 21.1).dy,
      _p(size, 4.9, 22).dx,
      _p(size, 4.9, 22).dy,
      _p(size, 6, 22).dx,
      _p(size, 6, 22).dy,
    )
    ..lineTo(_p(size, 18, 22).dx, _p(size, 18, 22).dy)
    ..cubicTo(
      _p(size, 19.1, 22).dx,
      _p(size, 19.1, 22).dy,
      _p(size, 20, 21.1).dx,
      _p(size, 20, 21.1).dy,
      _p(size, 20, 20).dx,
      _p(size, 20, 20).dy,
    )
    ..lineTo(_p(size, 20, 8).dx, _p(size, 20, 8).dy)
    ..close();
  canvas.drawPath(page, stroke);
  canvas.drawLine(_p(size, 14, 2), _p(size, 14, 8), stroke);
  canvas.drawLine(_p(size, 14, 8), _p(size, 20, 8), stroke);
}

void _drawShield(Canvas canvas, Size size, Paint stroke) {
  final shield = Path()
    ..moveTo(_p(size, 12, 22).dx, _p(size, 12, 22).dy)
    ..cubicTo(
      _p(size, 12, 22).dx,
      _p(size, 12, 22).dy,
      _p(size, 20, 18).dx,
      _p(size, 20, 18).dy,
      _p(size, 20, 12).dx,
      _p(size, 20, 12).dy,
    )
    ..lineTo(_p(size, 20, 5).dx, _p(size, 20, 5).dy)
    ..lineTo(_p(size, 12, 2).dx, _p(size, 12, 2).dy)
    ..lineTo(_p(size, 4, 5).dx, _p(size, 4, 5).dy)
    ..lineTo(_p(size, 4, 12).dx, _p(size, 4, 12).dy)
    ..cubicTo(
      _p(size, 4, 18).dx,
      _p(size, 4, 18).dy,
      _p(size, 12, 22).dx,
      _p(size, 12, 22).dy,
      _p(size, 12, 22).dx,
      _p(size, 12, 22).dy,
    );
  canvas.drawPath(shield, stroke);
}

void _drawSyringe(Canvas canvas, Size size, Paint stroke) {
  final body = RRect.fromLTRBR(
    _p(size, 6, 2).dx,
    _p(size, 6, 2).dy,
    _p(size, 18, 22).dx,
    _p(size, 18, 22).dy,
    Radius.circular(size.width * (2 / 24)),
  );
  canvas.drawRRect(body, stroke);
  canvas.drawLine(_p(size, 9, 7), _p(size, 15, 7), stroke);
}

void _drawBattery(Canvas canvas, Size size, Paint stroke) {
  final body = RRect.fromLTRBR(
    _p(size, 6, 7).dx,
    _p(size, 6, 7).dy,
    _p(size, 18, 21).dx,
    _p(size, 18, 21).dy,
    Radius.circular(size.width * (2 / 24)),
  );
  canvas.drawRRect(body, stroke);
  canvas.drawLine(_p(size, 10, 7), _p(size, 10, 5), stroke);
  canvas.drawLine(_p(size, 10, 5), _p(size, 14, 5), stroke);
  canvas.drawLine(_p(size, 14, 5), _p(size, 14, 7), stroke);
}

void _drawWarning(Canvas canvas, Size size, Paint stroke) {
  final tri = Path()
    ..moveTo(_p(size, 10.3, 3.9).dx, _p(size, 10.3, 3.9).dy)
    ..lineTo(_p(size, 2.7, 17.1).dx, _p(size, 2.7, 17.1).dy)
    ..cubicTo(
      _p(size, 2.1, 18.2).dx,
      _p(size, 2.1, 18.2).dy,
      _p(size, 2.9, 19.7).dx,
      _p(size, 2.9, 19.7).dy,
      _p(size, 4.2, 19.7).dx,
      _p(size, 4.2, 19.7).dy,
    )
    ..lineTo(_p(size, 19.8, 19.7).dx, _p(size, 19.8, 19.7).dy)
    ..cubicTo(
      _p(size, 21.1, 19.7).dx,
      _p(size, 21.1, 19.7).dy,
      _p(size, 21.9, 18.2).dx,
      _p(size, 21.9, 18.2).dy,
      _p(size, 21.3, 17.1).dx,
      _p(size, 21.3, 17.1).dy,
    )
    ..lineTo(_p(size, 13.7, 3.9).dx, _p(size, 13.7, 3.9).dy)
    ..close();
  canvas.drawPath(tri, stroke);
  canvas.drawLine(_p(size, 12, 9), _p(size, 12, 13), stroke);
  canvas.drawCircle(_p(size, 12, 17), size.width * (0.8 / 24), stroke);
}

void _drawBell(Canvas canvas, Size size, Paint stroke) {
  final bell = Path()
    ..moveTo(_p(size, 18, 8).dx, _p(size, 18, 8).dy)
    ..cubicTo(
      _p(size, 18, 4.7).dx,
      _p(size, 18, 4.7).dy,
      _p(size, 15.3, 2).dx,
      _p(size, 15.3, 2).dy,
      _p(size, 12, 2).dx,
      _p(size, 12, 2).dy,
    )
    ..cubicTo(
      _p(size, 8.7, 2).dx,
      _p(size, 8.7, 2).dy,
      _p(size, 6, 4.7).dx,
      _p(size, 6, 4.7).dy,
      _p(size, 6, 8).dx,
      _p(size, 6, 8).dy,
    )
    ..cubicTo(
      _p(size, 6, 15).dx,
      _p(size, 6, 15).dy,
      _p(size, 3, 17).dx,
      _p(size, 3, 17).dy,
      _p(size, 3, 17).dx,
      _p(size, 3, 17).dy,
    )
    ..lineTo(_p(size, 21, 17).dx, _p(size, 21, 17).dy);
  canvas.drawPath(bell, stroke);
  canvas.drawArc(
    Rect.fromCenter(
      center: _p(size, 12, 21),
      width: size.width * (4 / 24),
      height: size.width * (3 / 24),
    ),
    3.141592653589793,
    3.141592653589793,
    false,
    stroke,
  );
}
