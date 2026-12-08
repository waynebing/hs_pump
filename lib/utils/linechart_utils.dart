import 'dart:collection';
import 'dart:math' as math;

import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:intl/intl.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/entity/ai_report_details_entity.dart';
import 'package:ecare_health_flutter/entity/ai_history_dialogue_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:ecare_health_flutter/utils/quartile_map_utils.dart';

/// CGM 测量页趋势图横轴：固定 6 个等分区间纵线，底部 HH:mm，右端半小向上取整。
///
/// - [anchorToLatestData] false（Libre2 / 晶捷）：右端为「当前时间」与数据/实时值中最晚者，窗口随时间前移。
/// - [anchorToLatestData] true（LibreH）：右端仅为数据中最晚测量时间，取该时刻往前 chartHours 的「最后 N 小时」数据。
class CgmMeasureChartAxis {
  CgmMeasureChartAxis({
    required this.chartHours,
    required this.axisStart,
    required this.axisEnd,
  });

  final int chartHours;
  final DateTime axisStart;
  final DateTime axisEnd;

  /// 横轴总跨度（分钟）：3h→180，6h→360，12h→720，24h→1440
  double get maxX => chartHours * 60.0;

  /// 纵线间隔（分钟）：3h→30，6h→60，12h→120，24h→240
  double get gridInterval => chartHours * 10.0;

  static const int segmentCount = 6;

  static DateTime? parseMeasureTime(String? raw) {
    final String s = (raw ?? '').trim();
    if (s.isEmpty) return null;
    DateTime? dt = DateTime.tryParse(s);
    if (dt != null) return dt;
    if (s.contains(' ') && s.length >= 16) {
      dt = DateTime.tryParse(s.replaceFirst(' ', 'T'));
    }
    return dt;
  }

  /// 非整点/半点向上取整到 :00 或 :30（12:28→12:30，12:34→13:00）。
  static DateTime ceilHalfHourLocal(DateTime instant) {
    final DateTime l = instant.isUtc ? instant.toLocal() : instant;
    final bool onGrid = (l.minute == 0 || l.minute == 30) &&
        l.second == 0 &&
        l.millisecond == 0 &&
        l.microsecond == 0;
    if (onGrid) {
      return DateTime(l.year, l.month, l.day, l.hour, l.minute);
    }
    if (l.minute < 30) {
      return DateTime(l.year, l.month, l.day, l.hour, 30);
    }
    return DateTime(l.year, l.month, l.day, l.hour + 1, 0);
  }

  static DateTime? _latestMeasureTime(
    List<CgmDataData> dataList, {
    CgmDataData? realTimeData,
  }) {
    DateTime? latest;
    void consider(String? raw) {
      final DateTime? t = parseMeasureTime(raw);
      if (t == null) return;
      if (latest == null || t.isAfter(latest!)) {
        latest = t;
      }
    }

    for (final CgmDataData d in dataList) {
      consider(d.measureTime);
    }
    if (realTimeData != null) {
      consider(realTimeData.measureTime);
    }
    return latest;
  }

  factory CgmMeasureChartAxis.create({
    required int chartHours,
    required List<CgmDataData> dataList,
    CgmDataData? realTimeData,
    /// LibreH：以数据末尾时间为右端；Libre2/晶捷：以当前时间为右端（可与实时值对齐）。
    bool anchorToLatestData = false,
  }) {
    late final DateTime latest;
    if (anchorToLatestData) {
      latest = _latestMeasureTime(dataList) ?? DateTime.now();
    } else {
      final DateTime fromData = _latestMeasureTime(
            dataList,
            realTimeData: realTimeData,
          ) ??
          DateTime.now();
      final DateTime now = DateTime.now();
      latest = now.isAfter(fromData) ? now : fromData;
    }
    final DateTime end = ceilHalfHourLocal(latest);
    final DateTime start = end.subtract(Duration(hours: chartHours));
    return CgmMeasureChartAxis(
      chartHours: chartHours,
      axisStart: start,
      axisEnd: end,
    );
  }

  double xForMeasureTime(DateTime measureTime) {
    final DateTime local = measureTime.isUtc ? measureTime.toLocal() : measureTime;
    final double minutes =
        local.difference(axisStart).inMicroseconds / 60000000.0;
    return minutes.clamp(0.0, maxX);
  }

  bool shouldShowGridLine(double value) {
    final int step = gridInterval.round();
    if (step <= 0) return false;
    final int r = value.round();
    if (r < 0 || r > maxX.round()) return false;
    return r % step == 0;
  }

  /// 底部时间文字：两端必显，中间与左端对齐后每隔一个刻度显示一个。
  bool shouldShowBottomLabel(double value) {
    if (!shouldShowGridLine(value)) return false;
    final int r = value.round();
    final int maxR = maxX.round();
    if (r <= 0 || r >= maxR) return true;
    final int step = gridInterval.round();
    if (step <= 0) return false;
    return (r ~/ step).isEven;
  }

  String labelForX(double value) {
    final int v = value.round();
    if (v >= maxX.round()) {
      return DateFormat('HH:mm').format(axisEnd);
    }
    final DateTime t = axisStart.add(Duration(minutes: v));
    return DateFormat('HH:mm').format(t);
  }

  Widget bottomTitleWidget(double value, TitleMeta meta) {
    if (!shouldShowBottomLabel(value)) {
      return SideTitleWidget(meta: meta, child: const SizedBox.shrink());
    }
    return SideTitleWidget(
      meta: meta,
      space: 4,
      child: Text(
        labelForX(value),
        style: TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_10, color: COLOR_999999),
      ),
    );
  }
}

/// 胰岛素泵趋势图横轴：右端为当前时间向上取整到 :00/:30，窗口可切换 3/6/12/24 小时。
class InsulinPump24hChartAxis {
  InsulinPump24hChartAxis({
    required this.chartHours,
    required this.axisStart,
    required this.axisEnd,
  });

  final int chartHours;
  final DateTime axisStart;
  final DateTime axisEnd;

  double get windowMinutes => chartHours * 60.0;

  /// 纵线间隔（分钟）：3h→30，6h→60，12h→120，24h→240
  double get gridInterval => chartHours * 10.0;

  static double get titleInterval => current.gridInterval;

  static InsulinPump24hChartAxis? _current;
  static int _currentHours = 24;

  static InsulinPump24hChartAxis get current {
    _current ??= InsulinPump24hChartAxis.create(chartHours: _currentHours);
    return _current!;
  }

  static void refresh({int? chartHours}) {
    if (chartHours != null) {
      _currentHours = chartHours;
    }
    _current = InsulinPump24hChartAxis.create(chartHours: _currentHours);
  }

  factory InsulinPump24hChartAxis.create({int chartHours = 24}) {
    final DateTime end =
        CgmMeasureChartAxis.ceilHalfHourLocal(DateTime.now());
    final DateTime start = end.subtract(Duration(hours: chartHours));
    return InsulinPump24hChartAxis(
      chartHours: chartHours,
      axisStart: start,
      axisEnd: end,
    );
  }

  double get maxX => windowMinutes;

  double xForTime(DateTime time) {
    final DateTime local = time.isUtc ? time.toLocal() : time;
    final double minutes =
        local.difference(axisStart).inMicroseconds / 60000000.0;
    return minutes.clamp(0.0, maxX);
  }

  bool isInWindow(DateTime time) {
    final DateTime local = time.isUtc ? time.toLocal() : time;
    return !local.isBefore(axisStart) && !local.isAfter(axisEnd);
  }

  bool shouldShowGridLine(double value) {
    final int step = gridInterval.round();
    if (step <= 0) return false;
    final int r = value.round();
    if (r < 0 || r > maxX.round()) return false;
    return r % step == 0;
  }

  /// 底部时间文字：两端必显，中间与左端对齐后每隔一个刻度显示一个。
  bool shouldShowBottomLabel(double value) {
    if (!shouldShowGridLine(value)) return false;
    final int r = value.round();
    final int maxR = maxX.round();
    if (r <= 0 || r >= maxR) return true;
    final int step = gridInterval.round();
    if (step <= 0) return false;
    return (r ~/ step).isEven;
  }

  String labelForX(double value) {
    final int v = value.round();
    if (v >= maxX.round()) {
      return DateFormat('HH:mm').format(axisEnd);
    }
    final DateTime t = axisStart.add(Duration(minutes: v));
    return DateFormat('HH:mm').format(t);
  }

  static Widget bottomTitleWidget(double value, TitleMeta meta) {
    final InsulinPump24hChartAxis axis = current;
    if (!axis.shouldShowBottomLabel(value)) {
      return SideTitleWidget(meta: meta, child: const SizedBox.shrink());
    }
    return SideTitleWidget(
      meta: meta,
      space: 4,
      child: Text(
        axis.labelForX(value),
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_10,
          color: COLOR_999999,
        ),
      ),
    );
  }
}

//libreH 血糖趋势图
class LibreHGlucoseChart {
  static const String TAG = 'LibreHGlucoseChart';
  static final LibreHGlucoseChart _instance = LibreHGlucoseChart._internal();

  factory LibreHGlucoseChart() => _instance;

  LibreHGlucoseChart._internal();

  List<CgmDataData> mCgmDataList = [];
  HSPatientModelData? mPatient;
  int chartHours = 6;
  CgmMeasureChartAxis? _axis;

  void setData(List<CgmDataData> dataList, HSPatientModelData? patient) {
    mCgmDataList = dataList;
    mPatient = patient;
  }

