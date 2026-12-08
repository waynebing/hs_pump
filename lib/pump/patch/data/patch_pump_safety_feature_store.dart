import 'package:shared_preferences/shared_preferences.dart';

/// 安全参数里仅保存在本机的功能开关（临时基础率、方波/双波大剂量、安全码）。
abstract final class PatchPumpSafetyFeatureStore {
  static const tempBasalKey = 'patch_pump.safety.temp_basal_enabled';
  static const squareBolusKey = 'patch_pump.safety.square_bolus_enabled';
  static const lowMedKey = 'patch_pump.safety.low_med_u';
  static const infusionRateKey = 'patch_pump.safety.bolus_rate_u_min';
  static const bolusPinKey = 'patch_pump.safety.bolus_pin_enabled';

  /// 对照原型 `DRAWER_SAFETY_CODE`，泵安全码目前为固定 4 位。
  static const defaultSafetyCode = '1234';

  static Future<bool> isTempBasalEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(tempBasalKey) ?? false;
  }

  static Future<bool> isSquareBolusEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(squareBolusKey) ?? false;
  }

  static Future<void> setTempBasalEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(tempBasalKey, enabled);
  }

  static Future<void> setSquareBolusEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(squareBolusKey, enabled);
  }

  static Future<bool> isBolusPinEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(bolusPinKey) ?? false;
  }

  static Future<void> setBolusPinEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(bolusPinKey, enabled);
  }

  static String safetyCode() => defaultSafetyCode;
}
