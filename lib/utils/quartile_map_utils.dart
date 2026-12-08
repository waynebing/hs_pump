import 'dart:math' as math;

/// 对应后端 QuartileMapVO
class QuartileMapVO {
  QuartileMapVO({
    required this.hour,
    required this.min,
    required this.max,
    required this.q1,
    required this.q2,
    required this.q3,
  });

  final int hour;
  final double min;
  final double max;
  final double q1;
  final double q2;
  final double q3;
}

/// 对应后端 CgmBloodGlucoseVO（四分位只需要 hour + measureValue）
class CgmBloodGlucosePoint {
  const CgmBloodGlucosePoint({
    required this.hour,
    required this.measureValue,
    this.measureTime,
  });

  final int hour; // 0-23
  final double measureValue;
  final String? measureTime;
}

/// 复刻 Java：selectQuartileMap(startDate, endDate, patientId, cgmSN) 的“计算部分”
///
/// 说明：
/// - 输入已经是“某段时间内、某设备”的原始点列表（过滤条件如 measure_value>0 在上游或这里都可再做一次）
/// - 按 `hour` 分组
/// - 每小时点数 < 5 则跳过
/// - measureValue 升序后计算：
///   - min / max：5% 和 95% 分位点（你给的插值/取值逻辑）
///   - q1/q2/q3：四分位数（你给的 number%4 / number%2 分支与插值逻辑）
List<QuartileMapVO> selectQuartileMap({
  required List<CgmBloodGlucosePoint> bloodGlucoseVOList,
}) {
  // Java 里 map = groupingBy(getHour)
  final Map<int, List<CgmBloodGlucosePoint>> byHour = <int, List<CgmBloodGlucosePoint>>{};
  for (final p in bloodGlucoseVOList) {
    // Java SQL: measure_value > 0；这里做一次兜底。
    if (p.measureValue <= 0) continue;
    byHour.putIfAbsent(p.hour, () => <CgmBloodGlucosePoint>[]).add(p);
  }

  final List<QuartileMapVO> quartileMapVOList = <QuartileMapVO>[];

  byHour.forEach((int hour, List<CgmBloodGlucosePoint> points) {
    if (points.isEmpty || points.length < 5) return;

    // Java: v.sort(Comparator.comparing(getMeasureValue))
    points.sort((a, b) => a.measureValue.compareTo(b.measureValue));
    final List<double> v = points.map((e) => e.measureValue).toList(growable: false);

    // Java: number = v.size() + 1
    final int number = v.length + 1;

    // min/max：复刻 Java 5% / 95% 插值逻辑
    final double minValue = _calcMin95(v: v, number: number, isMin: true);
    final double maxValue = _calcMin95(v: v, number: number, isMin: false);

    // Q1/Q2/Q3：复刻 Java 四分位逻辑
    final _Quartiles q = _calcQuartiles(v: v, number: number);

    quartileMapVOList.add(
      QuartileMapVO(
        hour: hour,
        min: minValue,
        max: maxValue,
        q1: q.q1,
        q2: q.q2,
        q3: q.q3,
      ),
    );
  });

  quartileMapVOList.sort((a, b) => a.hour.compareTo(b.hour));

  // 如果最后一组是 23:00，而 00:00 也有数据，则补一个 24:00 的“闭合点”。
  // 24:00 直接复用 00:00 的 min/q1/q2/q3/max，保证曲线末端和首端衔接。
  if (quartileMapVOList.isNotEmpty && quartileMapVOList.last.hour == 23) {
    final List<QuartileMapVO> hour0Candidates =
        quartileMapVOList.where((e) => e.hour == 0).toList(growable: false);
    if (hour0Candidates.isNotEmpty) {
      final QuartileMapVO hour0 = hour0Candidates.first;
      quartileMapVOList.add(
        QuartileMapVO(
          hour: 24,
          min: hour0.min,
          max: hour0.max,
          q1: hour0.q1,
          q2: hour0.q2,
          q3: hour0.q3,
        ),
      );
      // 确保仍按 hour 递增
      quartileMapVOList.sort((a, b) => a.hour.compareTo(b.hour));
    }
  }

  return quartileMapVOList;
}

class _Quartiles {
  _Quartiles(this.q1, this.q2, this.q3);
  final double q1;
  final double q2;
  final double q3;
}

