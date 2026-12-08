import 'package:ecare_health_flutter/pump/common/model/pump_bolus_meal_setting.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_temp_bolus_item.dart';

enum BolusSelectionKind { preset, temp }

class UtouchBolusSettingState {
  static const List<String> mealNames = ['早餐', '中餐', '晚餐'];

  BolusSelectionKind selectionKind = BolusSelectionKind.preset;
  int selectedMealIndex = 0;
  int selectedTempIndex = 0;

  List<PumpBolusMealSetting> meals = [];
  /// 进入页 / 上次下发成功后的各餐基准值；未选中且本地改过但未选中则回退到此。
  List<PumpBolusMealSetting> baselineMeals = [];
  final Set<int> dirtyMealIndices = {};

  /// 当天已下发（本地）+ 当前会话未下发草稿。
  List<PumpTempBolusItem> tempBoluses = [];

  bool saving = false;

  bool get hasUnsavedChanges => dirtyMealIndices.isNotEmpty;

  List<PumpTempBolusItem> get visibleTempBoluses =>
      tempBoluses.where((e) => e.visibleOnChart).toList();
}
