import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PatchPumpActiveBolus', () {
    test('常规大剂量在开始后1分钟内视为输注中', () {
      final started = DateTime(2026, 9, 4, 12, 0, 0);
      final bolus = PatchPumpActiveBolus(
        mode: PatchPumpBolusMode.regular,
        doseX100: 500,
        durationMin: 0,
        startedAt: started,
      );
      expect(bolus.isExtended, isFalse);
      expect(bolus.isActiveAt(started), isTrue);
      expect(bolus.isActiveAt(started.add(const Duration(seconds: 59))), isTrue);
      expect(bolus.isActiveAt(started.add(const Duration(minutes: 1))), isFalse);
    });

    test('方波大剂量按时长窗口判断输注中', () {
      final started = DateTime(2026, 9, 4, 12, 0, 0);
      final bolus = PatchPumpActiveBolus(
        mode: PatchPumpBolusMode.square,
        doseX100: 800,
        durationMin: 30,
        startedAt: started,
      );
      expect(bolus.isExtended, isTrue);
      expect(bolus.isActiveAt(started.add(const Duration(minutes: 10))), isTrue);
      expect(bolus.isActiveAt(started.add(const Duration(minutes: 30))), isFalse);
    });
  });
}
