import 'package:drift/drift.dart' as drift;

import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_record_field_mapper.dart';

/// 泵记录 Drift 落库 CRUD（联影泵 + 贴敷泵共用，无协议编排逻辑）。
class PumpRecordRepository {
  static const String _tag = 'PumpRecordRepo';

  PumpRecordRepository._();

  static final PumpRecordRepository instance = PumpRecordRepository._();

  Future<void> saveBasalRecords(
    Map<String, dynamic> event, {
    bool needUpload = true,
  }) async {
    final sn = '${event['pumpSN'] ?? ''}';
    final records = event['records'];
    if (sn.isEmpty || records is! List) return;

    final companions = <PumpBasalRecordsCompanion>[];
    for (final raw in records) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final startTime = '${map['startTime'] ?? ''}';
      final endTime = '${map['endTime'] ?? ''}';
      if (startTime.isEmpty || endTime.isEmpty) continue;

      final basalType = map['basalType'] is int
          ? map['basalType'] as int
          : PumpRecordFieldMapper.mapBasalType('${map['recordType'] ?? ''}');
      final baseRate = InsulinDosageFormat.toStorageDouble(map['baseRate']);
      if (baseRate == null) continue;

      final duplicate = await DBUtil().findMatchingBasal(
        sn,
        startTime,
        endTime,
        basalType,
        baseRate,
      );
      if (duplicate != null) continue;

      companions.add(
        PumpBasalRecordsCompanion.insert(
          pumpSN: sn,
          startTime: startTime,
          endTime: endTime,
          baseRate: drift.Value(baseRate),
          basalType: drift.Value(basalType),
          recordIndex: drift.Value('${map['recordIndex'] ?? ''}'),
          needUpload: drift.Value(needUpload),
        ),
      );
    }

    if (companions.isNotEmpty) {
      await DBUtil().insertPumpBasal(companions);
      LogUtil().logI(tag: _tag, msg: 'saved basal ${companions.length}');
    }
  }

  Future<void> saveBolusRecords(
    Map<String, dynamic> event, {
    bool needUpload = true,
  }) async {
    final sn = '${event['pumpSN'] ?? ''}';
    final records = event['records'];
    if (sn.isEmpty || records is! List) return;

    final companions = <PumpBolusRecordsCompanion>[];
    final pendingKeys = <String>{};
    for (final raw in records) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);

      final bolusType = map['bolusType'] is int
          ? map['bolusType'] as int
          : PumpRecordFieldMapper.mapBolusType(
              map['recordType'] is int ? map['recordType'] as int : 0,
            );

      final measureTime = '${map['measureTime'] ?? ''}';
      if (measureTime.isEmpty) continue;
      final recordIndex = '${map['recordIndex'] ?? ''}';
      final dose = InsulinDosageFormat.toStorageDouble(map['dose']);
      final measureEndTime = (map['measureEndTime'] ?? '').toString().isEmpty
          ? null
          : '${map['measureEndTime']}';
      final targetDosage = InsulinDosageFormat.toStorageDouble(
        map['targetDosage'],
      );
      final duplicate = await DBUtil().findMatchingBolus(
        sn,
        recordIndex: recordIndex,
        measureTime: measureTime,
        bolusType: bolusType,
        dose: dose,
      );
      final pendingKey = recordIndex.isNotEmpty
          ? 'index:$recordIndex'
          : '$measureTime|$bolusType|$dose';
      if (duplicate != null) {
        await DBUtil().updatePumpBolusRecord(
          duplicate,
          measureTime: measureTime,
          measureEndTime: measureEndTime,
          dose: dose,
          targetDosage: targetDosage,
          bolusType: bolusType,
          recordIndex: recordIndex,
          needUpload: needUpload,
        );
        continue;
      }
      if (!pendingKeys.add(pendingKey)) continue;

      companions.add(
        PumpBolusRecordsCompanion.insert(
          pumpSN: sn,
          measureTime: measureTime,
          dose: drift.Value(dose),
          measureEndTime: drift.Value(measureEndTime),
          targetDosage: drift.Value(targetDosage),
          bolusType: drift.Value(bolusType),
          recordIndex: drift.Value(recordIndex),
          needUpload: drift.Value(needUpload),
        ),
      );
    }

    if (companions.isNotEmpty) {
      await DBUtil().insertPumpBolus(companions);
      LogUtil().logI(tag: _tag, msg: 'saved bolus ${companions.length}');
    }
  }

  Future<void> saveAlertRecords({
    required String pumpSn,
    required List<Map<String, dynamic>> records,
    bool needUpload = true,
  }) async {
    if (pumpSn.isEmpty || records.isEmpty) return;
    for (final raw in records) {
      final map = Map<String, dynamic>.from(raw);
      final alertType = map['alertType'] is int
          ? map['alertType'] as int
          : int.tryParse('${map['alertType']}') ?? 0;
      if (alertType <= 0) continue;
      await DBUtil().insertPumpAlert(
        PumpAlertCompanion.insert(
          pumpSN: pumpSn,
          alertTime: '${map['alertTime'] ?? ''}',
          alertType: alertType,
          alarmStatus: drift.Value(map['alarmStatus'] as int? ?? 1),
          needUpload: drift.Value(needUpload),
        ),
      );
    }
    LogUtil().logI(tag: _tag, msg: 'saved alert ${records.length}');
  }
}
