import 'dart:math' as math;

import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_temp_basal_preview.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/basal_setting/utouch_basal_chart_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 对照原型临时基础率柱图：蓝色临时柱 + 绿色虚线原速率。
class PatchPumpBasalOverlayChart extends StatelessWidget {
  const PatchPumpBasalOverlayChart({
    super.key,
    required this.bars,
    this.height,
  });

  final List<PatchPumpTempBasalBar> bars;
  final double? height;

  static const double _minSegmentWidth = 54;
  static const double _timeRowHeight = 14;

  @override
  Widget build(BuildContext context) {
    if (bars.isEmpty) return SizedBox(height: height ?? 200.w);
    return SizedBox(
      height: height ?? 200.w,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final flex = bars.map((bar) => math.max(1, bar.flexMinutes)).toList();
          final widths = UtouchBasalChartLayout.segmentDisplayWidths(
            totalWidth: constraints.maxWidth,
            flexMinutes: flex,
            minSegmentWidth: _minSegmentWidth.w,
          );
          final contentWidth = UtouchBasalChartLayout.contentWidth(widths);
          final body = Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(bars.length, (index) {
                  return SizedBox(
                    width: widths[index],
                    child: _bar(index, bars[index]),
                  );
                }),
              ),
              SizedBox(height: 4.w),
              SizedBox(
                height: _timeRowHeight.w,
                width: contentWidth,
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: _timeLabels(widths),
                ),
              ),
            ],
          );
          if (contentWidth > constraints.maxWidth + 0.5) {
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: SizedBox(width: contentWidth, child: body),
            );
          }
          return ClipRect(child: body);
        },
      ),
    );
  }

  double get _maxRate {
    var max = 0.0;
    for (final bar in bars) {
      max = math.max(max, bar.rateUph);
      max = math.max(max, bar.origRateUph);
    }
    return max <= 0 ? 1 : max;
  }

  Widget _bar(int index, PatchPumpTempBasalBar bar) {
    final ratio = (bar.rateUph / _maxRate).clamp(0.08, 1.0);
    final origRatio = (bar.origRateUph / _maxRate).clamp(0.0, 1.0);
    final barHeight = 150.w * ratio;
    final origHeight = 150.w * origRatio;
    final first = index == 0;
    final last = index == bars.length - 1;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 0.5.w),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: Text(
                InsulinDosageFormat.forDoseDisplay(bar.rateUph),
                maxLines: 1,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_11,
                  color: bar.isTemp
                      ? patchPumpHomePrimary
                      : patchPumpHomeGreen,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          SizedBox(height: 6.w),
          SizedBox(
            height: math.max(barHeight, origHeight),
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                if (bar.isTemp)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: origHeight,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(color: COLOR_63AE88, width: 1.5.w),
                          left: BorderSide(
                            color: COLOR_63AE88,
                            width: 1.5.w,
                            style: BorderStyle.solid,
                          ),
                          right: BorderSide(
                            color: COLOR_63AE88,
                            width: 1.5.w,
                          ),
                        ),
                      ),
                      child: CustomPaint(
                        painter: _DashedRectPainter(color: COLOR_63AE88),
                      ),
                    ),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: barHeight,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: bar.isTemp ? patchPumpHomePrimary : COLOR_63AE88,
                        width: 1.w,
                      ),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(first ? 6.w : 0),
                        topRight: Radius.circular(last ? 6.w : 0),
                      ),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: bar.isTemp
                            ? const [Color(0xFFCDE4FF), Color(0xFF7EB6F8)]
                            : const [Color(0xFFCDEED9), Color(0xFF8AD9A9)],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _timeLabels(List<double> widths) {
    if (bars.isEmpty || widths.isEmpty) return const [];
    final labels = <Widget>[
      Positioned(
        left: 0,
        top: 0,
        child: Text(bars.first.startLabel, style: _timeStyle),
      ),
    ];
    var x = 0.0;
    for (var i = 0; i < bars.length - 1; i++) {
      x += widths[i];
      labels.add(
        Positioned(
          left: x,
          top: 0,
          child: FractionalTranslation(
            translation: const Offset(-0.5, 0),
            child: Text(bars[i].endLabel, style: _timeStyle),
          ),
        ),
      );
    }
    labels.add(
      Positioned(
        right: 0,
        top: 0,
        child: Text(bars.last.endLabel, style: _timeStyle),
      ),
    );
    return labels;
  }

  TextStyle get _timeStyle => TextStyle(
        fontSize: CommonTextStyles.TEXT_SIZE_10,
        color: COLOR_999999,
      );
}

class _DashedRectPainter extends CustomPainter {
  _DashedRectPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    const dash = 4.0;
    const gap = 3.0;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(math.min(x + dash, size.width), 0), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRectPainter oldDelegate) =>
      oldDelegate.color != color;
}