  //绘制LinreH血糖趋势图（取数据中最后 chartHours 小时，不相对当前墙钟时间偏移）
  LineChartData glucoseData() {
    _axis = CgmMeasureChartAxis.create(
      chartHours: chartHours,
      dataList: mCgmDataList,
      anchorToLatestData: true,
    );
    final CgmMeasureChartAxis axis = _axis!;
    final List<CgmDataData> recentList = _filterRecentData(axis);
    final int maxGapMin = GlucoseAlertLineChart.maxGapMin(mPatient);
    final List<List<FlSpot>> lineSegments =
        GlucoseAlertLineChart.layoutCgmMeasureLineSegments(
      points: recentList,
      axis: axis,
      maxGapMin: maxGapMin,
    );
    final List<CgmMeasureTouchSpot> touchSpots =
        _buildTouchSpots(recentList, axis);
    return LineChartData(
      lineTouchData: GlucoseAlertLineChart.buildCgmMeasureLineTouchData(
        touchSpots: touchSpots,
      ),
      clipData: const FlClipData(
        top: true,
        bottom: true,
        left: true,
        right: false,
      ),
      gridData: GlucoseAlertLineChart.buildCgmMeasureGridData(
        verticalInterval: axis.gridInterval,
        checkToShowVerticalLine: axis.shouldShowGridLine,
      ),
      titlesData: FlTitlesData(
        show: true,
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 18,
            getTitlesWidget: axis.bottomTitleWidget,
            interval: axis.gridInterval,
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            getTitlesWidget: leftTitleWidgets,
            reservedSize: 20,
            interval: 5,
          ),
        ),
        topTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
      ),
      borderData: FlBorderData(
        show: true,
        border: Border.all(color: COLOR_E0E2E5),
      ),
      minX: 0,
      maxX: axis.maxX,
      minY: 0,
      maxY: 25,
      lineBarsData: GlucoseAlertLineChart.ensureCgmMeasureLineBars(
        GlucoseAlertLineChart.buildCgmMeasureLineBars(lineSegments),
      ),
      extraLinesData: GlucoseAlertLineChart.buildExtraLinesData(
        lowThreshold: 3.9,
        highThreshold: 10,
      ),
      rangeAnnotations: COLOR_LINE_AREA_RANGE,
    );
  }

  List<CgmDataData> _filterRecentData(CgmMeasureChartAxis axis) {
    final List<CgmDataData> recentData = [];
    for (final CgmDataData data in mCgmDataList) {
      try {
        final DateTime? measureTime =
            CgmMeasureChartAxis.parseMeasureTime(data.measureTime);
        if (measureTime == null) continue;
        if (measureTime.isAfter(axis.axisStart) &&
            !measureTime.isAfter(axis.axisEnd)) {
          recentData.add(data);
        }
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: 'filterRecentData error $e');
      }
    }
    recentData.sort((a, b) => a.measureTime.compareTo(b.measureTime));
    return recentData;
  }

  Widget leftTitleWidgets(double value, TitleMeta meta) {
    var style = TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_10, color: COLOR_999999);
    Widget text = Text('${value.toInt()}', style: style);
    return SideTitleWidget(
      meta: meta,
      space: 4,
      child: text,
    );
  }

  List<CgmMeasureTouchSpot> _buildTouchSpots(
    List<CgmDataData> recentList,
    CgmMeasureChartAxis axis,
  ) {
    final List<CgmMeasureTouchSpot> touchSpots = [];
    for (final CgmDataData data in recentList) {
      try {
        final DateTime? measureDate =
            CgmMeasureChartAxis.parseMeasureTime(data.measureTime);
        if (measureDate == null) continue;
        final double x = axis.xForMeasureTime(measureDate);
        touchSpots.add(CgmMeasureTouchSpot(
          x: x,
          value: data.value,
          measureTime: data.measureTime,
        ));
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: '_buildTouchSpots error $e');
      }
    }
    return touchSpots;
  }

  //绘制胰岛素泵界面血糖趋势图
  LineChartData insulinGlucoseChart() {
    final InsulinPump24hChartAxis axis = InsulinPump24hChartAxis.current;
    final List<CgmDataData> recentList =
        getRecent24HoursData(mCgmDataList, axis: axis);
    final int maxGapMin = GlucoseAlertLineChart.maxGapMin(mPatient);
    final List<List<FlSpot>> lineSegments =
        GlucoseAlertLineChart.layoutInsulinPumpLineSegments(
      points: recentList,
      axis: axis,
      maxGapMin: maxGapMin,
      maxPointCount: 96,
    );
    return LineChartData(
      lineTouchData: const LineTouchData(enabled: false),
      gridData: GlucoseAlertLineChart.buildCgmMeasureGridData(
        verticalInterval: axis.gridInterval,
        checkToShowVerticalLine: axis.shouldShowGridLine,
      ),
      titlesData: FlTitlesData(
        show: true,
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 18,
            getTitlesWidget: InsulinPump24hChartAxis.bottomTitleWidget,
            interval: axis.gridInterval,
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            getTitlesWidget: insulinLeftTitleWidgets,
            reservedSize: 20,
            interval: 5,
          ),
        ),
        topTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
      ),
      borderData: FlBorderData(
        show: true,
        border: Border.all(color: COLOR_E0E2E5),
      ),
      minX: 0,
      maxX: axis.maxX,
      minY: 0,
      maxY: 25,
      lineBarsData: GlucoseAlertLineChart.buildCgmMeasureLineBars(
        lineSegments,
        barWidth: GlucoseAlertLineChart.insulinPumpGlucoseLineWidth,
      ),
      extraLinesData: GlucoseAlertLineChart.buildExtraLinesData(
        lowThreshold: 3.9,
        highThreshold: 10,
      ),
      rangeAnnotations: COLOR_LINE_AREA_RANGE,
    );
  }

  //CGM血糖折线图左侧文字
  Widget insulinLeftTitleWidgets(double value, TitleMeta meta) {
    var style = TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_10, color: COLOR_999999);
    Widget text = Text('${value.toInt()}', style: style);
    return SideTitleWidget(
      meta: meta,
      space: 4,
      child: text,
    );
  }

  //筛选出 24h 窗口内的数据（相对 [axis] 右端）
  List<CgmDataData> getRecent24HoursData(
    List<CgmDataData> cgmList, {
    InsulinPump24hChartAxis? axis,
  }) {
    final InsulinPump24hChartAxis chartAxis =
        axis ?? InsulinPump24hChartAxis.current;
    final List<CgmDataData> recentData = [];

    for (var data in cgmList) {
      try {
        final DateTime? measureTime =
            CgmMeasureChartAxis.parseMeasureTime(data.measureTime);
        if (measureTime == null) continue;
        if (chartAxis.isInWindow(measureTime)) {
          recentData.add(data);
        }
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: 'msgetRecent24HoursData error $e');
      }
    }

    return recentData;
  }
}

//Libre2 血糖趋势图
class Libre2GlucoseChart {
  static const String TAG = 'Libre2GlucoseChart';
  static final Libre2GlucoseChart _instance = Libre2GlucoseChart._internal();

  factory Libre2GlucoseChart() => _instance;

  Libre2GlucoseChart._internal();

  List<CgmDataData> mCgmDataList = [];
  HSPatientModelData? mPatient;
  CgmDataData? mRealTimeData;
  double maxY = 25;
  double intervalY = 5;
  int chartHours = 6;
  CgmMeasureChartAxis? _axis;

  double insulinMaxY = 25;
  double insulinIntervalY = 5;

  void setData(List<CgmDataData> dataList, HSPatientModelData? patient,
      CgmDataData? realTimeData) {
    mCgmDataList = dataList;
    mPatient = patient;
    mRealTimeData = realTimeData;
  }

  //绘制Libre2 CGM血糖界面趋势图
  LineChartData libre2GlucoseData() {
    _axis = CgmMeasureChartAxis.create(
      chartHours: chartHours,
      dataList: mCgmDataList,
      realTimeData: mRealTimeData,
    );
    final CgmMeasureChartAxis axis = _axis!;
    final List<CgmDataData> recentList = getRecentHoursData(mCgmDataList, axis);
    final chartSeries = _libre2ChartSeries(recentList, axis);
    return LineChartData(
      lineTouchData: GlucoseAlertLineChart.buildCgmMeasureLineTouchData(
        touchSpots: chartSeries.touchSpots,
      ),
      clipData: const FlClipData(
        top: true,
        bottom: true,
        left: true,
        right: false,
      ),
      gridData: GlucoseAlertLineChart.buildCgmMeasureGridData(
        verticalInterval: axis.gridInterval,
        checkToShowVerticalLine: axis.shouldShowGridLine,
      ),
      titlesData: FlTitlesData(
        show: true,
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 18,
            getTitlesWidget: axis.bottomTitleWidget,
            interval: axis.gridInterval,
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            getTitlesWidget: leftTitleWidgets,
            reservedSize: 20,
            interval: intervalY,
          ),
        ),
        topTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
      ),
      borderData: FlBorderData(
        show: true,
        border: Border.all(color: COLOR_E0E2E5),
      ),
      minX: 0,
      maxX: axis.maxX,
      minY: 0,
      maxY: maxY,
      lineBarsData: GlucoseAlertLineChart.ensureCgmMeasureLineBars(
        GlucoseAlertLineChart.buildCgmMeasureLineBars(chartSeries.lines),
      ),
      extraLinesData: GlucoseAlertLineChart.buildExtraLinesData(
        lowThreshold: 3.9,
        highThreshold: 10,
      ),
      rangeAnnotations: COLOR_LINE_AREA_RANGE,
    );
  }

  Widget leftTitleWidgets(double value, TitleMeta meta) {
    var style = TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_10, color: COLOR_999999);
    Widget text = Text('${value.toInt()}', style: style);
    return SideTitleWidget(
      meta: meta,
      space: 4,
      child: text,
    );
  }

  /// 按实际测量时间映射 X；相邻点超间隔则拆段。
  ({List<List<FlSpot>> lines, List<CgmMeasureTouchSpot> touchSpots})
      _libre2ChartSeries(
    List<CgmDataData> recentList,
    CgmMeasureChartAxis axis,
  ) {
    final List<CgmDataData> pointList = <CgmDataData>[];
    final Set<String> addedMeasureTimes = <String>{};

    void addPoint(CgmDataData data) {
      final DateTime? measureDate =
          CgmMeasureChartAxis.parseMeasureTime(data.measureTime);
      if (measureDate == null) return;
      if (measureDate.isBefore(axis.axisStart) ||
          measureDate.isAfter(axis.axisEnd)) {
        return;
      }
      final String timeKey = data.measureTime.trim();
      if (timeKey.isNotEmpty && addedMeasureTimes.contains(timeKey)) {
        return;
      }
      pointList.add(data);
      if (timeKey.isNotEmpty) {
        addedMeasureTimes.add(timeKey);
      }
    }

    for (final CgmDataData data in recentList) {
      try {
        addPoint(data);
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: 'Error processing data point: $e');
      }
    }

    if (mRealTimeData != null) {
      try {
        addPoint(mRealTimeData!);
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: 'Error processing real time data: $e');
      }
    }

    final int maxGapMin = GlucoseAlertLineChart.maxGapMin(mPatient);
    final List<List<FlSpot>> lines =
        GlucoseAlertLineChart.layoutCgmMeasureLineSegments(
      points: pointList,
      axis: axis,
      maxGapMin: maxGapMin,
    );

    final List<CgmMeasureTouchSpot> touchSpots = <CgmMeasureTouchSpot>[];
    for (final CgmDataData data in pointList) {
      final DateTime? measureDate =
          CgmMeasureChartAxis.parseMeasureTime(data.measureTime);
      if (measureDate == null) continue;
      if (measureDate.isBefore(axis.axisStart) ||
          measureDate.isAfter(axis.axisEnd)) {
        continue;
      }
      touchSpots.add(
        CgmMeasureTouchSpot(
          x: axis.xForMeasureTime(measureDate),
          value: data.value,
          measureTime: data.measureTime,
        ),
      );
    }
    touchSpots.sort(
        (CgmMeasureTouchSpot a, CgmMeasureTouchSpot b) => a.x.compareTo(b.x));
    return (lines: lines, touchSpots: touchSpots);
  }

  List<CgmDataData> getRecentHoursData(
    List<CgmDataData> cgmList,
    CgmMeasureChartAxis axis,
  ) {
    final List<CgmDataData> recentData = [];
    double maxValue = 0;
    for (final CgmDataData data in cgmList) {
      try {
        final DateTime? measureTime =
            CgmMeasureChartAxis.parseMeasureTime(data.measureTime);
        if (measureTime == null) continue;
        if (measureTime.isAfter(axis.axisStart) &&
            !measureTime.isAfter(axis.axisEnd)) {
          recentData.add(data);
          if (data.value > maxValue) {
            maxValue = data.value;
          }
        }
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: 'msgetRecent24HoursData error $e');
      }
    }

    recentData.sort((data1, data2) {
      return data2.measureTime.compareTo(data1.measureTime);
    });

    if ((maxValue.ceil()) < 25) {
      maxY = 25;
      intervalY = 5;
    } else {
      if ((maxValue.ceil()) % 5 == 0) {
        maxY = (maxValue.ceil()) + 5;
      } else {
        maxY = (maxValue / 5).ceil() * 5;
      }
      intervalY = 5;
    }

    return recentData;
  }


  //绘制Libre2 胰岛素泵界面趋势图
  LineChartData libre2InsulinChart() {
    final InsulinPump24hChartAxis axis = InsulinPump24hChartAxis.current;
    final List<CgmDataData> recentList = getRecent24HoursData(axis: axis);
    final List<List<FlSpot>> lineSegments = _libre2InsulinLineSegments(
      recentList,
      axis,
    );
    return LineChartData(
      lineTouchData: const LineTouchData(enabled: false),
      gridData: GlucoseAlertLineChart.buildCgmMeasureGridData(
        verticalInterval: axis.gridInterval,
        checkToShowVerticalLine: axis.shouldShowGridLine,
      ),
      titlesData: FlTitlesData(
        show: true,
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 18,
            getTitlesWidget: InsulinPump24hChartAxis.bottomTitleWidget,
            interval: axis.gridInterval,
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            getTitlesWidget: leftTitleWidgets,
            reservedSize: 20,
            interval: 5,
          ),
        ),
        topTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
      ),
      borderData: FlBorderData(
        show: true,
        border: Border.all(color: COLOR_E0E2E5),
      ),
      minX: 0,
      maxX: axis.maxX,
      minY: 0,
      maxY: 25,
      lineBarsData: GlucoseAlertLineChart.buildCgmMeasureLineBars(
        lineSegments,
        barWidth: GlucoseAlertLineChart.insulinPumpGlucoseLineWidth,
      ),
      extraLinesData: GlucoseAlertLineChart.buildExtraLinesData(
        lowThreshold: 3.9,
        highThreshold: 10,
      ),
      rangeAnnotations: COLOR_LINE_AREA_RANGE,
    );
  }

  List<List<FlSpot>> _libre2InsulinLineSegments(
    List<CgmDataData> recentList,
    InsulinPump24hChartAxis axis,
  ) {
    final List<CgmDataData> pointList = <CgmDataData>[];
    final Set<String> addedMeasureTimes = <String>{};

    void addPoint(CgmDataData data) {
      final DateTime? measureDate =
          CgmMeasureChartAxis.parseMeasureTime(data.measureTime);
      if (measureDate == null || !axis.isInWindow(measureDate)) return;
      final String timeKey = data.measureTime.trim();
      if (timeKey.isNotEmpty && addedMeasureTimes.contains(timeKey)) {
        return;
      }
      pointList.add(data);
      if (timeKey.isNotEmpty) {
        addedMeasureTimes.add(timeKey);
      }
    }

    for (final CgmDataData data in recentList) {
      try {
        addPoint(data);
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: 'Error processing data point: $e');
      }
    }

    if (mRealTimeData != null) {
      try {
        addPoint(mRealTimeData!);
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: 'Error processing real time data: $e');
      }
    }

    return GlucoseAlertLineChart.layoutInsulinPumpLineSegments(
      points: pointList,
      axis: axis,
      maxGapMin: GlucoseAlertLineChart.maxGapMin(mPatient),
    );
  }

  //筛选出 24h 窗口内的数据（相对 [axis] 右端）
  List<CgmDataData> getRecent24HoursData({InsulinPump24hChartAxis? axis}) {
    final InsulinPump24hChartAxis chartAxis =
        axis ?? InsulinPump24hChartAxis.current;
    final List<CgmDataData> recentData = [];

    for (var data in mCgmDataList) {
      try {
        final DateTime? measureTime =
            CgmMeasureChartAxis.parseMeasureTime(data.measureTime);
        if (measureTime == null) continue;
        if (chartAxis.isInWindow(measureTime)) {
          recentData.add(data);
        }
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: 'msgetRecent24HoursData error $e');
      }
    }

    recentData.sort((data1, data2) {
      return data2.measureTime.compareTo(data1.measureTime);
    });

    double maxValue = 0;
    for (var data in recentData) {
      try {
        //血糖最大值
        if (data.value > maxValue) {
          maxValue = data.value;
        }
      } catch (e) {
        LogUtil().logE(
            tag: TAG, msg: 'getRecent6HoursData error processing data $e');
      }
    }

    //计算纵坐标最大值和间隔
    if ((maxValue.ceil()) < 25) {
      insulinMaxY = 25;
      insulinIntervalY = 5;
    } else {
      if ((maxValue.ceil()) % 5 == 0) {
        insulinMaxY = (maxValue.ceil()) + 5;
      } else {
        insulinMaxY = (maxValue / 5).ceil() * 5;
      }
      insulinIntervalY = 5;
    }

    return recentData;
  }
}

