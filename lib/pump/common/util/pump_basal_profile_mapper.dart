import 'package:ecare_health_flutter/pump/common/model/pump_basal_mode_snapshot.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_segment.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_profile.dart';

/// 48 段基础率（每段 30 分钟）与界面分段之间的转换。
abstract final class PumpBasalProfileMapper {
  static const int slotMinutes = 30;
  static const int slotCount = PumpBasalProfile.segmentCount;
  static const int dayMinutes = slotCount * slotMinutes;

  static bool ratesEqual(double a, double b) => (a - b).abs() < 0.001;

  /// 将 48 段基础率合并为相邻同速率的展示段（仅 custom / 泵数据展示用）。
  static List<PumpBasalSegment> segmentsFromProfile48(
    List<double> rates, {
    bool mergeAdjacentSameRate = true,
  }) {
    if (rates.length < slotCount) {
      return [];
    }
    if (!mergeAdjacentSameRate) {
      return List<PumpBasalSegment>.generate(slotCount, (index) {
        return PumpBasalSegment(
          startMinutes: index * slotMinutes,
          endMinutes: (index + 1) * slotMinutes,
          rateUph: rates[index],
        );
      });
    }
    final out = <PumpBasalSegment>[];
    var start = 0;
    var current = rates[0];
    for (var i = 1; i <= slotCount; i++) {
      final atEnd = i == slotCount;
      final changed = !atEnd && !ratesEqual(rates[i], current);
      if (atEnd || changed) {
        out.add(PumpBasalSegment(
          startMinutes: start * slotMinutes,
          endMinutes: i * slotMinutes,
          rateUph: current,
        ));
        if (!atEnd) {
          start = i;
          current = rates[i];
        }
      }
    }
    return out;
  }

  static PumpBasalModeSnapshot snapshotFromSegments(
    List<PumpBasalSegment> segments,
  ) {
    if (segments.isEmpty) {
      return PumpBasalModeSnapshot(
        logicalEndMinutes: const [],
        logicalRates: const [0],
      );
    }
    return PumpBasalModeSnapshot(
      logicalEndMinutes: segments.length <= 1
          ? const []
          : segments
              .sublist(0, segments.length - 1)
              .map((e) => e.endMinutes)
              .toList(),
      logicalRates: segments.map((e) => e.rateUph).toList(),
    );
  }

  static PumpBasalModeSnapshot snapshotFromProfile48(
    List<double> rates, {
    bool mergeAdjacentSameRate = true,
  }) {
    return snapshotFromSegments(
      segmentsFromProfile48(
        rates,
        mergeAdjacentSameRate: mergeAdjacentSameRate,
      ),
    );
  }

  /// 按当前逻辑段还原为 48 段基础率（下发泵用）。
  static List<double> profile48FromSnapshot(PumpBasalModeSnapshot snapshot) {
    final slots = List<double>.filled(slotCount, 0);
    final count = snapshot.logicalRates.length;
    for (var i = 0; i < count; i++) {
      final start = i == 0 ? 0 : snapshot.logicalEndMinutes[i - 1];
      final end = i == count - 1 ? dayMinutes : snapshot.logicalEndMinutes[i];
      final rate = snapshot.logicalRates[i];
      for (var m = start; m < end; m += slotMinutes) {
        final index = m ~/ slotMinutes;
        if (index >= 0 && index < slotCount) {
          slots[index] = rate;
        }
      }
    }
    return slots;
  }
}
