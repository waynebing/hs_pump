import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';

/// 临时基础率时间窗（对齐 cgm_dev [PumpCoordinator.resolveTempBasalWindow]）。
abstract final class PumpTempBasalWindow {
  static const int segmentMs = 30 * 60 * 1000;

  static (int startMs, int endMs) resolve({
    required int durationHalfHours,
    required int elapsedSeconds,
    required int nowMs,
  }) {
    final durationMs = durationHalfHours * segmentMs;
    final elapsedMs = elapsedSeconds > 0 ? elapsedSeconds * 1000 : 0;
    final startMs = PumpDateUtils.truncateEpochToMinute(nowMs - elapsedMs);
    final endMs = startMs + durationMs;
    return (startMs, endMs);
  }
}