//晶捷CGM血糖趋势图
class EaglenosCGMChart {
  static const String TAG = 'EaglenosCGMChart';
  static final EaglenosCGMChart _instance = EaglenosCGMChart._internal();

  factory EaglenosCGMChart() => _instance;

  EaglenosCGMChart._internal();

  List<CgmDataData> mCgmDataList = [];
  HSPatientModelData? mPatient;
  double gluMaxY = 25;
  double gluIntervalY = 5;
  int chartHours = 6;
  CgmMeasureChartAxis? _axis;

  double insulinMaxY = 25;
  double insulinIntervalY = 5;

  void setData(List<CgmDataData> dataList, HSPatientModelData? patient) {
    mCgmDataList = dataList;
    mPatient = patient;
  }

  //CGM血糖界面 血糖趋势图
  LineChartData eaglenosGluCGMChart() {
    _axis = CgmMeasureChartAxis.create(
      chartHours: chartHours,
      dataList: mCgmDataList,
    );
    final CgmMeasureChartAxis axis = _axis!;
    final List<CgmDataData> recentList = getRecentHoursData(mCgmDataList, axis);
    final int maxGapMin = GlucoseAlertLineChart.maxGapMin(mPatient);
    final List<List<FlSpot>> lineSegments =
        GlucoseAlertLineChart.layoutCgmMeasureLineSegments(
      points: recentList,
      axis: axis,
      maxGapMin: maxGapMin,
    );
    final List<CgmMeasureTouchSpot> touchSpots =
        _buildTouchSpots(recentList, axis);
    return LineChartData(
      lineTouchData: GlucoseAlertLineChart.buildCgmMeasureLineTouchData(
        touchSpots: touchSpots,
      ),
      clipData: const FlClipData(
        top: true,
        bottom: true,
        left: true,
        right: false,
      ),
      gridData: GlucoseAlertLineChart.buildCgmMeasureGridData(
        verticalInterval: axis.gridInterval,
        checkToShowVerticalLine: axis.shouldShowGridLine,
      ),
      titlesData: FlTitlesData(
        show: true,
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 18,
            getTitlesWidget: axis.bottomTitleWidget,
            interval: axis.gridInterval,
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            getTitlesWidget: leftTitleWidgets,
            reservedSize: 20,
            interval: gluIntervalY,
          ),
        ),
        topTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
      ),
      borderData: FlBorderData(
        show: true,
        border: Border.all(color: COLOR_E0E2E5),
      ),
      minX: 0,
      maxX: axis.maxX,
      minY: 0,
      maxY: gluMaxY,
      lineBarsData: GlucoseAlertLineChart.ensureCgmMeasureLineBars(
        GlucoseAlertLineChart.buildCgmMeasureLineBars(lineSegments),
      ),
      extraLinesData: GlucoseAlertLineChart.buildExtraLinesData(
        lowThreshold: 3.9,
        highThreshold: 10,
      ),
      rangeAnnotations: COLOR_LINE_AREA_RANGE,
    );
  }

  List<CgmMeasureTouchSpot> _buildTouchSpots(
    List<CgmDataData> recentList,
    CgmMeasureChartAxis axis,
  ) {
    final List<CgmMeasureTouchSpot> touchSpots = [];
    for (final CgmDataData data in recentList) {
      try {
        final DateTime? measureDate =
            CgmMeasureChartAxis.parseMeasureTime(data.measureTime);
        if (measureDate == null) continue;
        if (measureDate.isBefore(axis.axisStart) ||
            measureDate.isAfter(axis.axisEnd)) {
          continue;
        }
        final double x = axis.xForMeasureTime(measureDate);
        touchSpots.add(CgmMeasureTouchSpot(
          x: x,
          value: data.value,
          measureTime: data.measureTime,
        ));
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: '_buildTouchSpots error $e');
      }
    }
    touchSpots.sort((a, b) => a.x.compareTo(b.x));
    return touchSpots;
  }

  List<CgmDataData> getRecentHoursData(
    List<CgmDataData> cgmList,
    CgmMeasureChartAxis axis,
  ) {
    final List<CgmDataData> recentData = [];
    double maxValue = 0;
    for (final CgmDataData data in cgmList) {
      try {
        final DateTime? measureTime =
            CgmMeasureChartAxis.parseMeasureTime(data.measureTime);
        if (measureTime == null) continue;
        if (measureTime.isAfter(axis.axisStart) &&
            !measureTime.isAfter(axis.axisEnd)) {
          recentData.add(data);
          if (data.value > maxValue) {
            maxValue = data.value;
          }
        }
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: 'msgetRecent24HoursData error $e');
      }
    }

    if ((maxValue.ceil()) < 25) {
      gluMaxY = 25;
      gluIntervalY = 5;
    } else {
      if ((maxValue.ceil()) % 5 == 0) {
        gluMaxY = (maxValue.ceil()) + 5;
      } else {
        gluMaxY = (maxValue / 5).ceil() * 5;
      }
      gluIntervalY = 5;
    }

    return recentData;
  }

  //胰岛素泵界面 血糖趋势图
  LineChartData eaglenosInsulinCGMChart() {
    final InsulinPump24hChartAxis axis = InsulinPump24hChartAxis.current;
    final List<CgmDataData> recentList =
        getRecent24HoursData(mCgmDataList, axis: axis);
    final int maxGapMin = GlucoseAlertLineChart.maxGapMin(mPatient);
    final List<List<FlSpot>> lineSegments =
        GlucoseAlertLineChart.layoutInsulinPumpLineSegments(
      points: recentList,
      axis: axis,
      maxGapMin: maxGapMin,
      maxPointCount: 480,
    );
    return LineChartData(
      lineTouchData: const LineTouchData(enabled: false),
      gridData: GlucoseAlertLineChart.buildCgmMeasureGridData(
        verticalInterval: axis.gridInterval,
        checkToShowVerticalLine: axis.shouldShowGridLine,
      ),
      titlesData: FlTitlesData(
        show: true,
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 18,
            getTitlesWidget: InsulinPump24hChartAxis.bottomTitleWidget,
            interval: axis.gridInterval,
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            getTitlesWidget: leftTitleWidgets,
            reservedSize: 20,
            interval: 5,
          ),
        ),
        topTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
      ),
      borderData: FlBorderData(
        show: true,
        border: Border.all(color: COLOR_E0E2E5),
      ),
      minX: 0,
      maxX: axis.maxX,
      minY: 0,
      maxY: 25,
      lineBarsData: GlucoseAlertLineChart.buildCgmMeasureLineBars(
        lineSegments,
        barWidth: GlucoseAlertLineChart.insulinPumpGlucoseLineWidth,
      ),
      extraLinesData: GlucoseAlertLineChart.buildExtraLinesData(
        lowThreshold: 3.9,
        highThreshold: 10,
      ),
      rangeAnnotations: COLOR_LINE_AREA_RANGE,
    );
  }

  //CGM血糖折线图左侧文字
  Widget leftTitleWidgets(double value, TitleMeta meta) {
    var style = TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_10, color: COLOR_999999);
    Widget text = Text('${value.toInt()}', style: style);
    return SideTitleWidget(
      meta: meta,
      space: 4,
      child: text,
    );
  }

  //筛选出窗口内的数据（相对 [axis] 右端）
  List<CgmDataData> getRecent24HoursData(
    List<CgmDataData> cgmList, {
    InsulinPump24hChartAxis? axis,
  }) {
    final InsulinPump24hChartAxis chartAxis =
        axis ?? InsulinPump24hChartAxis.current;
    final List<CgmDataData> recentData = [];

    double maxValue = 0;
    for (var data in cgmList) {
      try {
        final DateTime? measureTime =
            CgmMeasureChartAxis.parseMeasureTime(data.measureTime);
        if (measureTime == null) continue;
        if (chartAxis.isInWindow(measureTime)) {
          recentData.add(data);
          //血糖最大值
          if (data.value > maxValue) {
            maxValue = data.value;
          }
        }
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: 'msgetRecent24HoursData error $e');
      }
    }

    //计算纵坐标最大值和间隔
    if ((maxValue.ceil()) < 25) {
      insulinMaxY = 25;
      insulinIntervalY = 5;
    } else {
      if ((maxValue.ceil()) % 5 == 0) {
        insulinMaxY = (maxValue.ceil()) + 5;
      } else {
        insulinMaxY = (maxValue / 5).ceil() * 5;
      }
      insulinIntervalY = 5;
    }

    return recentData;
  }
}

