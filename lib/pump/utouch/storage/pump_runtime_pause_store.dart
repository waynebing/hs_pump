import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';

import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';

/// 实时暂停输注状态（按 pumpSN 存储）。
abstract final class PumpRuntimePauseStore {
  static const String _keyPrefix = 'utouch_runtime_pause_v1_';

  static String _key(String pumpSn, String field) =>
      '$_keyPrefix${pumpSn}_$field';

  static Future<bool> isPaused(String pumpSn) async {
    return (await _getLong(pumpSn, 'paused')) == 1;
  }

  static Future<int> getPauseStartMs(String pumpSn) async {
    return _getLong(pumpSn, 'start');
  }

  /// 上一次 0x0303 应答的 paused，用于边沿检测。
  static Future<bool> wasDeliveryPaused(String pumpSn) async {
    return (await _getLong(pumpSn, 'lastDelivery')) == 1;
  }

  static Future<void> saveDeliveryPaused(String pumpSn, bool paused) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await _saveLong(pumpSn, 'lastDelivery', paused ? 1 : 0);
  }

  static Future<void> savePaused(String pumpSn, int pauseStartMs) async {
    if (pumpSn.isEmpty || pauseStartMs <= 0) {
      return;
    }
    await _saveLong(pumpSn, 'paused', 1);
    await _saveLong(pumpSn, 'start', pauseStartMs);
  }

  static Future<void> clearPaused(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await _saveLong(pumpSn, 'paused', 0);
    await _saveLong(pumpSn, 'start', 0);
  }

  /// 记录一次已完成的暂停→恢复区间，供基础率合成剔除该时段。
  static Future<void> saveCompletedPauseGap(
    String pumpSn,
    int pauseStartMs,
    int resumeMs,
  ) async {
    if (pumpSn.isEmpty) {
      return;
    }
    pauseStartMs = PumpDateUtils.truncateEpochToMinute(pauseStartMs);
    resumeMs = PumpDateUtils.truncateEpochToMinute(resumeMs);
    if (pauseStartMs <= 0 || resumeMs <= pauseStartMs) {
      return;
    }
    final entry = '$pauseStartMs,$resumeMs;';
    final existing = await _getValue(pumpSn, 'gaps') ?? '';
    if (existing.contains(entry)) {
      return;
    }
    await _saveValue(pumpSn, 'gaps', existing + entry);
  }

  /// 与合成窗口有交集的已完成暂停区间 [pauseStart, resumeMs]。
  static Future<List<(int start, int end)>> loadCompletedPauseGaps(
    String pumpSn,
    int windowStartMs,
    int windowEndMs,
  ) async {
    final out = <(int, int)>[];
    if (pumpSn.isEmpty || windowEndMs <= windowStartMs) {
      return out;
    }
    final raw = await _getValue(pumpSn, 'gaps');
    if (raw == null || raw.isEmpty) {
      return out;
    }
    for (final part in raw.split(';')) {
      if (part.isEmpty) {
        continue;
      }
      final pair = part.split(',');
      if (pair.length != 2) {
        continue;
      }
      final pauseStart = int.tryParse(pair[0].trim());
      final resume = int.tryParse(pair[1].trim());
      if (pauseStart == null || resume == null || resume <= pauseStart) {
        continue;
      }
      if (resume <= windowStartMs || pauseStart >= windowEndMs) {
        continue;
      }
      out.add((pauseStart, resume));
    }
    return out;
  }

  static Future<void> clearForPump(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await clearPaused(pumpSn);
    await _saveValue(pumpSn, 'gaps', '');
    await _saveLong(pumpSn, 'lastDelivery', 0);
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
      return '';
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

  static Future<void> _saveLong(
    String pumpSn,
    String field,
    int value,
  ) async {
    await LocalStorage.save(_key(pumpSn, field), '$value');
  }
}
