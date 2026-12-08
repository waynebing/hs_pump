import 'dart:convert';

import 'package:ecare_health_flutter/pump/common/model/pump_bolus_meal_setting.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PatchPumpBolusPreset {
  PatchPumpBolusPreset({
    required this.name,
    required this.type,
    required this.amount,
    required this.squareDose,
    required this.durationMin,
    this.temp = false,
  });

  String name;
  PumpBolusPresetType type;
  double amount;
  double squareDose;
  int durationMin;
  bool temp;

  Map<String, dynamic> toJson() => {
        'name': name,
        'type': type.name,
        'amount': amount,
        'squareDose': squareDose,
        'durationMin': durationMin,
        'temp': temp,
      };

  factory PatchPumpBolusPreset.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? PumpBolusPresetType.normal.name;
    return PatchPumpBolusPreset(
      name: (json['name'] as String? ?? '').trim(),
      type: PumpBolusPresetType.values.firstWhere(
        (value) => value.name == typeName,
        orElse: () => PumpBolusPresetType.normal,
      ),
      amount: (json['amount'] as num?)?.toDouble() ?? 5.0,
      squareDose: (json['squareDose'] as num?)?.toDouble() ?? 0,
      durationMin: json['durationMin'] as int? ?? 30,
      temp: json['temp'] as bool? ?? false,
    );
  }
}

String patchPumpNextTempBolusName(Iterable<String> usedNames) {
  final used = usedNames.toSet();
  if (!used.contains('临时')) return '临时';
  var suffix = 1;
  while (used.contains('临时$suffix')) {
    suffix++;
  }
  return '临时$suffix';
}

abstract final class PatchPumpBolusPresetStore {
  static const String _key = 'patch_pump.bolus_presets.v1';
  static const int maxCount = 6;

  static List<PatchPumpBolusPreset> defaults() => [
        PatchPumpBolusPreset(
          name: '早餐',
          type: PumpBolusPresetType.normal,
          amount: 5.0,
          squareDose: 2.5,
          durationMin: 30,
        ),
        PatchPumpBolusPreset(
          name: '中餐',
          type: PumpBolusPresetType.normal,
          amount: 6.0,
          squareDose: 3.0,
          durationMin: 30,
        ),
        PatchPumpBolusPreset(
          name: '晚餐',
          type: PumpBolusPresetType.normal,
          amount: 5.0,
          squareDose: 2.5,
          durationMin: 30,
        ),
      ];

  static Future<List<PatchPumpBolusPreset>> loadMeals() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return defaults();
    try {
      final json = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final list = json['meals'];
      final meals = <PatchPumpBolusPreset>[];
      if (list is List) {
        for (final item in list) {
          if (item is! Map) continue;
          final meal = PatchPumpBolusPreset.fromJson(
            Map<String, dynamic>.from(item),
          );
          if (meal.name.isEmpty || meal.temp) continue;
          meals.add(meal);
        }
      }
      return meals.isEmpty ? defaults() : meals;
    } on Object {
      return defaults();
    }
  }

  static Future<void> saveMeals(List<PatchPumpBolusPreset> meals) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        'meals': meals
            .where((meal) => !meal.temp)
            .map((meal) => meal.toJson())
            .toList(),
      }),
    );
  }
}