//周报中的血糖趋势图
class WeeklyCGMChart {
  static const String TAG = 'WeeklyCGMChart';
  static final WeeklyCGMChart _instance = WeeklyCGMChart._internal();

  factory WeeklyCGMChart() => _instance;

  WeeklyCGMChart._internal();

  List<AiReportDetailsContentDailyStats> mCgmDataList = [];
  double gluMaxY = 25;
  double gluIntervalY = 5;
  List<ShowingTooltipIndicators> showingTooltipIndicators = [];

  void setData(List<AiReportDetailsContentDailyStats> dataList) {
    mCgmDataList = dataList;
    getMaxY(mCgmDataList);
  }

  void showingIndicators(List<TouchLineBarSpot>? lineBarSpots) {
    showingTooltipIndicators.add(ShowingTooltipIndicators(lineBarSpots ?? []));
  }

  //周报详情界面 血糖趋势图
  LineChartData glucoseChart({BaseTouchCallback<LineTouchResponse>? touchCallback}) {
    return LineChartData(
      lineTouchData: LineTouchData(enabled: true,
          touchTooltipData: LineTouchTooltipData(getTooltipColor: (touchedSpot) => COLOR_PRIMARY)),
      gridData: FlGridData(
        show: true,
        horizontalInterval: 5,
        verticalInterval: 1,
        getDrawingHorizontalLine: (value) {
          if(value == 5 || value == 10) {
            return const FlLine(
              color: COLOR_EAEAEA,
              strokeWidth: 0,
            );
          } else {
            return const FlLine(
              color: COLOR_EAEAEA,
              strokeWidth: 0,
              dashArray: [5, 3],
            );
          }
        },
        getDrawingVerticalLine: (value) {
          return const FlLine(
            color: COLOR_EAEAEA,
            strokeWidth: 0,
            dashArray: [5, 3],
          );
        },
      ),
      titlesData: FlTitlesData(
        show: true,
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 18,
            getTitlesWidget: gluBottomTitleWidgets,
            interval: 1,
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            getTitlesWidget: leftTitleWidgets,
            reservedSize: 20,
            interval: gluIntervalY,
          ),
        ),
        topTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
      ),
      borderData: FlBorderData(
        show: true,
        border: Border.all(color: COLOR_F6F6F6),
      ),
      minX: 0,
      maxX: 6,
      minY: 0,
      maxY: gluMaxY,
      lineBarsData: [
        LineChartBarData(
          spots: _lineGluChartDataMin(mCgmDataList),
          isCurved: true,
          color: COLOR_D8DBFF,
          barWidth: 1,
          isStrokeCapRound: true,
          dotData: const FlDotData(
            show: false,
          ),
        ),
        LineChartBarData(
          spots: _lineGluChartDataQ1(mCgmDataList),
          isCurved: true,
          color: COLOR_9B9DF7,
          barWidth: 1,
          isStrokeCapRound: true,
          dotData: const FlDotData(
            show: false,
          ),
        ),
        LineChartBarData(
          spots: _lineGluChartDataMedian(mCgmDataList),
          isCurved: true,
          color: COLOR_360D96,
          barWidth: 1,
          isStrokeCapRound: true,
          dotData: const FlDotData(
            show: false,
          ),
        ),
        LineChartBarData(
          spots: _lineGluChartDataQ3(mCgmDataList),
          isCurved: true,
          color: COLOR_9B9DF7,
          barWidth: 1,
          isStrokeCapRound: true,
          dotData: const FlDotData(
            show: false,
          ),
        ),
        LineChartBarData(
          spots: _lineGluChartDataMax(mCgmDataList),
          isCurved: true,
          color: COLOR_D8DBFF,
          barWidth: 1,
          isStrokeCapRound: true,
          dotData: const FlDotData(
            show: false,
          ),
        ),
      ],
      betweenBarsData: [
        BetweenBarsData(
          fromIndex: 0,
          toIndex: 1,
          color: COLOR_D8DBFF,
        ),
        BetweenBarsData(
          fromIndex: 3,
          toIndex: 4,
          color: COLOR_D8DBFF,
        ),
        BetweenBarsData(
          fromIndex: 1,
          toIndex: 3,
          color: COLOR_9B9DF7,
        ),
      ],
      extraLinesData: GlucoseAlertLineChart.buildExtraLinesData(
        lowThreshold: 3.9,
        highThreshold: 10,
      ),
      rangeAnnotations: COLOR_LINE_AREA_RANGE,
    );
  }

  //当日最低值
  List<FlSpot> _lineGluChartDataMin(List<AiReportDetailsContentDailyStats> recentList) {
    List<FlSpot> spotList = [];
    int totalSize = 0;
    if (recentList.length > 6) {
      totalSize = 6;
      recentList = recentList.sublist(recentList.length-6, recentList.length);
    } else {
      totalSize = recentList.length;
    }
    for (int i = 0; i < totalSize; i++) {
      FlSpot flSpot = FlSpot(i.toDouble(), recentList[i].min ?? 0);
      spotList.add(flSpot);
    }
    return spotList;
  }

  //当日最高值
  List<FlSpot> _lineGluChartDataMax(List<AiReportDetailsContentDailyStats> recentList) {
    List<FlSpot> spotList = [];
    int totalSize = 0;
    if (recentList.length > 6) {
      totalSize = 6;
      recentList = recentList.sublist(recentList.length-6, recentList.length);
    } else {
      totalSize = recentList.length;
    }
    for (int i = 0; i < totalSize; i++) {
      FlSpot flSpot = FlSpot(i.toDouble(), recentList[i].max ?? 0);
      spotList.add(flSpot);
    }
    return spotList;
  }

  //中四分位数
  List<FlSpot> _lineGluChartDataMedian(List<AiReportDetailsContentDailyStats> recentList) {
    List<FlSpot> spotList = [];
    int totalSize = 0;
    if (recentList.length > 6) {
      totalSize = 6;
      recentList = recentList.sublist(recentList.length-6, recentList.length);
    } else {
      totalSize = recentList.length;
    }
    for (int i = 0; i < totalSize; i++) {
      FlSpot flSpot = FlSpot(i.toDouble(), recentList[i].median ?? 0);
      spotList.add(flSpot);
    }
    return spotList;
  }

  //上四分位数
  List<FlSpot> _lineGluChartDataQ3(List<AiReportDetailsContentDailyStats> recentList) {
    List<FlSpot> spotList = [];
    int totalSize = 0;
    if (recentList.length > 6) {
      totalSize = 6;
      recentList = recentList.sublist(recentList.length-6, recentList.length);
    } else {
      totalSize = recentList.length;
    }
    for (int i = 0; i < totalSize; i++) {
      FlSpot flSpot = FlSpot(i.toDouble(), recentList[i].q1 ?? 0);
      spotList.add(flSpot);
    }
    return spotList;
  }

  //下四分位数
  List<FlSpot> _lineGluChartDataQ1(List<AiReportDetailsContentDailyStats> recentList) {
    List<FlSpot> spotList = [];
    int totalSize = 0;
    if (recentList.length > 6) {
      totalSize = 6;
      recentList = recentList.sublist(recentList.length-6, recentList.length);
    } else {
      totalSize = recentList.length;
    }
    for (int i = 0; i < totalSize; i++) {
      FlSpot flSpot = FlSpot(i.toDouble(), recentList[i].q3 ?? 0);
      spotList.add(flSpot);
    }
    return spotList;
  }

  //获取纵坐标最大值
  void getMaxY(List<AiReportDetailsContentDailyStats> cgmList) {
    double maxValue = 0;
    for (var data in cgmList) {
      try {
        if ((data.max ?? 0) > maxValue) {
          maxValue = (data.max ?? 0);
        }
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: 'getMaxY error $e');
      }
    }

    //计算纵坐标最大值和间隔
    if ((maxValue.ceil()) < 25) {
      gluMaxY = 25;
      gluIntervalY = 5;
    } else {
      if ((maxValue.ceil()) % 5 == 0) {
        gluMaxY = (maxValue.ceil()) + 5;
      } else {
        gluMaxY = (maxValue / 5).ceil() * 5;
      }
      gluIntervalY = 5;
    }
  }

  //折线图底部文字
  Widget gluBottomTitleWidgets(double value, TitleMeta meta) {
    var style = TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_10, color: COLOR_9CA3AF);
    Widget text;
    switch (value.toInt()) {
      case 0:
        text = Text(formatDate(value.toInt()), style: style);
        break;
      case 1:
        text = Text(formatDate(value.toInt()), style: style);
        break;
      case 2:
        text = Text(formatDate(value.toInt()), style: style);
        break;
      case 3:
        text = Text(formatDate(value.toInt()), style: style);
        break;
      case 4:
        text = Text(formatDate(value.toInt()), style: style);
        break;
      case 5:
        text = Text(formatDate(value.toInt()), style: style);
        break;
      case 6:
        text = Text(formatDate(value.toInt()), style: style);
        break;
      default:
        text = Text(formatDate(value.toInt()), style: style);
        break;
    }

    return SideTitleWidget(
      meta: meta,
      space: 5,
      child: text,
    );
  }

  String formatDate(int index) {
    try {
      if (index >= 0 && index < mCgmDataList.length) {
        String dateString = mCgmDataList[index].date ?? '';
        DateTime date = DateTime.parse(dateString);
        String month = date.month.toString().padLeft(2, '0');
        String day = date.day.toString().padLeft(2, '0');
        return '$month.$day';
      }
    } catch (e) {
      return '';
    }
    return '';
  }

  //CGM血糖折线图左侧文字
  Widget leftTitleWidgets(double value, TitleMeta meta) {
    var style = TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_10, color: COLOR_999999);
    Widget text = Text('${value.toInt()}', style: style);
    return SideTitleWidget(
      meta: meta,
      space: 4,
      child: text,
    );
  }

}

