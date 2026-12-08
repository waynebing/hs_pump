import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/utouch_insulin_pump_chart.dart';
import 'package:ecare_health_flutter/utils/linechart_utils.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

/// 贴敷泵首页胰岛素图谱：只画基础率和大剂量，坐标轴单位为 U。
class PatchPumpHomeChart {
  PatchPumpHomeChart({
    required this.chartHours,
    required this.segments,
    this.lastBolus,
    this.showBasal = true,
    this.showBolus = true,
    this.boundAt,
    DateTime? now,
  }) : now = now ?? DateTime.now();

  final int chartHours;
  final List<PatchPumpBasalSegment> segments;
  final PatchPumpBolusRecord? lastBolus;
  final bool showBasal;
  final bool showBolus;
  final DateTime? boundAt;
  final DateTime now;

  static const double chartHeight = 200;
  static const double leftReserved = UtouchInsulinPumpChart.chartLeftReserved;
  static const double bottomReserved =
      UtouchInsulinPumpChart.chartBottomReserved;
  static const double rightReserved = UtouchInsulinPumpChart.chartRightReserved;

  double insulinMaxY = 10;
  double insulinIntervalY = 2;

  void prepareAxis() {
    InsulinPump24hChartAxis.refresh(chartHours: chartHours);
    final axis = InsulinPump24hChartAxis.current;
    double peak = 0;
    for (final segment in segments) {
      if (segment.unitsPerHour > peak) {
        peak = segment.unitsPerHour;
      }
    }
    if (lastBolus != null &&
        _isVisibleTime(lastBolus!.finishedAt, axis) &&
        lastBolus!.units > peak) {
      peak = lastBolus!.units;
    }
    if (peak < 10) {
      insulinMaxY = 10;
      insulinIntervalY = 2;
    } else {
      insulinIntervalY = 5;
      insulinMaxY = ((peak / 5).ceil() + 1) * 5;
    }
  }

