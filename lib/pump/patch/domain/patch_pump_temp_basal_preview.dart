import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_segment.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';

/// 临时基础率输入范围，对照原型 `basal-temp`（时长 0.5～12 小时，0.5 步进）。
abstract final class PatchPumpTempBasalLimits {
  static const int minPercent = -90;
  static const int maxPercent = 200;
  static const int percentStep = 5;
  static const double minRateUph = 0.1;
  static const double maxRateUph = 10.0;
  static const double rateStep = 0.1;
  static const int minDurationMinutes = 30;
  static const int maxDurationMinutes = 12 * 60;
  static const int durationStepMinutes = 30;

  static double clampDurationHours(double hours) {
    final stepped = (hours * 2).round() / 2;
    return stepped.clamp(0.5, 12.0);
  }

  static int clampDurationMinutes(int minutes) {
    final hours = clampDurationHours(minutes / 60.0);
    return (hours * 60).round();
  }
}

class PatchPumpTempBasalBar {
  const PatchPumpTempBasalBar({
    required this.startMinutes,
    required this.endMinutes,
    required this.rateUph,
    required this.origRateUph,
    required this.isTemp,
  });

  final int startMinutes;
  final int endMinutes;
  final double rateUph;
  final double origRateUph;
  final bool isTemp;

  int get flexMinutes => (endMinutes - startMinutes).clamp(1, 24 * 60);

  String get startLabel => PumpBasalSegment.formatMinutes(startMinutes);

  String get endLabel => PumpBasalSegment.formatMinutes(endMinutes);
}

bool patchPumpTempWindowContains({
  required int midMinutes,
  required int windowStartMinutes,
  required int durationMinutes,
}) {
  const day = 24 * 60;
  if (durationMinutes >= day) return true;
  final start = ((windowStartMinutes % day) + day) % day;
  final mid = ((midMinutes % day) + day) % day;
  final end = start + durationMinutes;
  if (end <= day) return mid >= start && mid < end;
  return mid >= start || mid < (end - day);
}

double patchPumpApplyTempBasalRate({
  required double baseRate,
  required PatchPumpTempBasalKind kind,
  required int percentDelta,
  required double fixedRateUph,
}) {
  final next = kind == PatchPumpTempBasalKind.absolute
      ? fixedRateUph
      : (baseRate * (1 + percentDelta / 100.0));
  final rounded = (next * 10).round() / 10;
  return rounded.clamp(
    PatchPumpTempBasalLimits.minRateUph,
    PatchPumpTempBasalLimits.maxRateUph,
  );
}

/// 在标准基础率柱上叠加临时窗口，对照原型 `getTempBasalPreviewSegs`。
List<PatchPumpTempBasalBar> patchPumpTempBasalPreviewBars({
  required List<PumpBasalSegment> base,
  required int windowStartMinutes,
  required int durationMinutes,
  required PatchPumpTempBasalKind kind,
  required int percentDelta,
  required double fixedRateUph,
}) {
  if (base.isEmpty) return const [];
  const day = 24 * 60;
  final duration = PatchPumpTempBasalLimits.clampDurationMinutes(durationMinutes);
  final start = ((windowStartMinutes % day) + day) % day;
  final cuts = <int>{start};
  if (duration < day) {
    cuts.add((start + duration) % day);
  }
  cuts.removeWhere((cut) => cut <= 0 || cut >= day);

  final split = <PumpBasalSegment>[];
  for (final segment in base) {
    final points = <int>[segment.startMinutes];
    for (final cut in cuts) {
      if (cut > segment.startMinutes && cut < segment.endMinutes) {
        points.add(cut);
      }
    }
    points.add(segment.endMinutes);
    points.sort();
    for (var i = 0; i < points.length - 1; i++) {
      if (points[i + 1] <= points[i]) continue;
      split.add(
        PumpBasalSegment(
          startMinutes: points[i],
          endMinutes: points[i + 1],
          rateUph: segment.rateUph,
        ),
      );
    }
  }

  final applied = <PatchPumpTempBasalBar>[];
  for (final segment in split) {
    final mid = ((segment.startMinutes + segment.endMinutes) / 2).floor();
    final isTemp = patchPumpTempWindowContains(
      midMinutes: mid,
      windowStartMinutes: start,
      durationMinutes: duration,
    );
    final orig = segment.rateUph;
    final rate = isTemp
        ? patchPumpApplyTempBasalRate(
            baseRate: orig,
            kind: kind,
            percentDelta: percentDelta,
            fixedRateUph: fixedRateUph,
          )
        : orig;
    applied.add(
      PatchPumpTempBasalBar(
        startMinutes: segment.startMinutes,
        endMinutes: segment.endMinutes,
        rateUph: rate,
        origRateUph: orig,
        isTemp: isTemp,
      ),
    );
  }
  return _mergeTempBasalBars(applied);
}

List<PatchPumpTempBasalBar> _mergeTempBasalBars(List<PatchPumpTempBasalBar> bars) {
  if (bars.isEmpty) return bars;
  final out = <PatchPumpTempBasalBar>[bars.first];
  for (var i = 1; i < bars.length; i++) {
    final last = out.last;
    final next = bars[i];
    if (last.endMinutes == next.startMinutes &&
        last.isTemp == next.isTemp &&
        (last.rateUph - next.rateUph).abs() < 0.001 &&
        (last.origRateUph - next.origRateUph).abs() < 0.001) {
      out[out.length - 1] = PatchPumpTempBasalBar(
        startMinutes: last.startMinutes,
        endMinutes: next.endMinutes,
        rateUph: last.rateUph,
        origRateUph: last.origRateUph,
        isTemp: last.isTemp,
      );
    } else {
      out.add(next);
    }
  }
  return out;
}

List<PumpBasalSegment> patchPumpBasalProfileToSegments(
    PatchPumpBasalProfile profile) {
  const day = 24 * 60;
  return [
    for (final segment in profile.segments)
      PumpBasalSegment(
        startMinutes: (segment.startSecond / 60).round().clamp(0, day),
        endMinutes: segment.endSecond >= 86400
            ? day
            : (segment.endSecond / 60).round().clamp(0, day),
        rateUph: segment.unitsPerHour,
      ),
  ];
}

String patchPumpTempBasalConfirmMessage({
  required PatchPumpTempBasalKind kind,
  required int percentDelta,
  required double rateUph,
  required double durationHours,
}) {
  final hours = PatchPumpTempBasalLimits.clampDurationHours(durationHours)
      .toStringAsFixed(1);
  if (kind == PatchPumpTempBasalKind.absolute) {
    return '基础率将设为固定值 ${rateUph.toStringAsFixed(1)} U/h，持续 $hours 小时后自动恢复标准输注。';
  }
  final sign = percentDelta >= 0 ? '+' : '';
  return '基础率将调整 $sign$percentDelta%，持续 $hours 小时后自动恢复标准输注。';
}

bool patchPumpShowsTempBasalNavLink({
  required bool featureEnabled,
  required bool wearMode,
  required PatchPumpSnapshot snapshot,
}) {
  if (wearMode || !featureEnabled) return false;
  return snapshot.isReady &&
      snapshot.lifecycleStage == PatchPumpLifecycleStage.infusing;
}

/// 结束佩戴成功与否以 0x05 的 status=stopped 为准，不以 0x17 应答为准。
bool patchPumpEndWearSucceededFromDeviceStatus(int? deviceStatusCode) =>
    deviceStatusCode == PatchPumpProtocolConstants.deviceStatusStopped;
