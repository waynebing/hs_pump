import 'package:get/get.dart';

/// 贴敷泵独立壳：底栏「数据 / 我的」，不复用 eCare [IndexLogic]。
class PatchPumpIndexLogic extends GetxController {
  static const int tabData = 0;
  static const int tabSettings = 1;

  int selectedIndex = tabData;

  void onItemTaped(int index) {
    if (index != tabData && index != tabSettings) {
      return;
    }
    if (selectedIndex == index) {
      return;
    }
    selectedIndex = index;
    update();
  }
}
