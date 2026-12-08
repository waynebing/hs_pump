import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';
import 'package:intl/intl.dart';

/// 贴敷泵「历史数据」列表：按日分组的输注记录。
class PatchPumpHistoryDayGroup {
  const PatchPumpHistoryDayGroup({
    required this.dateLabel,
    required this.totalDose,
    required this.entries,
  });

  final String dateLabel;
  final double totalDose;
  final List<PatchPumpHistoryEntry> entries;

  String get totalDoseLabel =>
      '${InsulinDosageFormat.forMetricDisplay(totalDose, fractionDigits: 2)} U';
}

class PatchPumpHistoryEntry {
  const PatchPumpHistoryEntry({
    required this.isBasal,
    required this.start,
    required this.end,
    required this.doseUnits,
    this.tempBasal = false,
    this.bolusType = 1,
  });

  final bool isBasal;
  final DateTime start;
  final DateTime end;
  final double doseUnits;
  final bool tempBasal;
  /// 1：常规，2：方波，3：双波。
  final int bolusType;

  DateTime get sortTime => end.isAfter(start) ? end : start;

  String get title {
    if (isBasal) {
      return tempBasal ? '临时基础率' : '标准基础率';
    }
    return switch (bolusType) {
      2 => '方波大剂量',
      3 => '双波大剂量',
      _ => '常规大剂量',
    };
  }

  String get startLabel => PatchPumpHistoryDisplay.clock(start);

  String get endLabel =>
      PatchPumpHistoryDisplay.clock(end, rangeStart: start);

  String get doseLabel =>
      '${InsulinDosageFormat.forMetricDisplay(doseUnits, fractionDigits: 2)} U';
}

/// 贴敷泵历史数据展示规则（对照原型卡片列表）。
abstract final class PatchPumpHistoryDisplay {
  static final DateFormat _dateFmt = DateFormat('yyyy-MM-dd');
  static final DateFormat _clockFmt = DateFormat('HH:mm');

  static List<PatchPumpHistoryDayGroup> fromRecords({
    required List<PumpBasalRecord> basalRecords,
    required List<PumpBolusRecord> bolusRecords,
  }) {
    final uniqueBasal = _distinctBasal(basalRecords);
    final uniqueBolus = _distinctBolus(bolusRecords);
    final entries = <PatchPumpHistoryEntry>[
      ...uniqueBasal.map(_fromBasal).whereType<PatchPumpHistoryEntry>(),
      ...uniqueBolus.map(_fromBolus).whereType<PatchPumpHistoryEntry>(),
    ];
    return group(entries);
  }

  static List<PatchPumpHistoryDayGroup> group(
    List<PatchPumpHistoryEntry> entries,
  ) {
    final byDate = <String, List<PatchPumpHistoryEntry>>{};
    for (final entry in entries) {
      final date = _dateFmt.format(entry.start);
      (byDate[date] ??= <PatchPumpHistoryEntry>[]).add(entry);
    }
    final dates = byDate.keys.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final date in dates)
        PatchPumpHistoryDayGroup(
          dateLabel: date,
          totalDose: byDate[date]!.fold<double>(
            0,
            (sum, item) => sum + item.doseUnits,
          ),
          entries: List<PatchPumpHistoryEntry>.from(byDate[date]!)
            ..sort((a, b) => b.sortTime.compareTo(a.sortTime)),
        ),
    ];
  }

  static String clock(DateTime time, {DateTime? rangeStart}) {
    if (rangeStart != null &&
        time.hour == 0 &&
        time.minute == 0 &&
        time.isAfter(rangeStart)) {
      return '24:00';
    }
    return _clockFmt.format(time);
  }

  /// 按注射时刻归入餐段；与原型 07:45 早餐 / 12:18 午餐 / 18:36 晚餐 / 15:20 临时一致。
  static String bolusMealLabel(DateTime time) {
    final minutes = time.hour * 60 + time.minute;
    if (minutes >= 5 * 60 && minutes < 10 * 60) {
      return '早餐';
    }
    if (minutes >= 11 * 60 && minutes < 14 * 60) {
      return '午餐';
    }
    if (minutes >= 17 * 60 && minutes < 21 * 60) {
      return '晚餐';
    }
    return '临时';
  }

  static PatchPumpHistoryEntry? _fromBasal(PumpBasalRecord record) {
    final start = _parse(record.startTime);
    final end = _parse(record.endTime);
    if (start == null || end == null || !end.isAfter(start)) {
      return null;
    }
    final hours = end.difference(start).inMilliseconds / 3600000.0;
    final dose = (record.baseRate ?? 0) * hours;
    return PatchPumpHistoryEntry(
      isBasal: true,
      start: start,
      end: end,
      doseUnits: dose,
      tempBasal: record.basalType == 2,
    );
  }

  static PatchPumpHistoryEntry? _fromBolus(PumpBolusRecord record) {
    final measure = _parse(record.measureTime);
    if (measure == null) {
      return null;
    }
    final end = _parse(record.measureEndTime) ?? measure;
    final start = end.isAfter(measure) ? measure : end;
    final displayEnd = end.isAfter(measure) ? end : measure;
    return PatchPumpHistoryEntry(
      isBasal: false,
      start: start,
      end: displayEnd,
      doseUnits: record.dose ?? 0,
      bolusType: record.bolusType,
    );
  }

  static List<PumpBasalRecord> _distinctBasal(List<PumpBasalRecord> records) {
    final byKey = <String, PumpBasalRecord>{};
    for (final record in records) {
      final key = record.recordIndex.isNotEmpty
          ? 'index:${record.recordIndex}'
          : '${record.startTime}|${record.endTime}|${record.basalType}|${record.baseRate}';
      byKey[key] = record;
    }
    return byKey.values.toList(growable: false);
  }

  static List<PumpBolusRecord> _distinctBolus(List<PumpBolusRecord> records) {
    final byKey = <String, PumpBolusRecord>{};
    for (final record in records) {
      final key = record.recordIndex.isNotEmpty
          ? 'index:${record.recordIndex}'
          : '${record.measureTime}|${record.measureEndTime}|${record.bolusType}|${record.dose}';
      byKey[key] = record;
    }
    return byKey.values.toList(growable: false);
  }

  static DateTime? _parse(String? text) {
    final ms = PumpDateUtils.parseRecordEpochMs(text);
    if (ms <= 0) {
      return null;
    }
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }
}
