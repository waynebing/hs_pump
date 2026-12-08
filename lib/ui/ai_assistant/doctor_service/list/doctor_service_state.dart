import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/doctor_service/model/doctor_service_package.dart';
import 'package:flutter/material.dart';

class DoctorServiceState {
  final List<DoctorServicePackage> packages = doctorServicePackages;

  /// 列表/详情强调色统一与「糖尿病基础服务包」一致。
  static const Color accentColor = COLOR_PRIMARY;

  static const List<IconData> icons = [
    Icons.monitor_heart_outlined,
    Icons.insights_outlined,
    Icons.health_and_safety_outlined,
    Icons.pregnant_woman_outlined,
  ];

  Color accentColorAt(int index) => accentColor;

  IconData iconAt(int index) => icons[index];
}
