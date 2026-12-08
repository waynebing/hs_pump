import 'dart:io';

import 'package:drift/native.dart';
import 'package:ecare_health_flutter/db/bind_device.dart';
import 'package:ecare_health_flutter/db/blood_glucose_record.dart';
import 'package:ecare_health_flutter/db/blood_lipid_record.dart';
import 'package:ecare_health_flutter/db/cgm_data.dart';
import 'package:ecare_health_flutter/db/config.dart';
import 'package:ecare_health_flutter/db/ketone_record.dart';
import 'package:ecare_health_flutter/db/patient_model.dart';
import 'package:ecare_health_flutter/db/patch_pump_wear.dart';
import 'package:ecare_health_flutter/db/pump_data.dart';
import 'package:ecare_health_flutter/db/uric_acid_record.dart';
import 'package:path/path.dart' as p;
import 'package:drift/drift.dart';
import 'package:path_provider/path_provider.dart';

part 'database_manage.g.dart';

GeneratedColumn<Object> _migrationColumn(IntColumn column) {
  return column as GeneratedColumn<Object>;
}

LazyDatabase _openConnection() {
  // the LazyDatabase util lets us find the right location for the file async.
  return LazyDatabase(() async {
    // put the database file, called ecare_health.sqlite here, into the documents folder
    // for your app.
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'ecare_health.sqlite'));
    return NativeDatabase(file);
  });
}

@DriftDatabase(tables: [CgmData,HSPatientModel,Device,PumpStatusInfo,BindDevice,
  PumpBasalRecords,PumpBolusRecords,PumpAlert,KetoneRecord,BloodLipidRecord,
  UricAcidRecord,BloodGlucoseRecord,MeasurePeriodModel,PatchPumpWear])
class DataBaseManage extends _$DataBaseManage {

  DataBaseManage() : super(_openConnection());

  //增加表或者表中的字段 , 需要升级版本号,并且重写 migration
  @override
  int get schemaVersion => 9;

  /// 判断表字段是否已存在（用于幂等补列，避免 duplicate column）。
  Future<bool> _hasColumn(String tableName, String columnName) async {
    final rows = await customSelect('PRAGMA table_info($tableName)').get();
    return rows.any((row) => row.read<String>('name') == columnName);
  }

  /// 列不存在时才 addColumn；已存在则跳过。
  Future<void> _addColumnIfAbsent(
    Migrator m,
    TableInfo<Table, dynamic> table,
    GeneratedColumn column,
  ) async {
    final String tableName = table.actualTableName;
    final String columnName = column.name;
    if (await _hasColumn(tableName, columnName)) {
      print('MigrationStrategy skip existing $tableName.$columnName');
      return;
    }
    print('MigrationStrategy add $tableName.$columnName');
    await m.addColumn(table, column);
  }

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        print('MigrationStrategy onCreate');
        await m.createAll();
      },
      onUpgrade: ((m, from, to) async {
        print('MigrationStrategy from_${from}___to_$to');
        if (from < 2) {
          // The todoEntries.dueDate column was added in version 2.
          print('from < 2');
          await m.createTable(device);
          await m.createTable(pumpStatusInfo);
          await m.createTable(bindDevice);
          await m.createTable(pumpBasalRecords);
          await m.createTable(pumpBolusRecords);
          await m.createTable(pumpAlert);

          await m.addColumn(hSPatientModel, hSPatientModel.mobile);
          await m.addColumn(
            hSPatientModel,
            _migrationColumn(hSPatientModel.cgmStatus),
          );
        }
        if(from < 3) {
          await m.createTable(ketoneRecord);
          await m.createTable(bloodLipidRecord);
          await m.createTable(uricAcidRecord);
          await m.createTable(bloodGlucoseRecord);
          await m.createTable(measurePeriodModel);

          await m.addColumn(hSPatientModel, hSPatientModel.sex);
          await m.addColumn(hSPatientModel, hSPatientModel.idCard);
          await m.addColumn(hSPatientModel, hSPatientModel.identificationCode);
          await m.addColumn(hSPatientModel, hSPatientModel.diabetesType);
          await m.addColumn(hSPatientModel, hSPatientModel.hospitalId);
          await m.addColumn(hSPatientModel, hSPatientModel.hospitalName);

          await m.addColumn(bindDevice, bindDevice.deviceName);
          await m.addColumn(bindDevice, bindDevice.deviceMac);
          await m.addColumn(bindDevice, bindDevice.needUpload);
        }

        if(from < 6) {
          await m.addColumn(hSPatientModel, hSPatientModel.sensorType);
          await m.addColumn(cgmData, cgmData.originalValue);
        }
        if (from < 7) {
          await _addColumnIfAbsent(m, hSPatientModel, hSPatientModel.aiUserId);
          await _addColumnIfAbsent(
            m,
            pumpAlert,
            _migrationColumn(pumpAlert.alarmStatus),
          );

          await m.addColumn(pumpBasalRecords, _migrationColumn(pumpBasalRecords.basalType),);
          await m.addColumn(pumpBasalRecords, pumpBasalRecords.recordIndex);
          await m.addColumn(pumpBolusRecords, _migrationColumn(pumpBolusRecords.bolusType),);
          await m.addColumn(pumpBolusRecords, pumpBolusRecords.measureEndTime);
          await m.addColumn(pumpBolusRecords, pumpBolusRecords.targetDosage);
          await m.addColumn(pumpBolusRecords, pumpBolusRecords.recordIndex);
        }
        // v8：修复 6.1.5(库=6)→6.1.7(库=7) 时跳过的 aiUserId / alarmStatus。
        // 幂等：首次安装就是 7（onCreate 已有列）再升到 8 时不会 duplicate column。
        if (from < 8) {
          await _addColumnIfAbsent(m, hSPatientModel, hSPatientModel.aiUserId);
          await _addColumnIfAbsent(
            m,
            pumpAlert,
            _migrationColumn(pumpAlert.alarmStatus),
          );
        }
        if (from < 9) {
          await m.createTable(patchPumpWear);
        }
      }),
      beforeOpen: (_) async => _createOperationLogSchema(),
    );
  }

  Future<void> _createOperationLogSchema() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS operation_log (
        id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
        action TEXT NOT NULL,
        device_sn TEXT NULL,
        device_type TEXT NULL,
        result TEXT NOT NULL DEFAULT 'success',
        detail TEXT NULL,
        operated_at INTEGER NOT NULL
      )
    ''');
    await customStatement('''
      CREATE INDEX IF NOT EXISTS operation_log_operated_at_idx
      ON operation_log (operated_at DESC)
    ''');
  }
}