/// 对话/告警 CGM 图左侧 Y 轴刻度间隔。
double _dialogueCgmLeftAxisInterval(double chartMaxY) {
  if (chartMaxY <= 25) return 5;
  return 10;
}

Widget _dialogueCgmLeftTitleWidget(double value, TitleMeta meta) {
  if (value < 0) return const SizedBox.shrink();
  return SideTitleWidget(
    meta: meta,
    space: 4,
    child: Text(
      '${value.toInt()}',
      style: TextStyle(
        fontSize: CommonTextStyles.TEXT_SIZE_10,
        color: COLOR_666666,
      ),
    ),
  );
}

/// 对话 CGM / 四分位图：仅绘制左、底两条坐标轴线（不画顶/右边框）。
FlBorderData _dialogueCgmAxisBorderData() {
  return FlBorderData(
    show: true,
    border: Border(
      left: BorderSide(color: COLOR_E0E2E5, width: 1),
      bottom: BorderSide(color: COLOR_E0E2E5, width: 1),
    ),
  );
}

/// 与 [GlucoseAlertLineChart] / [DialogueQuartileCgmChart] 左轴 reservedSize 一致。
const double kDialogueCgmLeftAxisReservedSize = 20;

/// 对话 CGM 图底部时间标签行高度（与 fl_chart bottom reservedSize 对齐）。
const double kDialogueCgmBottomLabelHeight = 25;

TextStyle _dialogueCgmBottomLabelStyle() {
  return TextStyle(
    fontSize: CommonTextStyles.TEXT_SIZE_10,
    color: COLOR_666666,
  );
}

/// 底部时间标签行相对图表左缘的内边距（与左轴 reservedSize 对齐）。
const double kDialogueCgmBottomLabelLeftInset = 20;

/// 对话 CGM 趋势图：曲线由 fl_chart 绘制，底部时间在绘图区宽度内等距排列。
class DialogueCgmTrendChart extends StatelessWidget {
  const DialogueCgmTrendChart({
    super.key,
    required this.chartData,
    required this.bottomLabels,
    this.bottomLabelHeight = kDialogueCgmBottomLabelHeight,
    this.bottomLabelLeftInset = kDialogueCgmBottomLabelLeftInset,
  });

  final LineChartData chartData;
  final List<String> bottomLabels;
  final double bottomLabelHeight;
  final double bottomLabelLeftInset;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: LineChart(chartData),
        ),
        if (bottomLabels.isNotEmpty)
          SizedBox(
            height: bottomLabelHeight,
            child: Padding(
              padding: EdgeInsets.only(left: bottomLabelLeftInset),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final String label in bottomLabels)
                    Text(label, style: _dialogueCgmBottomLabelStyle()),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// 对话卡片里的“四分位图”（按 hour 分组的 min/q1/q2/q3/max 多条线）。
class DialogueQuartileCgmChart {
  static bool _isThresholdY(double value, double target) =>
      (value - target).abs() < 0.001;

  /// 阈值虚线画在 grid 层（早于 betweenBars / 曲线），避免盖住四分位填充。
  static FlGridData _thresholdGridData({
    required double lowThreshold,
    required double highThreshold,
  }) {
    return FlGridData(
      show: true,
      drawVerticalLine: false,
      drawHorizontalLine: true,
      horizontalInterval: 0.1,
      checkToShowHorizontalLine: (double value) =>
          _isThresholdY(value, lowThreshold) ||
          _isThresholdY(value, highThreshold),
      getDrawingHorizontalLine: (_) => const FlLine(
        color: COLOR_D0D0D0,
        strokeWidth: 1,
        dashArray: [3, 4],
      ),
    );
  }

  /// 阈值数值标签画在最上层（线宽为 0，仅保留文字）。
  static ExtraLinesData _thresholdLabelsExtraLinesData({
    required double lowThreshold,
    required double highThreshold,
  }) {
    return ExtraLinesData(
      extraLinesOnTop: true,
      horizontalLines: [
        HorizontalLine(
          y: lowThreshold,
          color: Colors.transparent,
          strokeWidth: 0,
          label: HorizontalLineLabel(
            show: true,
            alignment: Alignment.bottomRight,
            padding: EdgeInsets.only(right: 5.w, top: 5.w),
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_10,
              color: COLOR_FF645D,
            ),
            labelResolver: (line) => ' ${line.y}',
          ),
        ),
        HorizontalLine(
          y: highThreshold,
          color: Colors.transparent,
          strokeWidth: 0,
          label: HorizontalLineLabel(
            show: true,
            alignment: Alignment.topRight,
            padding: EdgeInsets.only(right: 5.w, bottom: 5.w),
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_10,
              color: COLOR_FF7D17,
            ),
            labelResolver: (line) => ' ${line.y}',
          ),
        ),
      ],
    );
  }

  /// 底部等距时间标签（与 [buildQuartileChartData] 内刻度选取规则一致）。
  static List<String> resolveEvenBottomLabels(List<QuartileMapVO> quartiles) {
    final List<QuartileMapVO> sorted = List<QuartileMapVO>.from(quartiles)
      ..sort((a, b) => a.hour.compareTo(b.hour));
    final int hourBuckets = sorted.length;
    if (hourBuckets == 0) return <String>[];

    final double maxX = (hourBuckets - 1).toDouble();
    final List<double> keyTicks = <double>[
      0,
      maxX * 0.25,
      maxX * 0.5,
      maxX * 0.75,
      maxX,
    ];
    return keyTicks.map((double value) {
      final int quartileIndex = value.round().clamp(0, hourBuckets - 1);
      final int hour = sorted[quartileIndex].hour;
      return '${hour.toString().padLeft(2, '0')}:00';
    }).toList(growable: false);
  }

  static LineChartData buildQuartileChartData({
    required List<QuartileMapVO> quartiles,
    double lowThreshold = 3.9,
    double highThreshold = 10.0,
    bool showBottomAxisTitles = true,
  }) {
    final Color baseLineColor = COLOR_PRIMARY;
    final Color q1q3Color = Color(0xBF80B3FF);
    final Color minMaxColor = Color(0xBFB3D1FF);

    final List<QuartileMapVO> sortedQuartiles = List<QuartileMapVO>.from(quartiles)
      ..sort((a, b) => a.hour.compareTo(b.hour));

    final int hourBuckets = sortedQuartiles.length;
    if (hourBuckets == 0) {
      return LineChartData(
        minX: 0,
        maxX: 1,
        minY: 0,
        maxY: 15,
        lineTouchData: const LineTouchData(enabled: false),
      );
    }

    final List<FlSpot> minLineSpots = <FlSpot>[];
    final List<FlSpot> q1LineSpots = <FlSpot>[];
    final List<FlSpot> medianLineSpots = <FlSpot>[];
    final List<FlSpot> q3LineSpots = <FlSpot>[];
    final List<FlSpot> maxLineSpots = <FlSpot>[];

    double maxGlucose = 0;
    for (int quartileIndex = 0; quartileIndex < hourBuckets; quartileIndex++) {
      final QuartileMapVO quartile = sortedQuartiles[quartileIndex];
      maxGlucose = math.max(maxGlucose, quartile.max);
      minLineSpots.add(FlSpot(quartileIndex.toDouble(), quartile.min));
      q1LineSpots.add(FlSpot(quartileIndex.toDouble(), quartile.q1));
      medianLineSpots.add(FlSpot(quartileIndex.toDouble(), quartile.q2));
      q3LineSpots.add(FlSpot(quartileIndex.toDouble(), quartile.q3));
      maxLineSpots.add(FlSpot(quartileIndex.toDouble(), quartile.max));
    }

    // 与 WeeklyCGMChart 类似的纵轴上限推导
    double chartMaxY;
    final int c = maxGlucose.ceil();
    if (c < 15) {
      chartMaxY = 15;
    } else if (c % 5 == 0) {
      chartMaxY = c + 5;
    } else {
      chartMaxY = (maxGlucose / 5).ceil() * 5;
    }

    final double maxX = (hourBuckets - 1).toDouble();
    final double bottomTitleInterval =
        maxX / 4 <= 0 ? 1.0 : maxX / 4;
    final List<double> keyTicks = <double>[
      0,
      maxX * 0.25,
      maxX * 0.5,
      maxX * 0.75,
      maxX,
    ];

    return LineChartData(
      minX: 0,
      maxX: maxX,
      minY: 0,
      maxY: chartMaxY,
      clipData: FlClipData.all(),
      gridData: _thresholdGridData(
        lowThreshold: lowThreshold,
        highThreshold: highThreshold,
      ),
      titlesData: FlTitlesData(
        show: true,
        bottomTitles: showBottomAxisTitles
            ? AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: kDialogueCgmBottomLabelHeight,
                  interval: bottomTitleInterval <= 0 ? 1 : bottomTitleInterval,
                  getTitlesWidget: (value, meta) {
                    final bool isKeyTick =
                        keyTicks.any((t) => (value - t).abs() < 0.01);
                    if (!isKeyTick) return const SizedBox.shrink();

                    final int quartileIndex =
                        value.round().clamp(0, hourBuckets - 1);
                    if (quartileIndex < 0 || quartileIndex >= hourBuckets) {
                      return const SizedBox.shrink();
                    }
                    final int hour = sortedQuartiles[quartileIndex].hour;
                    return SideTitleWidget(
                      meta: meta,
                      space: 4,
                      fitInside: SideTitleFitInsideData.fromTitleMeta(
                        meta,
                        distanceFromEdge: 0,
                      ),
                      child: Text(
                        '${hour.toString().padLeft(2, '0')}:00',
                        style: _dialogueCgmBottomLabelStyle(),
                      ),
                    );
                  },
                ),
              )
            : const AxisTitles(
                sideTitles: SideTitles(
                  showTitles: false,
                  reservedSize: 0,
                ),
              ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: kDialogueCgmLeftAxisReservedSize,
            interval: _dialogueCgmLeftAxisInterval(chartMaxY),
            getTitlesWidget: _dialogueCgmLeftTitleWidget,
          ),
        ),
        topTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
      ),
      borderData: _dialogueCgmAxisBorderData(),
      lineTouchData: LineTouchData(
        enabled: true,
        handleBuiltInTouches: true,
        touchSpotThreshold: 20,
        getTouchedSpotIndicator:
            (LineChartBarData barData, List<int> spotIndexes) {
          // 让触摸指示样式与 GlucoseAlertLineChart 一致（主曲线显示指示点）。
          if ((barData.color?.a ?? 255) == 0) {
            return spotIndexes.map((_) {
              return TouchedSpotIndicatorData(
                FlLine(color: Colors.transparent, strokeWidth: 0),
                const FlDotData(show: false),
              );
            }).toList();
          }
          return spotIndexes.map((_) {
            return TouchedSpotIndicatorData(
              FlLine(
                color: COLOR_PRIMARY.withAlpha((0.45 * 255).toInt()),
                strokeWidth: 0,
                dashArray: [4, 3],
              ),
              FlDotData(
                show: true,
                getDotPainter: (spot, percent, bar, index) {
                  if (bar.spots == medianLineSpots) {
                    return FlDotCirclePainter(
                      radius: 4,
                      color: Colors.white,
                      strokeWidth: 1,
                      strokeColor: COLOR_PRIMARY,
                    );
                  } else {
                    return FlDotCirclePainter(radius: 0, color: Colors.transparent);
                  }
                },
              ),
            );
          }).toList();
        },
        touchTooltipData: LineTouchTooltipData(
          getTooltipColor: (_) => COLOR_PRIMARY,
          tooltipRoundedRadius: 8,
          tooltipPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 6,
          ),
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          getTooltipItems: (List<LineBarSpot> touchedSpots) {
            if (touchedSpots.isEmpty) return <LineTooltipItem?>[];
            final int quartileIndex =
                touchedSpots.first.x.round().clamp(0, hourBuckets - 1);
            final QuartileMapVO quartile = sortedQuartiles[quartileIndex];
            final String hourLabel =
                '${quartile.hour.toString().padLeft(2, '0')}:00';
            final String text =
                '95%: ${quartile.max.toStringAsFixed(1)}\n75%: ${quartile.q3.toStringAsFixed(1)}\n50%: ${quartile.q2.toStringAsFixed(1)}\n25%: ${quartile.q1.toStringAsFixed(1)}\n5%: ${quartile.min.toStringAsFixed(1)}\n$hourLabel';

            final LineTooltipItem tip = LineTooltipItem(
              text,
              TextStyle(
                color: Colors.white,
                fontSize: CommonTextStyles.TEXT_SIZE_10,
                fontWeight: FontWeight.w500,
                height: 1.3,
              ),
            );
            return touchedSpots.asMap().entries.map((entry) {
              return entry.key == 0 ? tip : null;
            }).toList();
          },
        ),
      ),
      extraLinesData: _thresholdLabelsExtraLinesData(
        lowThreshold: lowThreshold,
        highThreshold: highThreshold,
      ),
      rangeAnnotations: glucoseTargetBandRangeAnnotations(
        lowThreshold: lowThreshold,
        highThreshold: highThreshold,
      ),
      // 分段填充颜色（与 GlucoseAlertLineChart 的逻辑保持一致）：
      // min -> q1 使用较浅的主色；q1 -> q3 使用较深的主色；q3 -> max 再用较浅的主色。
      betweenBarsData: [
        BetweenBarsData(
          fromIndex: 0, // minLineSpots
          toIndex: 1, // q1LineSpots
          color: minMaxColor,
        ),
        BetweenBarsData(
          fromIndex: 3, // q3LineSpots
          toIndex: 4, // maxLineSpots
          color: minMaxColor,
        ),
        BetweenBarsData(
          fromIndex: 1, // q1LineSpots
          toIndex: 3, // q3LineSpots
          color: q1q3Color,
        ),
      ],
      lineBarsData: [
        LineChartBarData(
          spots: minLineSpots,
          isCurved: true,
          color: minMaxColor,
          barWidth: 1,
          isStrokeCapRound: true,
          dotData: const FlDotData(show: false),
        ),
        LineChartBarData(
          spots: q1LineSpots,
          isCurved: true,
          color: q1q3Color,
          barWidth: 1,
          isStrokeCapRound: true,
          dotData: const FlDotData(show: false),
        ),
        LineChartBarData(
          spots: medianLineSpots,
          isCurved: true,
          color: baseLineColor,
          barWidth: 1,
          isStrokeCapRound: true,
          dotData: const FlDotData(show: false),
        ),
        LineChartBarData(
          spots: q3LineSpots,
          isCurved: true,
          color: q1q3Color,
          barWidth: 1,
          isStrokeCapRound: true,
          dotData: const FlDotData(show: false),
        ),
        LineChartBarData(
          spots: maxLineSpots,
          isCurved: true,
          color: minMaxColor,
          barWidth: 1,
          isStrokeCapRound: true,
          dotData: const FlDotData(show: false),
        ),
      ],
    );
  }
}

