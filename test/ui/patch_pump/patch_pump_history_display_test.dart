import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_history_display.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PatchPumpHistoryDisplay', () {
    test('按日期倒序分组，基础率按速率×时长计剂量', () {
      final groups = PatchPumpHistoryDisplay.fromRecords(
        basalRecords: [
          _basal(
            start: '2026-08-13 06:00:00',
            end: '2026-08-13 11:00:00',
            rate: 0.85,
          ),
          _basal(
            start: '2026-08-13 00:00:00',
            end: '2026-08-13 06:00:00',
            rate: 0.70,
          ),
          _basal(
            start: '2026-08-12 17:00:00',
            end: '2026-08-13 00:00:00',
            rate: 0.80,
          ),
        ],
        bolusRecords: [
          _bolus(time: '2026-08-13 12:18:00', dose: 3.20),
          _bolus(time: '2026-08-13 07:45:00', dose: 2.60),
          _bolus(time: '2026-08-12 18:36:00', dose: 4.00),
          _bolus(time: '2026-08-12 15:20:00', dose: 1.50),
        ],
      );

      expect(groups, hasLength(2));
      expect(groups[0].dateLabel, '2026-08-13');
      expect(groups[1].dateLabel, '2026-08-12');

      expect(groups[0].entries[0].title, '常规大剂量');
      expect(groups[0].entries[0].startLabel, '12:18');
      expect(groups[0].entries[0].endLabel, '12:18');
      expect(groups[0].entries[0].doseLabel, '3.20 U');
      expect(groups[0].entries[1].title, '标准基础率');
      expect(groups[0].entries[1].startLabel, '06:00');
      expect(groups[0].entries[1].endLabel, '11:00');
      expect(groups[0].entries[1].doseLabel, '4.25 U');
      expect(groups[0].entries[2].title, '常规大剂量');
      expect(groups[0].entries[3].title, '标准基础率');
      expect(groups[0].entries[3].startLabel, '00:00');
      expect(groups[0].entries[3].endLabel, '06:00');

      expect(groups[1].entries[0].title, '标准基础率');
      expect(groups[1].entries[0].startLabel, '17:00');
      expect(groups[1].entries[0].endLabel, '24:00');
      expect(groups[1].entries[0].doseLabel, '5.60 U');
      expect(groups[1].entries[1].title, '常规大剂量');
      expect(groups[1].entries[2].title, '常规大剂量');
    });

    test('餐段按时刻归类', () {
      expect(
        PatchPumpHistoryDisplay.bolusMealLabel(DateTime(2026, 8, 13, 7, 45)),
        '早餐',
      );
      expect(
        PatchPumpHistoryDisplay.bolusMealLabel(DateTime(2026, 8, 13, 12, 18)),
        '午餐',
      );
      expect(
        PatchPumpHistoryDisplay.bolusMealLabel(DateTime(2026, 8, 12, 18, 36)),
        '晚餐',
      );
      expect(
        PatchPumpHistoryDisplay.bolusMealLabel(DateTime(2026, 8, 12, 15, 20)),
        '临时',
      );
    });

    test('按协议类型展示大剂量，并按稳定记录键去重', () {
      final square = _bolus(
        time: '2026-08-31 18:40:00',
        end: '2026-08-31 18:50:00',
        dose: 2.48,
        type: 2,
        recordIndex: 'p:1788192000:3',
      );
      final groups = PatchPumpHistoryDisplay.fromRecords(
        basalRecords: const [],
        bolusRecords: [
          _bolus(time: '2026-08-31 18:30:00', dose: 1.43),
          square,
          _bolus(
            time: '2026-08-31 18:40:00',
            end: '2026-08-31 18:50:00',
            dose: 2.48,
            type: 2,
            recordIndex: 'p:1788192000:3',
          ),
        ],
      );

      expect(groups.single.entries, hasLength(2));
      expect(groups.single.entries[0].title, '方波大剂量');
      expect(groups.single.entries[0].startLabel, '18:40');
      expect(groups.single.entries[0].endLabel, '18:50');
      expect(groups.single.entries[0].doseLabel, '2.48 U');
      expect(groups.single.entries[1].title, '常规大剂量');
      expect(groups.single.entries[1].startLabel, '18:30');
      expect(groups.single.entries[1].endLabel, '18:30');
      expect(groups.single.entries[1].doseLabel, '1.43 U');
    });

    test('开始结束相同时仍分别展示开始时间和结束时间', () {
      final groups = PatchPumpHistoryDisplay.fromRecords(
        basalRecords: const [],
        bolusRecords: [
          _bolus(
            time: '2026-08-31 18:50:00',
            end: '2026-08-31 18:50:00',
            dose: 2.48,
            type: 2,
          ),
        ],
      );

      expect(groups.single.entries.single.startLabel, '18:50');
      expect(groups.single.entries.single.endLabel, '18:50');
    });
  });
}

PumpBasalRecord _basal({
  required String start,
  required String end,
  required double rate,
}) {
  return PumpBasalRecord(
    pumpSN: 'HS26080000729',
    startTime: start,
    endTime: end,
    baseRate: rate,
    basalType: 1,
    recordIndex: start,
    needUpload: false,
  );
}

PumpBolusRecord _bolus({
  required String time,
  required double dose,
  String? end,
  int type = 1,
  String? recordIndex,
}) {
  return PumpBolusRecord(
    pumpSN: 'HS26080000729',
    measureTime: time,
    dose: dose,
    measureEndTime: end,
    targetDosage: dose,
    bolusType: type,
    recordIndex: recordIndex ?? time,
    needUpload: false,
  );
}
