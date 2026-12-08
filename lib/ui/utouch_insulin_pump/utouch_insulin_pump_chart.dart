import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/entity/pump_data_entity.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/utouch_insulin_pump_state.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';
import 'package:ecare_health_flutter/utils/linechart_utils.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

/// 联影泵「胰岛素与血糖图谱」图表构建。
class UtouchInsulinPumpChart {
  static DateTime? parsePumpTime(String? raw) {
    final ms = PumpDateUtils.parseRecordEpochMs(raw);
    if (ms > 0) {
      return DateTime.fromMillisecondsSinceEpoch(ms);
    }
    return CgmMeasureChartAxis.parseMeasureTime(raw);
  }

  UtouchInsulinPumpChart(this.state);

  final UtouchInsulinPumpState state;

  /// 每次绘制前按当前时间和所选窗口（3/6/12/24h）重算横轴与纵轴范围。
  void _ensureChartAxisReady() {
    prepareAxis(state);
  }

  static const double glucoseMaxY = 20;
  static const double glucoseIntervalY = 5;
  static const Color basalColor = COLOR_63AE88;
  static const Color bolusColor = Color(0xFFFDA204);
  static const double bolusBarWidth = 6;
  static const double bolusTopRadiusPx = 3;
  /// 柱高（px）不超过该值时顶部不做圆角，避免细柱被圆帽画成圆点。
  static double get _bolusFlatTopMaxHeightPx => bolusTopRadiusPx * 2;

  /// 与血糖层 fl_chart 左/底 titles reservedSize 一致，叠加层须相同才能横轴对齐。
  static const double chartLeftReserved = 20;
  static const double chartBottomReserved = 18;
  static const double chartRightReserved = 20;
  /// 与 [utouch_insulin_pump_view] 图表总高度一致。
  static const double chartTotalHeightPx = 220;
  /// 绘图区高度（总高度减底轴预留），用于 Y 轴像素换算。
  static const double bolusPlotHeightPx = chartTotalHeightPx - chartBottomReserved;

  /// 基础率阴影下缘截止 Y，避免填充遮挡底轴时间标签。
  static double _basalBelowFillCutOffY(double maxY) =>
      chartBottomReserved / chartTotalHeightPx * maxY;

