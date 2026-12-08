import 'package:ecare_health_flutter/entity/pump_data_by_date_entity.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';
import 'package:intl/intl.dart';

/// 胰岛素记录列表展示文案。
abstract final class UtouchInsulinRecordDisplay {
  /// 记录列表展示排序（基础率合并逻辑暂时关闭）。
  static List<PumpDataByDateRecord> mergeForDisplay(
    List<PumpDataByDateRecord> records,
  ) {
    final display = List<PumpDataByDateRecord>.from(records);
    display.sort(
      (a, b) => _displaySortEpochMs(b).compareTo(_displaySortEpochMs(a)),
    );
    return display;
  }

  static int _displaySortEpochMs(PumpDataByDateRecord record) {
    if (record.execType == 1) {
      final endMs = PumpDateUtils.parseRecordEpochMs(record.endTime);
      if (endMs > 0) {
        return endMs;
      }
      return PumpDateUtils.parseRecordEpochMs(record.startTime);
    }
    final displayTime = _bolusDisplayTime(record);
    final ms = PumpDateUtils.parseRecordEpochMs(displayTime);
    if (ms > 0) {
      return ms;
    }
    return PumpDateUtils.parseRecordEpochMs(record.startTime);
  }

  static String? _bolusDisplayTime(PumpDataByDateRecord record) {
    return PumpDateUtils.bolusDisplayTime(
      measureTime: record.measureTime,
      measureEndTime: record.measureEndTime,
      endTime: record.endTime,
    );
  }

  static String typeLabel(PumpDataByDateRecord record) {
    final isTemp = record.execMethod == 2;
    if (record.execType == 1) {
      return isTemp ? '临时基础率' : '标准基础率';
    }
    if (record.execType == 2) {
      return isTemp ? '大剂量' : '大剂量';
    }
    return '--';
  }

  static String timePeriodLabel(PumpDataByDateRecord record) {
    if (record.execType == 2) {
      return _bolusMealPeriodLabel(record.measurePeriod);
    }
    final start = _formatClock(record.startTime);
    final end = _formatClock(record.endTime);
    if (start.isNotEmpty && end.isNotEmpty) {
      return '$start - $end';
    }
    return start.isNotEmpty ? start : end;
  }

  static String _bolusMealPeriodLabel(String? measurePeriod) {
    final code = measurePeriod?.trim().toUpperCase();
    if (code == null || code.isEmpty) {
      return '--';
    }
    return switch (code) {
      'ZC' => '早餐',
      'WUC' => '午餐',
      'WAC' => '晚餐',
      'SHJ' => '临时',
      _ => measurePeriod!.trim(),
    };
  }

  static String execTimeLabel(PumpDataByDateRecord record) {
    if (record.execType == 1) {
      final end = _formatClock(record.endTime);
      if (end.isNotEmpty) {
        return end;
      }
      return _formatClock(record.startTime);
    }
    return _formatClock(_bolusDisplayTime(record));
  }

  static String doseLabel(PumpDataByDateRecord record) {
    final dose = record.dose;
    if (dose == null) {
      return '--';
    }
    if (record.execType == 1) {
      return InsulinDosageFormat.forDoseDisplay(dose);
    }
    return InsulinDosageFormat.forBolusDisplay('$dose');
  }

  static String dailyTotalLabel(double? total) {
    if (total == null) {
      return '--';
    }
    return InsulinDosageFormat.forDoseDisplay(total);
  }

  static String _formatClock(String? dateTime) {
    if (dateTime == null || dateTime.trim().isEmpty) {
      return '';
    }
    final ms = PumpDateUtils.parseRecordEpochMs(dateTime);
    if (ms <= 0) {
      return '';
    }
    return DateFormat('HH:mm').format(DateTime.fromMillisecondsSinceEpoch(ms));
  }
}
