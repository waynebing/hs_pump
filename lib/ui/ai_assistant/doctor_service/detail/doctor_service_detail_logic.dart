import 'package:ecare_health_flutter/ui/ai_assistant/doctor_service/detail/doctor_service_detail_state.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/doctor_service/model/doctor_service_package.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class DoctorServiceDetailLogic extends GetxController {
  DoctorServiceDetailLogic({
    required DoctorServicePackage servicePackage,
    required Color accentColor,
    required IconData icon,
  }) : state = DoctorServiceDetailState(
          servicePackage: servicePackage,
          accentColor: accentColor,
          icon: icon,
        );

  final DoctorServiceDetailState state;

  void purchase() {}
}