/// 单条告警血糖折线在 fl_chart 里用的序列。
///
/// - 时间轴：X = 距 [axisStart] 的**分钟数**；左缘优先取接口 `timeRange.startTime`，否则为首点实际时间。
/// - 右缘优先取 `timeRange.endTime`，否则为末点实际时间。
/// - `value == null` 的点不参与折线，但参与时间轴范围；折线在缺值处断开。
/// - 下标轴：`axisStart` 为 null，X 为原始下标。
class _GlucoseLineSeries {
  _GlucoseLineSeries({
    required this.lines,
    required this.touchSpots,
    required this.touchIdx,
    required this.yValues,
    required this.maxX,
    required this.axisStart,
    this.bottomAxisTicks = const <double>[],
  });

  /// 缺值或超间隔处断开后的折线段。
  final List<List<FlSpot>> lines;
  final List<FlSpot> touchSpots;
  /// 与 [touchSpots] 对应，指向原始点下标。
  final List<int> touchIdx;
  final List<double> yValues;
  final double maxX;
  final DateTime? axisStart;
  /// 底部时间标签对应的 X（分钟），取自实际数据点时间。
  final List<double> bottomAxisTicks;

  bool get usesTimeAxis => axisStart != null;
}

/// CGM 测量页折线触摸数据点（用于 tooltip 展示）。
class CgmMeasureTouchSpot {
  const CgmMeasureTouchSpot({
    required this.x,
    required this.value,
    required this.measureTime,
  });

  final double x;
  final double value;
  final String measureTime;
}

/// 告警/对话趋势图：横轴范围优先使用接口 `timeRange`，否则按数据首末点时间。
class GlucoseAlertLineChart {
  static const double _microsecondsPerMinute = 60000000.0;
  static const int _gapLibreMin = 15;
  static const int _gapEaglenosMin = 15;
  static const double insulinPumpGlucoseLineWidth = 1;

  /// 相邻有效点超过该分钟数则断线：Libre2/LibreH 15 分钟，晶捷 15 分钟。
  static int maxGapMin(HSPatientModelData? patient) {
    final int sensorType = patient?.sensorType ?? 0;
    if (sensorType == SensorType.EAGLENOS_TYPE) return _gapEaglenosMin;
    return _gapLibreMin;
  }

  /// CGM 测量页趋势图：按时间排序后超 [maxGapMin] 则拆成多段折线。
  static List<List<FlSpot>> layoutCgmMeasureLineSegments({
    required Iterable<CgmDataData> points,
    required CgmMeasureChartAxis axis,
    required int maxGapMin,
  }) {
    final List<CgmDataData> sorted = points.toList()
      ..sort((a, b) => a.measureTime.compareTo(b.measureTime));
    final List<List<FlSpot>> lines = <List<FlSpot>>[];
    final List<FlSpot> seg = <FlSpot>[];
    DateTime? prevTime;
    for (final CgmDataData data in sorted) {
      final DateTime? at = CgmMeasureChartAxis.parseMeasureTime(data.measureTime);
      if (at == null) continue;
      if (at.isBefore(axis.axisStart) || at.isAfter(axis.axisEnd)) continue;
      _breakOnGap(
        lines: lines,
        seg: seg,
        prevTime: prevTime,
        at: at,
        maxGapMin: maxGapMin,
      );
      seg.add(FlSpot(axis.xForMeasureTime(at), data.value));
      prevTime = at;
    }
    _flushSegment(lines, seg);
    return lines;
  }

  static List<LineChartBarData> buildCgmMeasureLineBars(
    List<List<FlSpot>> segments, {
    Color color = COLOR_PRIMARY,
    double barWidth = 1,
  }) {
    final List<LineChartBarData> bars = <LineChartBarData>[];
    for (final List<FlSpot> part in segments) {
      if (part.isEmpty) continue;
      bars.add(
        LineChartBarData(
          spots: part,
          isCurved: true,
          curveSmoothness: 0.21,
          color: color,
          barWidth: barWidth,
          isStrokeCapRound: true,
          dotData: const FlDotData(show: false),
        ),
      );
    }
    return bars;
  }

  /// 胰岛素泵 24h 趋势图：超 [maxGapMin] 分钟断线；[maxPointCount] 保留时间最晚的 N 个点。
  static List<List<FlSpot>> layoutInsulinPumpLineSegments({
    required Iterable<CgmDataData> points,
    required InsulinPump24hChartAxis axis,
    required int maxGapMin,
    int? maxPointCount,
  }) {
    final List<CgmDataData> sorted = points.toList()
      ..sort((a, b) => a.measureTime.compareTo(b.measureTime));
    List<CgmDataData> usable = sorted;
    if (maxPointCount != null && sorted.length > maxPointCount) {
      usable = sorted.sublist(sorted.length - maxPointCount);
    }
    final List<List<FlSpot>> lines = <List<FlSpot>>[];
    final List<FlSpot> seg = <FlSpot>[];
    DateTime? prevTime;
    for (final CgmDataData data in usable) {
      final DateTime? at = CgmMeasureChartAxis.parseMeasureTime(data.measureTime);
      if (at == null || !axis.isInWindow(at)) continue;
      _breakOnGap(
        lines: lines,
        seg: seg,
        prevTime: prevTime,
        at: at,
        maxGapMin: maxGapMin,
      );
      seg.add(FlSpot(axis.xForTime(at), data.value));
      prevTime = at;
    }
    _flushSegment(lines, seg);
    return lines;
  }

  /// CGM 测量页折线触摸配置，样式与 [buildLineChartData] 一致。
  static LineTouchData buildCgmMeasureLineTouchData({
    required List<CgmMeasureTouchSpot> touchSpots,
    BaseTouchCallback<LineTouchResponse>? touchCallback,
  }) {
    return LineTouchData(
      enabled: false,
      handleBuiltInTouches: true,
      touchSpotThreshold: 20,
      touchCallback: touchCallback,
      getTouchedSpotIndicator:
          (LineChartBarData barData, List<int> spotIndexes) {
        return spotIndexes.map((_) => _buildPrimaryTouchedSpotIndicator(barData)).toList();
      },
      touchTooltipData: LineTouchTooltipData(
        getTooltipColor: (_) => COLOR_PRIMARY,
        tooltipRoundedRadius: 8,
        tooltipPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        fitInsideHorizontally: true,
        fitInsideVertically: true,
        getTooltipItems: (List<LineBarSpot> touchedSpots) {
          if (touchedSpots.isEmpty || touchSpots.isEmpty) {
            return <LineTooltipItem?>[];
          }
          final LineBarSpot baseSpot = touchedSpots.first;
          final int nearestIdx = _nearestCgmMeasureTouchSpotIndex(
            touchSpots,
            baseSpot.x,
          );
          final CgmMeasureTouchSpot spot = touchSpots[nearestIdx];
          final String hm = MyDateUtil.dateToHM(spot.measureTime);
          final LineTooltipItem item = LineTooltipItem(
            '${spot.value.toStringAsFixed(1)} mmol/L\n$hm',
            TextStyle(
              color: Colors.white,
              fontSize: CommonTextStyles.TEXT_SIZE_10,
              fontWeight: FontWeight.w500,
              height: 1.3,
            ),
          );
          return touchedSpots.asMap().entries.map((entry) {
            return entry.key == 0 ? item : null;
          }).toList();
        },
      ),
    );
  }

