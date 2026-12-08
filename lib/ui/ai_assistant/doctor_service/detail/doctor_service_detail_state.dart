import 'package:ecare_health_flutter/ui/ai_assistant/doctor_service/model/doctor_service_package.dart';
import 'package:flutter/material.dart';

class DoctorServiceDetailState {
  DoctorServiceDetailState({
    required this.servicePackage,
    required this.accentColor,
    required this.icon,
  });

  final DoctorServicePackage servicePackage;
  final Color accentColor;
  final IconData icon;
}
