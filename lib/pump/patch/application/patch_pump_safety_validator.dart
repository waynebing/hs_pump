import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';

class PatchPumpSafetyValidator {
  const PatchPumpSafetyValidator();

  PatchPumpValidationResult validateBasal(
    PatchPumpBasalProfile profile,
    PatchPumpSafetyPolicy policy,
  ) {
    final issues = <PatchPumpValidationIssue>[];
    final segments = profile.segments;
    if (segments.isEmpty || segments.length > 48) {
      issues.add(
        const PatchPumpValidationIssue(
          code: 'basal.segment_count',
          message: '基础率必须包含 1 到 48 个分段',
          severity: PatchPumpValidationSeverity.blocking,
        ),
      );
      return PatchPumpValidationResult(issues);
    }
    for (var index = 0; index < segments.length; index++) {
      final segment = segments[index];
      final expectedSequence = index + 1;
      if (segment.sequence != expectedSequence) {
        issues.add(
          PatchPumpValidationIssue(
            code: 'basal.sequence',
            message: '基础率第 $expectedSequence 段序号不连续',
            severity: PatchPumpValidationSeverity.blocking,
          ),
        );
      }
      if (segment.startSecond < 0 ||
          segment.endSecond > 86400 ||
          segment.startSecond >= segment.endSecond) {
        issues.add(
          PatchPumpValidationIssue(
            code: 'basal.time_range',
            message: '基础率第 $expectedSequence 段时间范围无效',
            severity: PatchPumpValidationSeverity.blocking,
          ),
        );
      }
      if (index == 0 && segment.startSecond != 0 ||
          index > 0 && segments[index - 1].endSecond != segment.startSecond) {
        issues.add(
          const PatchPumpValidationIssue(
            code: 'basal.coverage_gap',
            message: '基础率时间段必须连续且从 00:00 开始',
            severity: PatchPumpValidationSeverity.blocking,
          ),
        );
      }
      if (segment.rateX100 < 0 || segment.rateX100 > 0xffff) {
        issues.add(
          PatchPumpValidationIssue(
            code: 'basal.rate_invalid',
            message: '基础率第 $expectedSequence 段剂量无效',
            severity: PatchPumpValidationSeverity.blocking,
          ),
        );
      }
    }
    if (segments.last.endSecond != 86400) {
      issues.add(
        const PatchPumpValidationIssue(
          code: 'basal.coverage_end',
          message: '基础率必须覆盖到 24:00',
          severity: PatchPumpValidationSeverity.blocking,
        ),
      );
    }
    if (profile.maxRateX100 > policy.maxBasalRateX100) {
      issues.add(
        const PatchPumpValidationIssue(
          code: 'basal.max_rate_exceeded',
          message: '存在分段超过最大基础率阈值',
          severity: PatchPumpValidationSeverity.warning,
        ),
      );
    }
    if ((profile.dailyUnits * 100).round() > policy.maxDailyBasalX100) {
      issues.add(
        const PatchPumpValidationIssue(
          code: 'basal.daily_total_exceeded',
          message: '基础率日总量超过阈值',
          severity: PatchPumpValidationSeverity.warning,
        ),
      );
    }
    return PatchPumpValidationResult(issues);
  }

  PatchPumpValidationResult validateBolus({
    required PatchPumpBolusRequest request,
    required PatchPumpSafetyPolicy policy,
    required int? reservoirX100,
    bool reservoirUnknown = false,
    required Iterable<PumpBolusRecord> todayRecords,
    required DateTime now,
    bool checkRuntimeLimits = true,
  }) {
    final issues = <PatchPumpValidationIssue>[];
    if (request.doseX100 <= 0 ||
        request.doseX100 > PatchPumpSafetyPolicy.maxBolusTotalX100) {
      issues.add(
        const PatchPumpValidationIssue(
          code: 'bolus.dose_invalid',
          message: '大剂量必须大于 0 且不超过总剂量上限',
          severity: PatchPumpValidationSeverity.blocking,
        ),
      );
    }
    if (request.doseX100 > policy.maxBolusX100) {
      issues.add(
        const PatchPumpValidationIssue(
          code: 'bolus.max_single_exceeded',
          message: '大剂量超过单次安全阈值',
          severity: PatchPumpValidationSeverity.warning,
        ),
      );
    }
    if (!checkRuntimeLimits) {
      return PatchPumpValidationResult(issues);
    }
    if (!reservoirUnknown) {
      if (reservoirX100 == null) {
        issues.add(
          const PatchPumpValidationIssue(
            code: 'bolus.reservoir_unknown',
            message: '尚未读取到剩余药量，不能下发大剂量',
            severity: PatchPumpValidationSeverity.blocking,
          ),
        );
      } else if (request.doseX100 > reservoirX100) {
        issues.add(
          const PatchPumpValidationIssue(
            code: 'bolus.exceeds_reservoir',
            message: '大剂量超过剩余药量，需要调整剂量值',
            severity: PatchPumpValidationSeverity.blocking,
          ),
        );
      }
    }
    final successful = todayRecords
        .where((record) => (record.dose ?? 0) > 0)
        .toList()
      ..sort((left, right) {
        final leftMs = PumpDateUtils.parseRecordEpochMs(left.measureTime);
        final rightMs = PumpDateUtils.parseRecordEpochMs(right.measureTime);
        return rightMs.compareTo(leftMs);
      });
    final todayTotal = successful.fold<int>(
      0,
      (sum, record) => sum + ((record.dose ?? 0) * 100).round(),
    );
    if (todayTotal + request.doseX100 > policy.maxDailyBolusX100) {
      issues.add(
        const PatchPumpValidationIssue(
          code: 'bolus.daily_total_exceeded',
          message: '累计本次后超过大剂量日总量阈值',
          severity: PatchPumpValidationSeverity.warning,
        ),
      );
    }
    if (successful.isNotEmpty) {
      final lastMs =
          PumpDateUtils.parseRecordEpochMs(successful.first.measureTime);
      if (lastMs > 0 &&
          now.difference(DateTime.fromMillisecondsSinceEpoch(lastMs)) <=
              policy.recentBolusWindow) {
        issues.add(
          const PatchPumpValidationIssue(
            code: 'bolus.recent_dose',
            message: '距上次大剂量不超过 1 小时，需要再次确认',
            severity: PatchPumpValidationSeverity.warning,
          ),
        );
      }
    }
    return PatchPumpValidationResult(issues);
  }
}
