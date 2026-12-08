import 'package:ecare_health_flutter/pump/patch/application/patch_pump_safety_validator.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const validator = PatchPumpSafetyValidator();
  const policy = PatchPumpSafetyPolicy(
    maxBasalRateX100: 200,
    maxDailyBasalX100: 6000,
    maxBolusX100: 1000,
    maxDailyBolusX100: 6000,
  );

  PatchPumpBolusRequest request(int doseX100) => PatchPumpBolusRequest(
        doseX100: doseX100,
        mode: PatchPumpBolusMode.regular,
      );

  group('大剂量阈值', () {
    test('保存时超过安全参数大剂量阈值会给出警告，且不检查剩余药量', () {
      final result = validator.validateBolus(
        request: request(1500),
        policy: policy,
        reservoirX100: null,
        todayRecords: const [],
        now: DateTime(2026, 9, 2, 12),
        checkRuntimeLimits: false,
      );

      expect(result.hasBlockers, isFalse);
      expect(
        result.warnings.map((issue) => issue.code),
        ['bolus.max_single_exceeded'],
      );
    });

    test('未超过阈值保存时不产生大剂量阈值警告', () {
      final result = validator.validateBolus(
        request: request(1000),
        policy: policy,
        reservoirX100: null,
        todayRecords: const [],
        now: DateTime(2026, 9, 2, 12),
        checkRuntimeLimits: false,
      );

      expect(result.issues, isEmpty);
    });

    test('下发时超过阈值同样给出警告', () {
      final result = validator.validateBolus(
        request: request(1500),
        policy: policy,
        reservoirX100: 5000,
        todayRecords: const [],
        now: DateTime(2026, 9, 2, 12),
      );

      expect(result.hasBlockers, isFalse);
      expect(
        result.warnings.map((issue) => issue.code),
        contains('bolus.max_single_exceeded'),
      );
    });

    test('尚未读取到药量时阻止下发', () {
      final result = validator.validateBolus(
        request: request(100),
        policy: policy,
        reservoirX100: null,
        todayRecords: const [],
        now: DateTime(2026, 9, 2, 12),
      );
      expect(
        result.issues.map((issue) => issue.code),
        contains('bolus.reservoir_unknown'),
      );
    });

    test('>50U 未知标志不按具体数字拦截大剂量', () {
      final result = validator.validateBolus(
        request: request(1000),
        policy: policy,
        reservoirX100: null,
        reservoirUnknown: true,
        todayRecords: const [],
        now: DateTime(2026, 9, 2, 12),
      );
      expect(result.hasBlockers, isFalse);
      expect(
        result.issues.map((issue) => issue.code),
        isNot(contains('bolus.reservoir_unknown')),
      );
    });

    test('确定药量小于剂量时拦截', () {
      final result = validator.validateBolus(
        request: request(300),
        policy: policy,
        reservoirX100: 200,
        todayRecords: const [],
        now: DateTime(2026, 9, 2, 12),
      );
      expect(
        result.issues.map((issue) => issue.code),
        contains('bolus.exceeds_reservoir'),
      );
    });
  });
}
