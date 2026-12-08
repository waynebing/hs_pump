import 'package:ecare_health_flutter/pump/common/model/pump_bolus_meal_setting.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_preset_bolus_config.dart';

/// 泵预设大剂量配置 ↔ 业务层餐次模型（不含 UI 会话/临时大剂量合并逻辑）。
abstract final class PumpPresetBolusMapper {
  static const List<String> displayMealNames = ['早餐', '中餐', '晚餐'];

  static List<PumpBolusMealSetting> mealsFromPumpConfig(
    PumpPresetBolusConfig config,
  ) {
    return List<PumpBolusMealSetting>.generate(
      displayMealNames.length,
      (index) {
        if (index >= config.meals.length) {
          return PumpBolusMealSetting(
            name: displayMealNames[index],
            type: PumpBolusPresetType.normal,
            totalUnits: 0,
            squareUnits: 0,
            durationHours: 0,
          );
        }
        final meal = config.meals[index];
        return PumpBolusMealSetting(
          name: displayMealNames[index],
          type: PumpBolusPresetType.fromProtocol(meal.type),
          totalUnits: meal.totalUnits,
          squareUnits: meal.squareUnits,
          durationHours: meal.durationMinutes / 60.0,
        );
      },
    );
  }
}