  LineChartData backgroundChart() {
    prepareAxis();
    final axis = InsulinPump24hChartAxis.current;
    return LineChartData(
      lineTouchData: const LineTouchData(enabled: false),
      lineBarsData: const [],
      gridData: GlucoseAlertLineChart.buildCgmMeasureGridData(
        verticalInterval: axis.gridInterval,
        checkToShowVerticalLine: axis.shouldShowGridLine,
      ),
      titlesData: FlTitlesData(
        show: true,
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: bottomReserved,
            getTitlesWidget: InsulinPump24hChartAxis.bottomTitleWidget,
            interval: axis.gridInterval,
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: leftReserved,
            interval: insulinIntervalY,
            getTitlesWidget: _leftTitle,
          ),
        ),
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: rightReserved,
            interval: insulinIntervalY,
            getTitlesWidget: (value, meta) => const SizedBox.shrink(),
          ),
        ),
      ),
      borderData: FlBorderData(
        show: true,
        border: Border.all(color: COLOR_E0E2E5),
      ),
      minX: 0,
      maxX: axis.maxX,
      minY: 0,
      maxY: insulinMaxY,
    );
  }

  LineChartData basalChart() {
    prepareAxis();
    final axis = InsulinPump24hChartAxis.current;
    return LineChartData(
      lineTouchData: const LineTouchData(enabled: false),
      gridData: const FlGridData(show: false),
      titlesData: _overlayTitles(),
      borderData: UtouchInsulinPumpChart.insulinPumpOverlayBorder(),
      minX: 0,
      maxX: axis.maxX,
      minY: 0,
      maxY: insulinMaxY,
      lineBarsData: showBasal ? _basalBars(axis) : const [],
    );
  }

  LineChartData bolusChart() {
    prepareAxis();
    final axis = InsulinPump24hChartAxis.current;
    return LineChartData(
      lineTouchData: const LineTouchData(enabled: false),
      gridData: const FlGridData(show: false),
      titlesData: _overlayTitles(),
      borderData: UtouchInsulinPumpChart.insulinPumpOverlayBorder(),
      minX: 0,
      maxX: axis.maxX,
      minY: 0,
      maxY: insulinMaxY,
      lineBarsData: showBolus ? _bolusBars(axis) : const [],
    );
  }

  FlTitlesData _overlayTitles() {
    final axis = InsulinPump24hChartAxis.current;
    Widget empty(double value, TitleMeta meta) => const SizedBox.shrink();
    return FlTitlesData(
      show: true,
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: bottomReserved,
          interval: axis.gridInterval,
          getTitlesWidget: empty,
        ),
      ),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: leftReserved,
          interval: insulinIntervalY,
          getTitlesWidget: empty,
        ),
      ),
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: rightReserved,
          interval: insulinIntervalY,
          getTitlesWidget: empty,
        ),
      ),
    );
  }

  Widget _leftTitle(double value, TitleMeta meta) {
    return SideTitleWidget(
      meta: meta,
      space: 4,
      child: Text(
        '${value.toInt()}',
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_10,
          color: COLOR_999999,
        ),
      ),
    );
  }

  bool _isVisibleTime(DateTime time, InsulinPump24hChartAxis axis) {
    if (!_isInDataWindow(time, axis)) return false;
    return !time.isAfter(now) &&
        (boundAt == null || !time.isBefore(boundAt!));
  }

  DateTime _dataStart(InsulinPump24hChartAxis axis) {
    var start = axis.axisStart;
    final bound = boundAt;
    if (bound != null && bound.isAfter(start)) {
      start = bound;
    }
    return start;
  }

  DateTime _dataEnd(InsulinPump24hChartAxis axis) {
    var end = axis.axisEnd;
    if (now.isBefore(end)) {
      end = now;
    }
    return end;
  }

  bool _isInDataWindow(DateTime time, InsulinPump24hChartAxis axis) {
    final start = _dataStart(axis);
    final end = _dataEnd(axis);
    if (!start.isBefore(end) && start != end) {
      return false;
    }
    return !time.isBefore(start) && !time.isAfter(end);
  }

  List<LineChartBarData> _basalBars(InsulinPump24hChartAxis axis) {
    if (segments.isEmpty) return const [];
    final visibleStart = _dataStart(axis);
    final visibleEnd = _dataEnd(axis);
    if (!visibleStart.isBefore(visibleEnd)) return const [];
    final spots = <FlSpot>[];
    final days = <DateTime>{
      DateTime(axis.axisStart.year, axis.axisStart.month, axis.axisStart.day),
      DateTime(axis.axisEnd.year, axis.axisEnd.month, axis.axisEnd.day),
    };
    final sorted = [...segments]
      ..sort((a, b) => a.startSecond.compareTo(b.startSecond));
    for (final day in days) {
      for (final segment in sorted) {
        final start = day.add(Duration(seconds: segment.startSecond));
        final end = day.add(Duration(seconds: segment.endSecond));
        if (end.isBefore(visibleStart) || !start.isBefore(visibleEnd)) {
          continue;
        }
        final actualStart =
            start.isAfter(visibleStart) ? start : visibleStart;
        final actualEnd = end.isAfter(visibleEnd) ? visibleEnd : end;
        if (!actualEnd.isAfter(actualStart)) {
          continue;
        }
        spots.add(FlSpot(axis.xForTime(actualStart), segment.unitsPerHour));
        spots.add(FlSpot(axis.xForTime(actualEnd), segment.unitsPerHour));
      }
    }
    spots.sort((a, b) => a.x.compareTo(b.x));
    if (spots.isEmpty) return const [];
    return [
      LineChartBarData(
        spots: spots,
        isStepLineChart: true,
        color: patchPumpHomePrimary,
        barWidth: 1.5,
        dotData: const FlDotData(show: false),
        belowBarData: BarAreaData(
          show: true,
          cutOffY: UtouchInsulinPumpChart.chartBottomReserved /
              PatchPumpHomeChart.chartHeight *
              insulinMaxY,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              patchPumpHomePrimaryLight,
              patchPumpHomePrimaryLight.withValues(alpha: 0.45),
              Colors.transparent,
            ],
          ),
        ),
      ),
    ];
  }

  List<LineChartBarData> _bolusBars(InsulinPump24hChartAxis axis) {
    final bolus = lastBolus;
    if (bolus == null ||
        bolus.units <= 0 ||
        !_isVisibleTime(bolus.finishedAt, axis)) {
      return const [];
    }
    final x = axis.xForTime(bolus.finishedAt);
    return [
      LineChartBarData(
        spots: [FlSpot(x, 0), FlSpot(x, bolus.units)],
        color: patchPumpHomeOrange,
        barWidth: UtouchInsulinPumpChart.bolusBarWidth,
        isStrokeCapRound: false,
        dotData: const FlDotData(show: false),
      ),
    ];
  }
}
