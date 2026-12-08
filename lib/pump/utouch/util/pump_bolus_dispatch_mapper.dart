import 'package:ecare_health_flutter/pump/common/model/pump_bolus_meal_setting.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_preset_bolus_config.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_temp_bolus_item.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_preset_bolus_mapper.dart';
import 'package:ecare_health_flutter/pump/utouch/model/pump_parser_support_models.dart';
import 'package:ecare_health_flutter/pump/utouch/protocol/pump_protocol_util.dart';

/// 0x0253 预设大剂量下发计划。
class PumpBolusDispatchPlan {
  const PumpBolusDispatchPlan({
    required this.setOptions,
    required this.meals,
    this.error,
  });

  final int setOptions;
  final List<PumpPresetBolusMeal> meals;
  final String? error;

  bool get isValid => error == null && meals.length == 4;
}

/// 联影泵 0x0263/0x0253 预设大剂量 ↔ 设置页模型。
abstract final class PumpBolusDispatchMapper {
  static const int pumpTempSlotIndex = 3;
  static const String pumpLiveTempId = 'pump_live_temp';

  static const List<String> _displayMealNames = ['早餐', '中餐', '晚餐'];

  static PumpPresetBolusMeal? pumpTempMeal(PumpPresetBolusConfig? config) {
    if (config == null || config.meals.length <= pumpTempSlotIndex) {
      return null;
    }
    return config.meals[pumpTempSlotIndex];
  }

  /// 合并当天已下发记录、泵内临时槽与当前会话草稿。
  static List<PumpTempBolusItem> mergeTempBoluses({
    required List<PumpTempBolusItem> dispatchedToday,
    required List<PumpTempBolusItem> sessionDrafts,
    PumpPresetBolusConfig? config,
  }) {
    final merged = dispatchedToday.map((e) => e.copy()).toList();
    final drafts = sessionDrafts
        .where((draft) => !draft.dispatched)
        .map((draft) => draft.copy())
        .toList();
    final pumpMeal = pumpTempMeal(config);

    if (pumpMeal != null && pumpMeal.totalUnits > 0) {
      final matched = _findMatchingDispatched(merged, pumpMeal);
      if (matched != null) {
        _applyPumpMealToItem(matched, pumpMeal);
      } else {
        final draftIndex = drafts.indexWhere(
          (draft) =>
              draft.id == pumpLiveTempId ||
              tempItemMatchesPumpMeal(draft, pumpMeal),
        );
        if (draftIndex >= 0) {
          _applyPumpMealToItem(drafts[draftIndex], pumpMeal);
        } else {
          drafts.add(_tempItemFromPumpMeal(pumpMeal));
        }
      }
    }

    for (final draft in drafts) {
      if (draft.totalUnits <= 0) {
        continue;
      }
      if (merged.any((item) => item.id == draft.id)) {
        continue;
      }
      merged.add(draft);
    }
    return merged;
  }

  static bool tempItemMatchesPumpMeal(
    PumpTempBolusItem item,
    PumpPresetBolusMeal pumpMeal,
  ) {
    final probe = _tempItemFromPumpMeal(pumpMeal);
    if (item.snapshot != null) {
      return item.snapshot!.matches(probe);
    }
    return _tempParamsEqual(item, probe);
  }

  static PumpTempBolusItem? _findMatchingDispatched(
    List<PumpTempBolusItem> dispatched,
    PumpPresetBolusMeal pumpMeal,
  ) {
    for (final item in dispatched) {
      if (tempItemMatchesPumpMeal(item, pumpMeal)) {
        return item;
      }
    }
    return null;
  }

  static void _applyPumpMealToItem(
    PumpTempBolusItem item,
    PumpPresetBolusMeal meal,
  ) {
    item.type = PumpBolusPresetType.fromProtocol(meal.type);
    item.totalUnits = meal.totalUnits;
    item.squareUnits = meal.squareUnits;
    item.durationHours = meal.durationMinutes / 60.0;
    item.fromPump = false;
  }

  static PumpTempBolusItem _tempItemFromPumpMeal(PumpPresetBolusMeal meal) {
    return PumpTempBolusItem(
      id: pumpLiveTempId,
      type: PumpBolusPresetType.fromProtocol(meal.type),
      totalUnits: meal.totalUnits,
      squareUnits: meal.squareUnits,
      durationHours: meal.durationMinutes / 60.0,
      fromPump: true,
    );
  }

  static bool _tempParamsEqual(
    PumpTempBolusItem a,
    PumpTempBolusItem b,
  ) {
    return a.type == b.type &&
        _doseEquals(a.totalUnits, b.totalUnits) &&
        _doseEquals(a.squareUnits, b.squareUnits) &&
        _durationEquals(a.durationHours, b.durationHours);
  }