  static int _nearestCgmMeasureTouchSpotIndex(
    List<CgmMeasureTouchSpot> touchSpots,
    double x,
  ) {
    int nearest = 0;
    double bestDist = double.infinity;
    for (int i = 0; i < touchSpots.length; i++) {
      final double dist = (touchSpots[i].x - x).abs();
      if (dist < bestDist) {
        bestDist = dist;
        nearest = i;
      }
    }
    return nearest;
  }

  static TouchedSpotIndicatorData _buildPrimaryTouchedSpotIndicator(
    LineChartBarData barData,
  ) {
    if ((barData.color?.a ?? 255) == 0) {
      return TouchedSpotIndicatorData(
        FlLine(color: Colors.transparent, strokeWidth: 0),
        const FlDotData(show: false),
      );
    }
    return TouchedSpotIndicatorData(
      FlLine(
        color: COLOR_PRIMARY.withAlpha((0.45 * 255).toInt()),
        strokeWidth: 0,
        dashArray: [4, 3],
      ),
      FlDotData(
        show: true,
        getDotPainter: (spot, percent, bar, index) {
          return FlDotCirclePainter(
            radius: 4,
            color: Colors.white,
            strokeWidth: 2,
            strokeColor: COLOR_PRIMARY,
          );
        },
      ),
    );
  }

  static DateTime _toLocal(DateTime instant) {
    return instant.isUtc ? instant.toLocal() : instant;
  }

  /// 从实际数据时间取底部刻度 X（最多 5 个，含首尾）。
  static List<double> _bottomTicksFromDataTimes(
    List<int> order,
    List<DateTime?> times,
    DateTime axisStart,
  ) {
    final List<double> xs = <double>[];
    for (final int idx in order) {
      final DateTime? t = times[idx];
      if (t == null) continue;
      xs.add(_minutesBetween(axisStart, _toLocal(t)));
    }
    if (xs.isEmpty) {
      return <double>[0.0];
    }
    if (xs.length <= 5) {
      return xs
          .map((double e) => double.parse(e.toStringAsFixed(2)))
          .toList(growable: false);
    }
    const int target = 5;
    final SplayTreeSet<double> set = SplayTreeSet<double>();
    for (int i = 0; i < target; i++) {
      final int pos = ((xs.length - 1) * i / (target - 1)).round();
      set.add(double.parse(xs[pos].toStringAsFixed(2)));
    }
    return set.toList(growable: false);
  }

  /// 横轴为接口 `timeRange` 时：在 [0, maxX] 上均匀取刻度（最多 5 个，取整分钟供 fl_chart 匹配）。
  static List<double> _bottomTicksFromAxisRange({required double maxX}) {
    const int target = 5;
    if (maxX <= 0) {
      return <double>[0.0];
    }
    if (target <= 1) {
      return <double>[0.0];
    }
    final SplayTreeSet<double> set = SplayTreeSet<double>();
    for (int i = 0; i < target; i++) {
      final double x = maxX * i / (target - 1);
      set.add(x.roundToDouble());
    }
    return set.toList(growable: false);
  }

  static DateTime? _parseInstant(String? iso) {
    if (iso == null || iso.isEmpty) return null;
    try {
      return DateTime.parse(iso);
    } catch (_) {
      return null;
    }
  }

  static double _minutesBetween(DateTime from, DateTime to) {
    return to.difference(from).inMicroseconds / _microsecondsPerMinute;
  }

  static bool _hasValue(GlucosePointsEntity point) => point.value != null;

  static void _addSpot({
    required List<FlSpot> seg,
    required FlSpot spot,
    required List<FlSpot> touchSpots,
    required List<int> touchIdx,
    required int srcIdx,
  }) {
    seg.add(spot);
    touchSpots.add(spot);
    touchIdx.add(srcIdx);
  }

  static void _flushSegment(
    List<List<FlSpot>> lines,
    List<FlSpot> seg,
  ) {
    if (seg.isEmpty) return;
    lines.add(List<FlSpot>.from(seg));
    seg.clear();
  }

  static void _breakOnGap({
    required List<List<FlSpot>> lines,
    required List<FlSpot> seg,
    required DateTime? prevTime,
    required DateTime at,
    required int maxGapMin,
  }) {
    if (seg.isEmpty || prevTime == null) return;
    if (_minutesBetween(prevTime, at) > maxGapMin) {
      _flushSegment(lines, seg);
    }
  }

  /// 由接口点得到折线序列：缺值不默认 0；时间轴覆盖全部可解析 time（含 value 为 null）。
  static _GlucoseLineSeries _layoutSeries(
    List<GlucosePointsEntity> points, {
    required int maxGapMin,
    String? axisRangeStartIso,
    String? axisRangeEndIso,
  }) {
    if (points.isEmpty) {
      return _GlucoseLineSeries(
        lines: <List<FlSpot>>[],
        touchSpots: <FlSpot>[],
        touchIdx: <int>[],
        yValues: <double>[],
        maxX: 1.0,
        axisStart: null,
      );
    }

    final List<DateTime?> times =
        points.map((e) => _parseInstant(e.time)).toList(growable: false);
    final bool useTimeAxis =
        points.isNotEmpty && times.every((e) => e != null);

    final List<List<FlSpot>> lines = <List<FlSpot>>[];
    final List<FlSpot> seg = <FlSpot>[];
    final List<FlSpot> touchSpots = <FlSpot>[];
    final List<int> touchIdx = <int>[];
    final List<double> yValues = <double>[];

    if (!useTimeAxis) {
      final int n = points.length;
      for (int i = 0; i < n; i++) {
        if (!_hasValue(points[i])) {
          _flushSegment(lines, seg);
          continue;
        }
        final double y = points[i].value!;
        yValues.add(y);
        _addSpot(
          seg: seg,
          spot: FlSpot(i.toDouble(), y),
          touchSpots: touchSpots,
          touchIdx: touchIdx,
          srcIdx: i,
        );
      }
      _flushSegment(lines, seg);
      return _GlucoseLineSeries(
        lines: lines,
        touchSpots: touchSpots,
        touchIdx: touchIdx,
        yValues: yValues,
        maxX: n > 1 ? (n - 1).toDouble() : 1.0,
        axisStart: null,
      );
    }

    final List<int> order =
        List<int>.generate(points.length, (int i) => i);
    order.sort((int a, int b) => times[a]!.compareTo(times[b]!));

    final DateTime? rangeStart = _parseInstant(axisRangeStartIso);
    final DateTime? rangeEnd = _parseInstant(axisRangeEndIso);
    final bool useApiRange = rangeStart != null &&
        rangeEnd != null &&
        !rangeEnd.isBefore(rangeStart);

    final DateTime tFirst = _toLocal(times[order.first]!);
    final DateTime tLast = _toLocal(times[order.last]!);

    final DateTime axisStart;
    double spanMinutes;
    final List<double> bottomTicks;
    if (useApiRange) {
      final DateTime start = _toLocal(rangeStart);
      final DateTime end = _toLocal(rangeEnd);
      axisStart = start;
      spanMinutes = _minutesBetween(start, end);
      if (spanMinutes < 1e-6) {
        spanMinutes = 1;
      }
      bottomTicks = _bottomTicksFromAxisRange(maxX: spanMinutes);
    } else {
      axisStart = tFirst;
      spanMinutes = _minutesBetween(axisStart, tLast);
      if (spanMinutes < 1e-6) {
        spanMinutes = 1;
      }
      bottomTicks = _bottomTicksFromDataTimes(order, times, axisStart);
    }

    DateTime? prevTime;
    for (final int idx in order) {
      if (!_hasValue(points[idx])) {
        _flushSegment(lines, seg);
        prevTime = null;
        continue;
      }
      final DateTime at = _toLocal(times[idx]!);
      _breakOnGap(
        lines: lines,
        seg: seg,
        prevTime: prevTime,
        at: at,
        maxGapMin: maxGapMin,
      );
      final double x = _minutesBetween(axisStart, at);
      final double y = points[idx].value!;
      yValues.add(y);
      _addSpot(
        seg: seg,
        spot: FlSpot(x, y),
        touchSpots: touchSpots,
        touchIdx: touchIdx,
        srcIdx: idx,
      );
      prevTime = at;
    }
    _flushSegment(lines, seg);

    return _GlucoseLineSeries(
      lines: lines,
      touchSpots: touchSpots,
      touchIdx: touchIdx,
      yValues: yValues,
      maxX: spanMinutes,
      axisStart: axisStart,
      bottomAxisTicks: bottomTicks,
    );
  }

  static double _resolveChartMaxY(List<double> values) {
    double peak = 0;
    for (final double v in values) {
      if (v > peak) peak = v;
    }
    if (peak.ceil() < 15) return 15;
    final int c = peak.ceil();
    if (c % 5 == 0) return c + 5;
    return (peak / 5).ceil() * 5;
  }

  /// fl_chart 底部 `interval: 1` 传入整分钟 value，与刻度 X 允许 ±1 分钟误差。
  static bool _axisMinuteLabelMatch(double axisValue, double tickX) {
    return (axisValue - tickX).abs() <= 1.0;
  }

  /// 底部等距时间标签（与 [buildLineChartData] 内刻度选取规则一致）。
  static List<String> resolveEvenBottomLabels({
    required List<GlucosePointsEntity> displayPoints,
    int maxGapMin = _gapLibreMin,
    String? axisRangeStartTime,
    String? axisRangeEndTime,
  }) {
    if (displayPoints.isEmpty) return <String>[];

    final _GlucoseLineSeries series = _layoutSeries(
      displayPoints,
      maxGapMin: maxGapMin,
      axisRangeStartIso: axisRangeStartTime,
      axisRangeEndIso: axisRangeEndTime,
    );

    if (series.usesTimeAxis && series.axisStart != null) {
      return series.bottomAxisTicks.map((double tx) {
        final DateTime tickLocal = series.axisStart!.add(
          Duration(microseconds: (tx * 60000000).round()),
        );
        return MyDateUtil.dateToHM(tickLocal.toIso8601String());
      }).toList(growable: false);
    }

    final int len = displayPoints.length;
    final List<double> keyTicks = <double>[
      0,
      series.maxX * 0.25,
      series.maxX * 0.5,
      series.maxX * 0.75,
      series.maxX,
    ];
    return keyTicks.map((double value) {
      final int idx = value.round().clamp(0, len - 1);
      return MyDateUtil.dateToHM(displayPoints[idx].time ?? '');
    }).toList(growable: false);
  }

