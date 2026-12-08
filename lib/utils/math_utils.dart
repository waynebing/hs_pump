import 'dart:math';

import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';

class HesiMathUtils {
  static double percentValue(List<int> arr, int idx, int precision) {
    if (idx > arr.length - 1) {
      return 0.0;
    }

    // 求和
    double sum = 0.0;
    for (int i = 0; i < arr.length; i++) {
      sum += arr[i];
    }

    num digits = pow(10, precision);
    List<double> votesPerQuota = List.filled(arr.length, 0.0);
    for (int i = 0; i < arr.length; i++) {
      double val = (arr[i] / sum) * digits * 100;
      votesPerQuota[i] = val;
    }

    double targetSeats = digits * 100;
    List<int> seats = List.filled(arr.length, 0);
    for (int i = 0; i < votesPerQuota.length; i++) {
      seats[i] = votesPerQuota[i].floor();
    }

    double currentSum = 0.0;
    for (int i = 0; i < seats.length; i++) {
      currentSum += seats[i];
    }

    List<double> remainder = List.filled(arr.length, 0.0);
    for (int i = 0; i < seats.length; i++) {
      remainder[i] = votesPerQuota[i] - seats[i];
    }

    while (currentSum < targetSeats) {
      double max = 0.0;
      int maxId = 0;
      for (int i = 0; i < remainder.length; i++) {
        if (remainder[i] > max) {
          max = remainder[i];
          maxId = i;
        }
      }
      seats[maxId]++;
      remainder[maxId] = 0.0;
      currentSum++;
    }

    return seats[idx] / digits;
  }

  /// 目前的临床研究显示血脂范围的正常值，总胆固醇在<5.2mmol/L，甘油三酯的正常值在<1.7mmol/L，而高密度脂蛋白胆固醇的正常值在1.0~2.2mmol/L，而低密度脂蛋白胆固醇在0~3.37mmol/L
  /// 根据总胆固醇测量值判断总胆固醇测量结果：0--正常，1--偏低，2--偏高
  ///
  /// @param bloodLipidTCvalue 总胆固醇测量值
  /// @return 0--正常，1--偏低，2--偏高
  static int bloodLipidTCResultJudgment(double bloodLipidTCvalue) {
    //正常范围2.8~5.17mmol/L
    int result = 0;
    if (bloodLipidTCvalue >= 5.2) {
      result = 2;
    }
    return result;
  }

  /// @param bloodLipidTGvalue 甘油三酯测量值
  /// @return 0--正常，1--偏低，2--偏高
  static int bloodLipidTGResultJudgment(double bloodLipidTGvalue) {
    //正常范围0.56~1.7mmol/L
    int result = 0;
    if (bloodLipidTGvalue >= 1.7) {
      result = 2;
    }
    return result;
  }

  /// @param bloodLipidHDLCvalue 高密度脂蛋白胆固醇测量值
  /// @return 0--正常，1--偏低，2--偏高
  static int bloodLipidHDLCResultJudgment(double bloodLipidHDLCvalue) {
    //正常范围0.94~2.0mmol/L
    int result = 0;
    if (bloodLipidHDLCvalue < 1.0) {
      result = 1;
    } else if (bloodLipidHDLCvalue > 2.2) {
      result = 2;
    } else {
      result = 0;
    }
    return result;
  }

  /// @param bloodLipidLDLCvalue 低密度脂蛋白胆固醇测量值
  /// @return 0--正常，1--偏低，2--偏高
  static int bloodLipidLDLCResultJudgment(double bloodLipidLDLCvalue) {
    //正常范围2.07~3.12mmol/L
    int result = 0;
    if (bloodLipidLDLCvalue < 0) {
      result = 1;
    } else if (bloodLipidLDLCvalue > 3.37) {
      result = 2;
    } else {
      result = 0;
    }
    return result;
  }

  /// 根据测性别和尿酸测量值判断尿酸测量结果：0--正常，1--偏低，2--偏高
  ///
  /// @param sex   性别 2--未知，0--男，1--女
  /// @param value 测量值
  /// @return 0--正常，1--偏低，2--偏高
  static int uricAcidResultJudgment(int sex, int value) {
    //女:正常范围155-357  男:正常范围208-428  umol/l
    int result = 0;
    if (sex == 0) {//性别男
      if (value < 208) {
        result = 1;
      } else if (value > 428) {
        result = 2;
      } else {
        result = 0;
      }
    } else if (sex == 1) {//性别女
      if (value < 155) {
        result = 1;
      } else if (value > 357) {
        result = 2;
      } else {
        result = 0;
      }
    } else {//性别未知
      if (value < 155) {
        result = 1;
      } else if (value > 428) {
        result = 2;
      } else {
        result = 0;
      }
    }
    return result;
  }

  /// 根据测量时段值和测量值判断测量结果：0--正常，1--偏低，2--偏高
  ///
  /// @param periodKey  时段
  /// @param value      测量值
  /// @param periodList 时段列表
  /// @return 0--正常，1--偏低，2--偏高
  static int glucoseResultJudgment(String periodKey, double value, List<MeasurePeriodModelData> periodList) {
    if (value == AnalyzerValue.MEASURE_LO) {
      return 1;
    } else if (value == AnalyzerValue.MEASURE_HI) {
      return 2;
    }

    int result = 0;
    for (MeasurePeriodModelData period in periodList) {
      if (periodKey == period.measurePeriod) {
        if (value < period.minValue) {
          result = 1;
        } else if (value > period.maxValue) {
          result = 2;
        } else {
          result = 0;
        }
        break;
      }
    }
    return result;
  }

  /// @return 0--正常，1--偏低，2--偏高
  static int ketoneResultJudgment(double ketoneValue) {
    //正常范围0.03~0.3mmol/L
    int result = 0;
    if (ketoneValue < 0.03) {
      result = 1;
    } else if (ketoneValue > 0.3) {
      result = 2;
    } else {
      result = 0;
    }
    return result;
  }
}