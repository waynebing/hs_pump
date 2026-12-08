import 'dart:convert';
import 'dart:io';

import 'package:ecare_health_flutter/eaglenos/cgm/algorithm_struct.dart';
import 'package:ecare_health_flutter/eaglenos/cgm/api_algorithm_data.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

class CgmApiHelper {
  static String baseUrl = "https://cgmsdk.jelicare.com";

  // 设置 baseUrl
  static void setBaseUrl(String url) {
    baseUrl = url;
  }

  static AlgorithmStruct convertApiDataToStruct(ApiAlgorithmData apiData) {
    try {
      int k1 = (parseDouble(apiData.k1) * 100).round();
      int b1 = (parseDouble(apiData.b1) * 100).round();
      int t1 = (parseDouble(apiData.t1)).round();
      int kv = (parseDouble(apiData.kv) * 100).round();
      int b0 = (parseDouble(apiData.b0) * 100).round();
      int tc = (parseDouble(apiData.tc) * 1000).round();
      double e1d = parseDouble(apiData.e1);
      int e1 = ((e1d == 0.0 ? 1.0 : e1d) * 100).round();

      return AlgorithmStruct(
        k1: k1,
        b1: b1,
        t1: t1,
        kv: kv,
        b0: b0,
        tc: tc,
        e1: e1,
      );
    } catch (e, s) {
      LogUtil().logD(tag: "EaglenosCgmDevice", msg: "Failed to convert API data to AlgorithmStruct: $e");
      throw Exception("Failed to convert API data to AlgorithmStruct: $e");
    }
  }

  static double parseDouble(String? s) {
    if (s != null && s.isNotEmpty && s != "null") {
      return double.tryParse(s) ?? 0.0;
    }
    return 0.0;
  }

  static int parseByte(String? s) {
    if (s != null && s.isNotEmpty && s != "null") {
      return int.tryParse(s) ?? 0;
    }
    return 0;
  }
}