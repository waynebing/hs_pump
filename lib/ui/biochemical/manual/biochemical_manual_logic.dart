import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:flutter/material.dart';

import 'biochemical_manual_state.dart';

class BiochemicalManualLogic extends BaseGetxController {
  final BiochemicalManualState state = BiochemicalManualState();

  late PageController pageController;

  @override
  void onInit() {
    super.onInit();
    pageController =
        PageController(initialPage: state.currentIndex, keepPage: false);
    pageController.addListener(() {
      state.currentIndex = pageController.page?.round() ?? 0;
      update();
    });
  }

  @override
  void onClose() {
    pageController.dispose();
    super.onClose();
  }
}