// 复刻 Java min/max 分位计算：5%/95%（含 position5Value 的 HALF_UP 到 2 位小数）
double _calcMin95({
  required List<double> v,
  required int number,
  required bool isMin,
}) {
  // Java：position5Value = number / 20, scale=2, HALF_UP
  final double position5Value = _roundHalfUp(number / 20.0, 2);
  final double position95Value = position5Value * 19;

  if (isMin) {
    // Java：
    // if (1.compareTo(position5Value) > 0) min=v[0]
    if (1.0.compareTo(position5Value) > 0) {
      return v.first;
    }

    // int5Value = (int) position5Value.doubleValue()
    int int5Value = position5Value.toInt(); // trunc toward zero
    // Java 逻辑下通常不会越界；这里防御一下。
    int5Value = int5Value.clamp(1, v.length - 1);

    // value5 = v[int5-1]*0.95 + v[int5]*0.05
    return v[int5Value - 1] * 0.95 + v[int5Value] * 0.05;
  }

  // max
  // Java：if (position95Value > v.size) max=last
  if (position95Value.compareTo(v.length.toDouble()) > 0) {
    return v.last;
  }

  int int95Value = position95Value.toInt(); // trunc
  int95Value = int95Value.clamp(1, v.length - 1);

  // value95 = v[int95-1]*0.05 + v[int95]*0.95
  return v[int95Value - 1] * 0.05 + v[int95Value] * 0.95;
}

// 复刻 Java 四分位计算（Q1/Q2/Q3）
_Quartiles _calcQuartiles({
  required List<double> v,
  required int number, // v.size + 1
}) {
  // Java: if (number % 4 == 0) ... else ...
  if (number % 4 == 0) {
    final int idxQuarter = number ~/ 4; // integer division
    final int idxHalf = number ~/ 2;
    return _Quartiles(
      v[idxQuarter - 1],
      v[idxHalf - 1],
      v[idxQuarter * 3 - 1],
    );
  }

  // number % 4 != 0：走 else 分支
  // Q2：
  final double q2;
  if (number % 2 == 0) {
    final int idxHalf = number ~/ 2;
    q2 = v[idxHalf - 1];
  } else {
    final int idxHalf = number ~/ 2; // floor
    q2 = (v[idxHalf - 1] + v[idxHalf]) / 2.0;
  }

  // Q1：
  // Java：
  // bigDecimal = number/4, scale=2, HALF_UP
  // q1Decimal = q1 - floor(q1)
  // v1 = v[number/4 - 1] (int div)
  // v3 = v[number/4]
  // Q1 = v1*(1-q1Decimal) + v3*q1Decimal
  final double q1Rounded = _roundHalfUp(number / 4.0, 2);
  final double q1Decimal = q1Rounded - q1Rounded.floorToDouble();
  final int idxQuarter = number ~/ 4; // int div
  final double q1 = v[idxQuarter - 1] * (1.0 - q1Decimal) + v[idxQuarter] * q1Decimal;

  // Q3：
  // Java：
  // q3 = q1Rounded * 3
  // q3Decimal = q3 - floor(q3)
  // v4 = v[(int)q3 - 1]
  // v6 = v[(int)q3]
  // Q3 = v4*(1-q3Decimal) + v6*q3Decimal
  final double q3Rounded = q1Rounded * 3.0;
  final double q3Decimal = q3Rounded - q3Rounded.floorToDouble();
  final int idxQ3 = q3Rounded.toInt(); // trunc = floor since positive
  final double q3 = v[idxQ3 - 1] * (1.0 - q3Decimal) + v[idxQ3] * q3Decimal;

  return _Quartiles(q1, q2, q3);
}

// 复刻 Java RoundingMode.HALF_UP：scale=digits，0.5 向上
double _roundHalfUp(double value, int scale) {
  final double m = math.pow(10, scale).toDouble();
  final double scaled = value * m;
  // HALF_UP：>= x.5 向上；对正数等价于 (x + 0.5).floor
  final double rounded =
      scaled >= 0 ? (scaled + 0.5).floorToDouble() : (scaled - 0.5).ceilToDouble();
  return rounded / m;
}

/// 可选：从后端 measure_time 字符串里提取 hour（Java：SUBSTR(measure_time, 12, 2)）
/// - 若可解析为 DateTime，则取 dt.hour
/// - 否则尝试 substring(11, 13)（对应 1-based 第 12 位开始取 2 位）
int extractHourFromMeasureTime(String measureTime) {
  try {
    final DateTime dt = DateTime.parse(measureTime);
    // 业务要求：displayPoints.time 是 UTC(Z) 时，需要转成本地时间的 hour 来分组。
    return dt.toLocal().hour;
  } catch (_) {
    // ignore
  }

  if (measureTime.length >= 13) {
    final String hh = measureTime.substring(11, 13);
    return int.tryParse(hh) ?? 0;
  }

  return 0;
}