  /// 与 AI 对话趋势图一致的曲线下方渐变阴影（[GlucoseAlertLineChart.buildLineChartData]）。
  BarAreaData _basalBelowBarArea(double maxY) => BarAreaData(
    show: true,
    cutOffY: _basalBelowFillCutOffY(maxY),
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        COLOR_1963AE88,
        COLOR_1963AE88,
        Colors.transparent
      ],
    ),
  );

  /// 与血糖层相同的边距占位（showTitles 须为 true，reservedSize 才会生效）。
  FlTitlesData _overlayTitles({required bool showRightLabels}) {
    final axis = InsulinPump24hChartAxis.current;
    Widget emptyTitle(double value, TitleMeta meta) => const SizedBox.shrink();
    return FlTitlesData(
      show: true,
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: chartBottomReserved,
          interval: axis.gridInterval,
          getTitlesWidget: emptyTitle,
        ),
      ),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: chartLeftReserved,
          interval: 5,
          getTitlesWidget: emptyTitle,
        ),
      ),
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          getTitlesWidget: showRightLabels ? rightTitleWidgets : emptyTitle,
          reservedSize: chartRightReserved,
          interval: state.insulinIntervalY,
        ),
      ),
    );
  }

  FlTitlesData _glucoseTitlesWithRightGutter(FlTitlesData titles) {
    Widget emptyTitle(double value, TitleMeta meta) => const SizedBox.shrink();
    return titles.copyWith(
      rightTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: chartRightReserved,
          interval: state.insulinIntervalY,
          getTitlesWidget: emptyTitle,
        ),
      ),
    );
  }

  Widget rightTitleWidgets(double value, TitleMeta meta) {
    final style = TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_10,
      color: COLOR_999999,
    );
    return SideTitleWidget(
      meta: meta,
      space: 5,
      child: Text('${value.toInt()}', style: style),
    );
  }

  /// 透明边框，与血糖层 [FlBorderData] 占位一致，避免绘图区水平偏移。
  static FlBorderData insulinPumpOverlayBorder() {
    return FlBorderData(
      show: true,
      border: Border.all(color: Colors.transparent),
    );
  }

  /// 按传感器类型构建泵页 CGM 完整 [LineChartData]（供背景层与曲线层拆分复用）。
  LineChartData _buildInsulinGlucoseChartData() {
    if (state.patient?.sensorType == SensorType.EAGLENOS_TYPE) {
      final chart = EaglenosCGMChart();
      chart.setData(state.mCgmDataList, state.patient);
      return chart.eaglenosInsulinCGMChart();
    }
    if (state.patient?.sensorType == SensorType.LIBRE2_TYPE) {
      final chart = Libre2GlucoseChart();
      chart.setData(state.mCgmDataList, state.patient, state.mRealTimeData);
      return chart.libre2InsulinChart();
    }
    final chart = LibreHGlucoseChart();
    chart.setData(state.mCgmDataList, state.patient);
    return chart.insulinGlucoseChart();
  }

  /// 最底层：竖向网格、阈值横向虚线、达标区底色、边框与左/底轴标题。
  /// 网格须在本层绘制（Stack 底层），基础率/大剂量/CGM 叠在上层，避免 fl_chart 同层 grid 盖住折线。
  LineChartData chartBackgroundLineChart() {
    _ensureChartAxisReady();
    final data = _buildInsulinGlucoseChartData();
    final axis = InsulinPump24hChartAxis.current;
    return data.copyWith(
      lineTouchData: const LineTouchData(enabled: false),
      lineBarsData: const [],
      gridData: GlucoseAlertLineChart.buildCgmMeasureGridData(
        verticalInterval: axis.gridInterval,
        checkToShowVerticalLine: axis.shouldShowGridLine,
      ),
      titlesData: _glucoseTitlesWithRightGutter(data.titlesData),
      extraLinesData: const ExtraLinesData(),
    );
  }

  /// 仅绘制 CGM 曲线（装饰由 [chartBackgroundLineChart] 承担）。
  LineChartData glucoseLineChart() {
    _ensureChartAxisReady();
    final data = _buildInsulinGlucoseChartData();
    return data.copyWith(
      lineBarsData: state.showGlucoseChart ? data.lineBarsData : [],
      gridData: const FlGridData(show: false),
      rangeAnnotations: const RangeAnnotations(),
      borderData: insulinPumpOverlayBorder(),
      titlesData: _overlayTitles(showRightLabels: false),
      extraLinesData: const ExtraLinesData(),
    );
  }

  LineChartData _emptyOverlayChart({required bool showRightLabels}) {
    _ensureChartAxisReady();
    final axis = InsulinPump24hChartAxis.current;
    return LineChartData(
      lineTouchData: const LineTouchData(enabled: false),
      gridData: const FlGridData(show: false),
      titlesData: _overlayTitles(showRightLabels: showRightLabels),
      borderData: insulinPumpOverlayBorder(),
      minX: 0,
      maxX: axis.maxX,
      minY: 0,
      maxY: state.insulinMaxY,
      lineBarsData: const [],
    );
  }

  LineChartData basalLineChart() {
    if (!state.showBasalChart) {
      return _emptyOverlayChart(showRightLabels: false);
    }
    _ensureChartAxisReady();
    final axis = InsulinPump24hChartAxis.current;
    return LineChartData(
      lineTouchData: LineTouchData(enabled: false),
      gridData: const FlGridData(show: false),
      titlesData: _overlayTitles(showRightLabels: false),
      borderData: insulinPumpOverlayBorder(),
      minX: 0,
      maxX: axis.maxX,
      minY: 0,
      maxY: state.insulinMaxY,
      lineBarsData: _basalLineBars(axis),
    );
  }

  LineChartData bolusLineChart() {
    if (!state.showBolusChart) {
      return _emptyOverlayChart(showRightLabels: true);
    }
    _ensureChartAxisReady();
    final axis = InsulinPump24hChartAxis.current;
    return LineChartData(
      lineTouchData: const LineTouchData(enabled: false),
      gridData: const FlGridData(show: false),
      titlesData: _overlayTitles(showRightLabels: true),
      borderData: insulinPumpOverlayBorder(),
      minX: 0,
      maxX: axis.maxX,
      minY: 0,
      maxY: state.insulinMaxY,
      lineBarsData: _bolusLineBars(axis),
    );
  }

  /// 大剂量柱顶剂量标签（Stack 最上层绘制，不受 fl_chart 裁剪）。
  Widget bolusDoseLabelsLayer() {
    if (!state.showBolusChart) {
      return const SizedBox.shrink();
    }
    _ensureChartAxisReady();
    return LayoutBuilder(
      builder: (context, constraints) {
        return CustomPaint(
          size: Size(constraints.maxWidth, constraints.maxHeight),
          painter: _BolusDoseLabelsPainter(
            chart: this,
            chartSize: Size(constraints.maxWidth, constraints.maxHeight),
          ),
        );
      },
    );
  }

  List<LineChartBarData> _basalLineBars(InsulinPump24hChartAxis axis) {
    final basalList = List<PumpDataPumpBasal>.from(state.pumpData?.pumpBasal ?? []);
    if (basalList.isEmpty) {
      return [];
    }
    basalList.sort((a, b) {
      final ta = parsePumpTime(a.startTime) ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final tb = parsePumpTime(b.startTime) ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return ta.compareTo(tb);
    });
    final segments = _splitBasalByContinuity(basalList);
    final lines = <LineChartBarData>[];
    for (final group in segments) {
      final spots = <FlSpot>[];
      for (final basal in group) {
        final start = parsePumpTime(basal.startTime);
        final end = parsePumpTime(basal.endTime);
        if (start == null || end == null) continue;
        if (end.isBefore(axis.axisStart) || start.isAfter(axis.axisEnd)) {
          continue;
        }
        final actualStart = start.isAfter(axis.axisStart) ? start : axis.axisStart;
        final actualEnd = end.isBefore(axis.axisEnd) ? end : axis.axisEnd;
        final rate = InsulinDosageFormat.toStorageDouble(basal.baseRate ?? 0) ??
            basal.baseRate ??
            0;
        if (!axis.isInWindow(actualStart)) {
          continue;
        }
        if (actualStart.isBefore(actualEnd)) {
          spots.add(FlSpot(axis.xForTime(actualStart), rate));
          if (axis.isInWindow(actualEnd)) {
            spots.add(FlSpot(axis.xForTime(actualEnd), rate));
          }
        } else {
          // 零时长区间：输注量按 0 计，图谱仍展示该时刻的基础率（阶梯转折点）。
          spots.add(FlSpot(axis.xForTime(actualStart), rate));
        }
      }
      spots.sort((a, b) => a.x.compareTo(b.x));
      if (spots.isNotEmpty) {
        lines.add(LineChartBarData(
          spots: spots,
          isStepLineChart: true,
          color: basalColor,
          barWidth: 1.5,
          dotData: const FlDotData(show: false),
          belowBarData: _basalBelowBarArea(state.insulinMaxY),
        ));
      }
    }
    return lines;
  }

  static DateTime? bolusChartTime(PumpDataPumpBolus bolus) {
    return parsePumpTime(PumpDateUtils.bolusDisplayTime(
      measureTime: bolus.measureTime,
      measureEndTime: bolus.measureEndTime,
    ));
  }

  List<LineChartBarData> _bolusLineBars(InsulinPump24hChartAxis axis) {
    final bolusList = state.pumpData?.pumpBolus ?? [];
    final bars = <LineChartBarData>[];
    final maxY = state.insulinMaxY;
    for (final bolus in bolusList) {
      final t = bolusChartTime(bolus);
      final dose = InsulinDosageFormat.toStorageDouble(bolus.dose ?? 0) ??
          bolus.dose ??
          0;
      if (t == null || !axis.isInWindow(t) || dose <= 0) continue;
      final x = axis.xForTime(t);
      bars.addAll(_bolusBarSegments(x, dose, maxY));
    }
    return bars;
  }

  /// 柱身方底 + 顶部短段圆帽，模拟柱状图顶部圆弧。
  /// 剂量标签由 [bolusDoseLabelsLayer] 单独绘制，避免相邻柱互相遮挡。
  List<LineChartBarData> _bolusBarSegments(
    double x,
    double dose,
    double maxY,
  ) {
    const dotHidden = FlDotData(show: false);
    if (maxY <= 0) {
      return [];
    }
    final barHeightPx = dose / maxY * bolusPlotHeightPx;
    if (barHeightPx <= _bolusFlatTopMaxHeightPx) {
      return [
        LineChartBarData(
          spots: [FlSpot(x, 0), FlSpot(x, dose)],
          color: bolusColor,
          barWidth: bolusBarWidth,
          isStrokeCapRound: false,
          dotData: dotHidden,
        ),
      ];
    }
    final capPx = bolusTopRadiusPx.clamp(0.0, barHeightPx / 2);
    final topCapDataY = capPx / bolusPlotHeightPx * maxY;
    final bodyTop = dose - topCapDataY;
    if (bodyTop <= 0) {
      return [
        LineChartBarData(
          spots: [FlSpot(x, 0), FlSpot(x, dose)],
          color: bolusColor,
          barWidth: bolusBarWidth,
          isStrokeCapRound: false,
          dotData: dotHidden,
        ),
      ];
    }
    return [
      LineChartBarData(
        spots: [FlSpot(x, 0), FlSpot(x, bodyTop)],
        color: bolusColor,
        barWidth: bolusBarWidth,
        isStrokeCapRound: false,
        dotData: dotHidden,
      ),
      LineChartBarData(
        spots: [FlSpot(x, bodyTop), FlSpot(x, dose)],
        color: bolusColor,
        barWidth: bolusBarWidth,
        isStrokeCapRound: true,
        dotData: dotHidden,
      ),
    ];
  }

  List<List<PumpDataPumpBasal>> _splitBasalByContinuity(List<PumpDataPumpBasal> list) {
    if (list.isEmpty) return [];
    const gapToleranceMs = 60 * 1000;
    final result = <List<PumpDataPumpBasal>>[];
    var group = <PumpDataPumpBasal>[list.first];
    for (var i = 1; i < list.length; i++) {
      final cur = list[i];
      final prevEnd = parsePumpTime(group.last.endTime);
      final curStart = parsePumpTime(cur.startTime);
      final gapMs = (prevEnd != null && curStart != null)
          ? curStart.difference(prevEnd).inMilliseconds
          : null;
      if (gapMs != null && gapMs >= 0 && gapMs <= gapToleranceMs) {
        group.add(cur);
      } else {
        result.add(group);
        group = [cur];
      }
    }
    result.add(group);
    return result;
  }

  static void prepareAxis(UtouchInsulinPumpState state) {
    InsulinPump24hChartAxis.refresh(chartHours: state.chartHours);
    final axis = InsulinPump24hChartAxis.current;
    double maxDose = 0;
    for (final bolus in state.pumpData?.pumpBolus ?? []) {
      final t = bolusChartTime(bolus);
      if (t == null || !axis.isInWindow(t)) {
        continue;
      }
      if ((bolus.dose ?? 0) > maxDose) {
        maxDose = bolus.dose ?? 0;
      }
    }
    double maxBasal = state.currentBasal;
    for (final basal in state.pumpData?.pumpBasal ?? []) {
      final start = parsePumpTime(basal.startTime);
      final end = parsePumpTime(basal.endTime);
      if (start == null || end == null) {
        continue;
      }
      if (end.isBefore(axis.axisStart) || start.isAfter(axis.axisEnd)) {
        continue;
      }
      if ((basal.baseRate ?? 0) > maxBasal) {
        maxBasal = basal.baseRate ?? 0;
      }
    }
    final peak = maxDose > maxBasal ? maxDose : maxBasal;
    _applyInsulinAxisScale(state, peak);
  }

  /// 右侧 Y 轴刻度：
  /// - peak 小于 10：0,2,4,6,8,10（maxY=10，步长 2）
  /// - peak ≥ 10：0,5,10,15（maxY=15）；≥15 → 0…20；≥20 → 0…25，依此类推（步长 5）
  static void _applyInsulinAxisScale(UtouchInsulinPumpState state, double peak) {
    if (peak < 10) {
      state.insulinMaxY = 10;
      state.insulinIntervalY = 2;
      return;
    }
    state.insulinIntervalY = 5;
    state.insulinMaxY = ((peak / 5).ceil() + 1) * 5;
  }

  static void resolveRecentBolus(UtouchInsulinPumpState state) {
    final list = List<PumpDataPumpBolus>.from(state.pumpData?.pumpBolus ?? []);
    list.sort((a, b) {
      final ta = bolusChartTime(a) ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final tb = bolusChartTime(b) ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return tb.compareTo(ta);
    });
    state.lastBolusDose = -1;
    state.lastBolusMeasureTime = '';
    for (final bolus in list) {
      if ((bolus.dose ?? 0) <= 0) continue;
      state.lastBolusDose =
          InsulinDosageFormat.toStorageDouble(bolus.dose ?? 0) ??
              bolus.dose ??
              0;
      state.lastBolusMeasureTime = PumpDateUtils.bolusDisplayTime(
            measureTime: bolus.measureTime,
            measureEndTime: bolus.measureEndTime,
          ) ??
          '';
      break;
    }
  }
}