  static bool _doseEquals(double a, double b) {
    return (a * 1000).round() == (b * 1000).round();
  }

  static bool _durationEquals(double a, double b) {
    return (a * 2).round() == (b * 2).round();
  }

  static List<PumpBolusMealSetting> mealsFromPumpConfig(
    PumpPresetBolusConfig config,
  ) {
    return PumpPresetBolusMapper.mealsFromPumpConfig(config);
  }

  /// 保存时下发三餐；泵内「临时」槽保持缓存不变。
  static PumpBolusDispatchPlan buildFullSavePlan(
    List<PumpBolusMealSetting> uiMeals, {
    PumpPresetBolusConfig? cached,
    double? maxBolusUnits,
  }) {
    return _buildPlan(
      uiMeals: uiMeals,
      cached: cached,
      maxBolusUnits: maxBolusUnits,
      setOptions: PumpProtocolUtil.presetBolusSetAllMeals,
      snackOverride: null,
    );
  }

  /// 临时大剂量下发：仅写泵内「临时」槽（0x08），早/中/晚保持缓存。
  static PumpBolusDispatchPlan buildTempBolusDispatchPlan(
    PumpBolusMealSetting temp, {
    PumpPresetBolusConfig? cached,
    double? maxBolusUnits,
  }) {
    return _buildPlan(
      uiMeals: const [],
      cached: cached,
      maxBolusUnits: maxBolusUnits,
      setOptions: PumpPresetBolusConfig.optionSnack,
      snackOverride: temp,
    );
  }

  static PumpBolusDispatchPlan _buildPlan({
    required List<PumpBolusMealSetting> uiMeals,
    required PumpPresetBolusConfig? cached,
    required int setOptions,
    required PumpBolusMealSetting? snackOverride,
    double? maxBolusUnits,
  }) {
    final slots = <PumpPresetBolusMeal>[];
    for (var i = 0; i < PumpPresetBolusConfig.mealNames.length; i++) {
      final pumpName = PumpPresetBolusConfig.mealNames[i];
      PumpPresetBolusMeal slot;
      if (i == 3 && snackOverride != null) {
        slot = toPumpMeal(snackOverride, pumpName);
      } else if (i < _displayMealNames.length) {
        final displayName = _displayMealNames[i];
        final ui = _findUiMeal(uiMeals, displayName);
        slot = ui != null
            ? toPumpMeal(ui, pumpName)
            : _cachedOrEmptyMeal(cached, i);
      } else {
        slot = _cachedOrEmptyMeal(cached, i);
      }
      final error = PumpProtocolUtil.validatePresetBolusMeal(
        slot,
        maxBolusUnits: maxBolusUnits,
      );
      if (error != null) {
        return PumpBolusDispatchPlan(
          setOptions: setOptions,
          meals: const [],
          error: error,
        );
      }
      slots.add(slot);
    }
    return PumpBolusDispatchPlan(
      setOptions: setOptions,
      meals: slots,
    );
  }

  static PumpBolusMealSetting? _findUiMeal(
    List<PumpBolusMealSetting> uiMeals,
    String displayName,
  ) {
    for (final meal in uiMeals) {
      if (meal.name == displayName) {
        return meal;
      }
    }
    return null;
  }

  static PumpPresetBolusMeal _cachedOrEmptyMeal(
    PumpPresetBolusConfig? cached,
    int index,
  ) {
    if (cached != null &&
        index < cached.meals.length &&
        index < PumpPresetBolusConfig.mealNames.length) {
      return cached.meals[index];
    }
    return PumpPresetBolusMeal(
      name: PumpPresetBolusConfig.mealNames[index],
      totalUnits: 0,
      squareUnits: 0,
      durationMinutes: 0,
      type: 0,
    );
  }

  static PumpPresetBolusMeal toPumpMeal(
    PumpBolusMealSetting ui,
    String protocolName,
  ) {
    final type = ui.type.protocolValue;
    final total = PumpProtocolUtil.quantizePresetBolusUnits(ui.totalUnits);
    final square = switch (ui.type) {
      PumpBolusPresetType.normal => 0.0,
      PumpBolusPresetType.square =>
        PumpProtocolUtil.quantizePresetBolusUnits(ui.totalUnits),
      PumpBolusPresetType.dual =>
        PumpProtocolUtil.quantizePresetBolusUnits(ui.squareUnits),
    };
    final durationMinutes = ui.type == PumpBolusPresetType.normal
        ? 0
        : PumpProtocolUtil.quantizePresetBolusDurationMinutes(ui.durationHours);
    return PumpPresetBolusMeal(
      name: protocolName,
      totalUnits: total,
      squareUnits: square,
      durationMinutes: durationMinutes,
      type: type,
    );
  }
}