  /// 构建告警趋势图 `LineChartData`
  static LineChartData buildLineChartData({
    required List<GlucosePointsEntity> displayPoints,
    double lowThreshold = 3.9,
    double highThreshold = 10.0,
    bool showBottomAxisTitles = true,
    int maxGapMin = _gapLibreMin,
    String? axisRangeStartTime,
    String? axisRangeEndTime,
  }) {
    final _GlucoseLineSeries series = _layoutSeries(
      displayPoints,
      maxGapMin: maxGapMin,
      axisRangeStartIso: axisRangeStartTime,
      axisRangeEndIso: axisRangeEndTime,
    );
    const Color normalLineColor = COLOR_PRIMARY;

    final List<LineChartBarData> lineBars = <LineChartBarData>[];
    for (final List<FlSpot> part in series.lines) {
      if (part.isEmpty) continue;
      lineBars.add(
        LineChartBarData(
          spots: part,
          isCurved: true,
          curveSmoothness: 0.21,
          color: normalLineColor,
          barWidth: 1.5,
          isStrokeCapRound: true,
          dotData: const FlDotData(show: false),
        ),
      );
    }

    final double chartMaxY = _resolveChartMaxY(
      series.yValues.isNotEmpty ? series.yValues : <double>[0],
    );

    final List<double> timeAxisBottomTicks =
        series.usesTimeAxis ? series.bottomAxisTicks : <double>[];

    final double bottomTitleInterval;
    if (series.usesTimeAxis && timeAxisBottomTicks.length >= 2) {
      final double step =
          series.maxX / (timeAxisBottomTicks.length - 1);
      bottomTitleInterval = step >= 2 ? step.floorToDouble() : 1;
    } else if (series.usesTimeAxis) {
      bottomTitleInterval = 1;
    } else {
      bottomTitleInterval =
          series.maxX / 4 <= 0 ? 1.0 : series.maxX / 4;
    }

    return LineChartData(
      minX: 0,
      maxX: series.maxX,
      minY: 0,
      maxY: chartMaxY,
      clipData: FlClipData.all(),
      lineTouchData: LineTouchData(
        enabled: true,
        handleBuiltInTouches: true,
        touchSpotThreshold: 20,
        getTouchedSpotIndicator: (LineChartBarData barData, List<int> spotIndexes) {
          // 辅助线允许参与命中定位，但不显示点/竖线；主曲线显示指示点。
          if ((barData.color?.a ?? 255) == 0) {
            return spotIndexes.map((_) {
              return TouchedSpotIndicatorData(
                FlLine(color: Colors.transparent, strokeWidth: 0),
                const FlDotData(show: false),
              );
            }).toList();
          }
          return spotIndexes.map((_) {
            return TouchedSpotIndicatorData(
              FlLine(
                color: COLOR_PRIMARY.withAlpha((0.45 * 255).toInt()),
                strokeWidth: 0,
                dashArray: [4, 3],
              ),
              FlDotData(
                show: true,
                getDotPainter: (spot, percent, bar, index) {
                  return FlDotCirclePainter(
                    radius: 4,
                    color: Colors.white,
                    strokeWidth: 2,
                    strokeColor: COLOR_PRIMARY,
                  );
                },
              ),
            );
          }).toList();
        },
        touchTooltipData: LineTouchTooltipData(
          getTooltipColor: (_) => COLOR_PRIMARY,
          tooltipRoundedRadius: 8,
          tooltipPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          getTooltipItems: (List<LineBarSpot> touchedSpots) {
            if (touchedSpots.isEmpty ||
                displayPoints.isEmpty ||
                series.touchSpots.isEmpty) {
              return <LineTooltipItem?>[];
            }
            final LineBarSpot baseSpot = touchedSpots.first;
            int nearestSorted = 0;
            double bestDist = double.infinity;
            for (int si = 0; si < series.touchSpots.length; si++) {
              final double d = (series.touchSpots[si].x - baseSpot.x).abs();
              if (d < bestDist) {
                bestDist = d;
                nearestSorted = si;
              }
            }
            final int idx = series.touchIdx[nearestSorted];
            final String hm = MyDateUtil.dateToHM(displayPoints[idx].time ?? '');
            final double value = displayPoints[idx].value!;
            final LineTooltipItem item = LineTooltipItem(
              '${value.toStringAsFixed(1)} mmol/L\n$hm',
              TextStyle(
                color: Colors.white,
                fontSize: CommonTextStyles.TEXT_SIZE_10,
                fontWeight: FontWeight.w500,
                height: 1.3,
              ),
            );
            return touchedSpots.asMap().entries.map((entry) {
              return entry.key == 0 ? item : null;
            }).toList();
          },
        ),
      ),
      gridData: FlGridData(show: false),
      borderData: _dialogueCgmAxisBorderData(),
      titlesData: FlTitlesData(
        show: true,
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: kDialogueCgmLeftAxisReservedSize,
            interval: _dialogueCgmLeftAxisInterval(chartMaxY),
            getTitlesWidget: _dialogueCgmLeftTitleWidget,
          ),
        ),
        bottomTitles: showBottomAxisTitles
            ? AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: kDialogueCgmBottomLabelHeight,
                  interval: bottomTitleInterval <= 0 ? 1 : bottomTitleInterval,
                  getTitlesWidget: (value, meta) {
                    if (displayPoints.isEmpty) return const SizedBox.shrink();
                    final int len = displayPoints.length;
                    final DateTime? axisStart = series.axisStart;

                    final String hmLabel;
                    if (axisStart != null) {
                      if (value < -1e-3) {
                        return const SizedBox.shrink();
                      }
                      if (value > series.maxX + 0.5) {
                        return const SizedBox.shrink();
                      }
                      double? matchedX;
                      for (final double tx in timeAxisBottomTicks) {
                        if (_axisMinuteLabelMatch(value, tx)) {
                          matchedX = tx;
                          break;
                        }
                      }
                      if (matchedX == null) {
                        return const SizedBox.shrink();
                      }
                      final DateTime tickLocal = axisStart.add(
                        Duration(microseconds: (matchedX * 60000000).round()),
                      );
                      hmLabel = MyDateUtil.dateToHM(tickLocal.toIso8601String());
                    } else {
                      final List<double> keyTicks = <double>[
                        0,
                        series.maxX * 0.25,
                        series.maxX * 0.5,
                        series.maxX * 0.75,
                        series.maxX,
                      ];
                      final bool isKeyTick =
                          keyTicks.any((t) => (value - t).abs() < 0.01);
                      if (!isKeyTick) return const SizedBox.shrink();
                      final int idx = value.round().clamp(0, len - 1);
                      hmLabel = MyDateUtil.dateToHM(displayPoints[idx].time ?? '');
                    }

                    return SideTitleWidget(
                      meta: meta,
                      space: 4,
                      fitInside: SideTitleFitInsideData.fromTitleMeta(
                        meta,
                        distanceFromEdge: 0,
                      ),
                      child: Text(
                        hmLabel,
                        style: _dialogueCgmBottomLabelStyle(),
                      ),
                    );
                  },
                ),
              )
            : const AxisTitles(
                sideTitles: SideTitles(
                  showTitles: false,
                  reservedSize: 0,
                ),
              ),
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      ),
      extraLinesData: buildExtraLinesData(
        lowThreshold: lowThreshold,
        highThreshold: highThreshold,
      ),
      rangeAnnotations: glucoseTargetBandRangeAnnotations(
        lowThreshold: lowThreshold,
        highThreshold: highThreshold,
      ),
      betweenBarsData: [
        // BetweenBarsData(
        //   fromIndex: 2,
        //   toIndex: 1,
        //   gradient: LinearGradient(
        //     colors: [
        //       COLOR_DCEDC8,
        //       COLOR_E8F5E9,
        //     ],
        //   ),
        // ),
      ],
      lineBarsData: lineBars.isNotEmpty
          ? lineBars
          : <LineChartBarData>[
              LineChartBarData(
                spots: const <FlSpot>[FlSpot(0, 0)],
                isCurved: true,
                color: Colors.transparent,
                barWidth: 0,
                dotData: const FlDotData(show: false),
              ),
            ],
    );
  }

  /// 阈值 Y 是否命中（用于 grid 层虚线）。
  static bool isThresholdY(double value, double target) =>
      (value - target).abs() < 0.001;

  /// fl_chart 在 [lineBarsData] 为空时跳过 extraLines 绘制；补占位折线保证阈值标签可画。
  static List<LineChartBarData> ensureCgmMeasureLineBars(
    List<LineChartBarData> bars,
  ) {
    if (bars.isNotEmpty) return bars;
    return [
      LineChartBarData(
        spots: const [FlSpot(0, 0)],
        color: Colors.transparent,
        barWidth: 0,
        dotData: const FlDotData(show: false),
      ),
    ];
  }

  static const FlLine _thresholdDashLine = FlLine(
    color: COLOR_D0D0D0,
    strokeWidth: 1,
    dashArray: [3, 4],
  );

  /// CGM 测量页血糖图 grid：仅竖向刻度线（泵页等场景用）。
  static FlGridData buildVerticalOnlyGridData({
    required double verticalInterval,
    required bool Function(double) checkToShowVerticalLine,
  }) {
    return FlGridData(
      show: true,
      drawVerticalLine: true,
      drawHorizontalLine: false,
      verticalInterval: verticalInterval,
      checkToShowVerticalLine: checkToShowVerticalLine,
      getDrawingVerticalLine: (value) => const FlLine(
        color: COLOR_EBEDF0,
        strokeWidth: 1,
      ),
    );
  }

  /// CGM 测量/泵页血糖图 grid：仅阈值横向虚线。
  static FlGridData buildHorizontalThresholdGridData({
    double lowThreshold = 3.9,
    double highThreshold = 10,
  }) {
    return FlGridData(
      show: true,
      drawVerticalLine: false,
      drawHorizontalLine: true,
      horizontalInterval: 0.1,
      checkToShowHorizontalLine: (double value) =>
          isThresholdY(value, lowThreshold) ||
          isThresholdY(value, highThreshold),
      getDrawingHorizontalLine: (_) => _thresholdDashLine,
    );
  }

  /// CGM 测量/泵页血糖图 grid：竖向刻度线 + 阈值横向虚线（画在填充区下方）。
  static FlGridData buildCgmMeasureGridData({
    required double verticalInterval,
    required bool Function(double) checkToShowVerticalLine,
    double lowThreshold = 3.9,
    double highThreshold = 10,
  }) {
    return FlGridData(
      show: true,
      drawVerticalLine: true,
      drawHorizontalLine: true,
      verticalInterval: verticalInterval,
      checkToShowVerticalLine: checkToShowVerticalLine,
      getDrawingVerticalLine: (value) => const FlLine(
        color: COLOR_EBEDF0,
        strokeWidth: 1,
      ),
      horizontalInterval: 0.1,
      checkToShowHorizontalLine: (double value) =>
          isThresholdY(value, lowThreshold) ||
          isThresholdY(value, highThreshold),
      getDrawingHorizontalLine: (_) => _thresholdDashLine,
    );
  }

  /// 统一告警阈值辅助线样式：低阈值在下方标注，高阈值在上方标注。
  static ExtraLinesData buildExtraLinesData({
    required double lowThreshold,
    required double highThreshold,
  }) {
    return ExtraLinesData(
      extraLinesOnTop: true,
      horizontalLines: [
        HorizontalLine(
          y: lowThreshold,
          color: Colors.transparent,
          strokeWidth: 0,
          label: HorizontalLineLabel(
            show: true,
            alignment: Alignment.bottomRight,
            padding: EdgeInsets.only(right: 5.w, top: 5.w),
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_10,
              color: COLOR_FF645D,
            ),
            labelResolver: (line) => ' ${line.y}',
          ),
        ),
        HorizontalLine(
          y: highThreshold,
          color: Colors.transparent,
          strokeWidth: 0,
          label: HorizontalLineLabel(
            show: true,
            alignment: Alignment.topRight,
            padding: EdgeInsets.only(right: 5.w, bottom: 5.w),
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_10,
              color: COLOR_FF7D17,
            ),
            labelResolver: (line) => ' ${line.y}',
          ),
        ),
      ],
    );
  }
}
