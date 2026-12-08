import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';

import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';

/// 运行中的临时基础率（对齐 cgm_dev [PumpDataRepository.RuntimeTempBasal]）。
///
/// 在 §0x02B3 尚未切到 type=3 或仍返回滞后的 type=1 时，保护首页当前基础率展示。
abstract final class PumpRuntimeTempBasalStore {
  static const String modeAbsolute = 'abs';
  static const String modePercent = 'pct';

  static const String _keyPrefix = 'utouch_runtime_temp_basal_v1_';

  static String _key(String pumpSn, String field) =>
      '$_keyPrefix${pumpSn}_$field';

  static Future<bool> isRunning(String pumpSn) async {
    return (await _getLong(pumpSn, 'run')) == 1;
  }

  static Future<String> getMode(String pumpSn) async {
    return (await _getValue(pumpSn, 'mode')) ?? '';
  }

  static Future<int> getStartMs(String pumpSn) async {
    return _getLong(pumpSn, 'start');
  }

  static Future<int> getEndMs(String pumpSn) async {
    return _getLong(pumpSn, 'end');
  }

  static Future<int> getPercent(String pumpSn) async {
    return _getLong(pumpSn, 'percent');
  }

  static Future<double> getTempRate(String pumpSn) async {
    return _getDouble(pumpSn, 'tempRate');
  }

  /// 绝对值临时基础率 U/h（与 [getTempRate] 相同，对齐 cgm_dev F_TEMP_RATE）。
  static Future<double> getAbsoluteRate(String pumpSn) async {
    return getTempRate(pumpSn);
  }

  static Future<bool> isActiveAt(String pumpSn, int epochMs) async {
    if (pumpSn.isEmpty || epochMs <= 0) {
      return false;
    }
    if (!await isRunning(pumpSn)) {
      return false;
    }
    final startMs = await getStartMs(pumpSn);
    final endMs = await getEndMs(pumpSn);
    if (startMs > 0 && epochMs < startMs) {
      return false;
    }
    if (endMs > startMs && epochMs >= endMs) {
      return false;
    }
    return true;
  }

  static Future<void> savePercentRunning({
    required String pumpSn,
    required int startMs,
    required int endMs,
    required int percent,
    required double restoredStdRate,
    required double tempRate,
  }) async {
    if (pumpSn.isEmpty || percent <= 0 || tempRate <= 0) {
      return;
    }
    final start = PumpDateUtils.truncateEpochToMinute(startMs);
    final end = endMs > start ? endMs : 0;
    await _saveLong(pumpSn, 'run', 1);
    await _saveValue(pumpSn, 'mode', modePercent);
    await _saveLong(pumpSn, 'start', start);
    await _saveLong(pumpSn, 'end', end);
    await _saveLong(pumpSn, 'percent', percent);
    await _saveDouble(pumpSn, 'stdRate', restoredStdRate);
    await _saveDouble(pumpSn, 'tempRate', tempRate);
  }

  static Future<void> saveAbsoluteRunning({
    required String pumpSn,
    required int startMs,
    required int endMs,
    required double restoredStdRate,
    required double tempRate,
  }) async {
    if (pumpSn.isEmpty || tempRate <= 0) {
      return;
    }
    final start = PumpDateUtils.truncateEpochToMinute(startMs);
    final end = endMs > start ? endMs : 0;
    await _saveLong(pumpSn, 'run', 1);
    await _saveValue(pumpSn, 'mode', modeAbsolute);
    await _saveLong(pumpSn, 'start', start);
    await _saveLong(pumpSn, 'end', end);
    await _saveLong(pumpSn, 'percent', 0);
    await _saveDouble(pumpSn, 'stdRate', restoredStdRate);
    await _saveDouble(pumpSn, 'tempRate', tempRate);
  }

  static Future<void> clearRunning(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await _saveLong(pumpSn, 'run', 0);
    await _saveValue(pumpSn, 'mode', '');
    await _saveLong(pumpSn, 'start', 0);
    await _saveLong(pumpSn, 'end', 0);
    await _saveLong(pumpSn, 'percent', 0);
    await _saveDouble(pumpSn, 'stdRate', 0);
    await _saveDouble(pumpSn, 'tempRate', 0);
  }

  static Future<void> clearForPump(String pumpSn) async {
    await clearRunning(pumpSn);
  }

  static Future<void> _saveValue(
    String pumpSn,
    String field,
    String value,
  ) async {
    await LocalStorage.save(_key(pumpSn, field), value);
  }

  static Future<String?> _getValue(String pumpSn, String field) async {
    if (pumpSn.isEmpty) {
      return null;
    }
    return LocalStorage.get(_key(pumpSn, field));
  }

  static Future<int> _getLong(String pumpSn, String field) async {
    final raw = await _getValue(pumpSn, field);
    if (raw == null || raw.isEmpty) {
      return 0;
    }
    return int.tryParse(raw) ?? 0;
  }

  static Future<void> _saveLong(String pumpSn, String field, int value) async {
    await LocalStorage.save(_key(pumpSn, field), '$value');
  }

  static Future<double> _getDouble(String pumpSn, String field) async {
    final raw = await _getValue(pumpSn, field);
    if (raw == null || raw.isEmpty) {
      return 0;
    }
    return double.tryParse(raw) ?? 0;
  }

  static Future<void> _saveDouble(
    String pumpSn,
    String field,
    double value,
  ) async {
    await LocalStorage.save(_key(pumpSn, field), '$value');
  }
}