class _BolusDoseLabelsPainter extends CustomPainter {
  _BolusDoseLabelsPainter({
    required this.chart,
    required this.chartSize,
  });

  final UtouchInsulinPumpChart chart;
  final Size chartSize;

  static TextStyle get _labelStyle => TextStyle(
        fontSize: CommonTextStyles.TEXT_SIZE_10,
        color: COLOR_666666,
      );

  @override
  void paint(Canvas canvas, Size size) {
    final plotLeft = UtouchInsulinPumpChart.chartLeftReserved;
    final plotRight = size.width - UtouchInsulinPumpChart.chartRightReserved;
    final plotBottom = size.height - UtouchInsulinPumpChart.chartBottomReserved;
    final plotWidth = plotRight - plotLeft;
    final plotHeight = plotBottom;
    if (plotWidth <= 0 || plotHeight <= 0) {
      return;
    }

    final axis = InsulinPump24hChartAxis.current;
    final maxX = axis.maxX;
    final maxY = chart.state.insulinMaxY;
    if (maxX <= 0 || maxY <= 0) {
      return;
    }

    const gap = 4.0;

    for (final bolus in chart.state.pumpData?.pumpBolus ?? []) {
      final t = UtouchInsulinPumpChart.bolusChartTime(bolus);
      final dose = InsulinDosageFormat.toStorageDouble(bolus.dose ?? 0) ??
          bolus.dose ??
          0;
      if (t == null || !axis.isInWindow(t) || dose <= 0) {
        continue;
      }

      final x = plotLeft + axis.xForTime(t) / maxX * plotWidth;
      final barTopY = plotBottom - dose / maxY * plotHeight;
      final label = '${InsulinDosageFormat.forDoseDisplay(dose)}U';
      final textPainter = TextPainter(
        text: TextSpan(text: label, style: _labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();

      final centeredX = x - textPainter.width / 2;
      final textX = centeredX.clamp(plotLeft, plotRight - textPainter.width);
      final textOffset = Offset(
        textX,
        barTopY - textPainter.height - gap - UtouchInsulinPumpChart.bolusTopRadiusPx,
      );
      textPainter.paint(canvas, textOffset);
    }
  }

  @override
  bool shouldRepaint(covariant _BolusDoseLabelsPainter oldDelegate) {
    return oldDelegate.chart.state != chart.state ||
        oldDelegate.chartSize != chartSize;
  }
}
