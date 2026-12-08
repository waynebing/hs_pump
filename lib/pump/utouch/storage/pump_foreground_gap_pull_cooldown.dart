import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';

abstract final class PumpForegroundGapPullCooldown {
  static const Duration duration = Duration(hours: 1);
  static const String _keyPrefix =
      'utouch_pump_foreground_gap_full_pull_ms_v1_';

  static String _key(String pumpSn) => '$_keyPrefix$pumpSn';

  static Future<int> getLastStartedMs(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return 0;
    }
    final raw = await LocalStorage.get(_key(pumpSn));
    return int.tryParse(raw ?? '') ?? 0;
  }

  static bool isCoolingDown({
    required int lastStartedMs,
    required int nowMs,
  }) {
    if (lastStartedMs <= 0 || nowMs < lastStartedMs) {
      return false;
    }
    return nowMs - lastStartedMs < duration.inMilliseconds;
  }

  static Duration remaining({
    required int lastStartedMs,
    required int nowMs,
  }) {
    if (!isCoolingDown(lastStartedMs: lastStartedMs, nowMs: nowMs)) {
      return Duration.zero;
    }
    return Duration(
      milliseconds: duration.inMilliseconds - (nowMs - lastStartedMs),
    );
  }

  static Future<void> markStarted(String pumpSn, {required int nowMs}) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await LocalStorage.save(_key(pumpSn), '$nowMs');
  }
}
