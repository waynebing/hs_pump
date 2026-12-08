import 'package:ecare_health_flutter/ui/ai_assistant/doctor_service/detail/doctor_service_detail_page.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/doctor_service/list/doctor_service_state.dart';
import 'package:get/get.dart';

class DoctorServiceLogic extends GetxController {
  final DoctorServiceState state = DoctorServiceState();

  void openDetail(int index) {
    Get.to(
      () => DoctorServiceDetailPage(
        servicePackage: state.packages[index],
        accentColor: state.accentColorAt(index),
        icon: state.iconAt(index),
      ),
    );
  }
}
