import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'history_state.dart';

class GlucoseHistoryLogic extends BaseGetxController {
  final GlucoseHistoryState state = GlucoseHistoryState();
  late PageController pageController;

  @override
  void onInit() {
    super.onInit();
    state.from = Get.arguments;
    if(state.from == 1){
      state.currentIndex = 0;
    } else {
      state.currentIndex = 1;
    }
    pageController =
        PageController(initialPage: state.currentIndex, keepPage: true);
    pageController.addListener(() {
      state.currentIndex = pageController.page?.round() ?? 0;
      update();
    });
  }

  @override
  void onClose() {
    super.onClose();
    pageController.dispose();
    state.pages.clear();
  }
}
