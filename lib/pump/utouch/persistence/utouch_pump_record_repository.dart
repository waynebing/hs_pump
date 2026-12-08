import 'package:drift/drift.dart' as drift;

import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/common/persistence/pump_record_repository.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/pump/utouch/compose/pump_basal_record_persist.dart';
import 'package:ecare_health_flutter/pump/utouch/storage/pump_display_status.dart';
import 'package:ecare_health_flutter/pump/utouch/storage/pump_runtime_pause_store.dart';

/// 联影泵 BLE 事件落库编排（状态同步、基础率合成落库等）。
class UtouchPumpRecordRepository {
  static const String _tag = 'UtouchPumpRecordRepo';

  UtouchPumpRecordRepository._();

  static final UtouchPumpRecordRepository instance = UtouchPumpRecordRepository._();

  final PumpRecordRepository _records = PumpRecordRepository.instance;

  Future<void> saveBasicStatus(Map<String, dynamic> event) async {
    final sn = '${event['pumpSN'] ?? ''}';
    if (sn.isEmpty) return;

    final existing = await DBUtil().getPumpBaseInfo(sn);
    await DBUtil().insertPumpBaseInfo(
      PumpStatusInfoCompanion.insert(
        pumpSN: sn,
        pumpBattery: drift.Value(_toDouble(event['battery'])),
        pumpTime:
            '${event['pumpTime'] ?? MyDateUtil.formatyDateMdHmss(DateTime.now())}',
        pumpRemainingDosage: drift.Value(
          InsulinDosageFormat.toRemainingStorageDouble(event['remainingDosage']),
        ),
        pumpStatus: drift.Value(existing?.pumpStatus ?? PumpState.NORMAL),
        pumpTotalDosage: drift.Value(
          InsulinDosageFormat.toRemainingStorageDouble(event['totalDosage']),
        ),
      ),
    );
  }

  /// 0x0303 输注状态：暂停/恢复，与 0x0206 报警分离。
  Future<void> saveDeliveryStatus(Map<String, dynamic> event) async {
    final sn = '${event['pumpSN'] ?? ''}';
    if (sn.isEmpty) return;

    final paused = event['paused'] == true;
    final existing = await DBUtil().getPumpBaseInfo(sn);
    if (existing == null) return;

    if (paused) {
      await PumpRuntimePauseStore.savePaused(
        sn,
        DateTime.now().millisecondsSinceEpoch,
      );
    } else {
      await PumpRuntimePauseStore.clearPaused(sn);
    }
    await PumpDisplayStatus.applyForPump(sn);
  }

  Future<void> saveBasalRecords(
    Map<String, dynamic> event, {
    bool needUpload = true,
  }) async {
    final sn = '${event['pumpSN'] ?? ''}';
    final records = event['records'];
    if (sn.isEmpty || records is! List) return;

    final parsed = <Map<String, dynamic>>[];
    for (final raw in records) {
      if (raw is! Map) continue;
      parsed.add(Map<String, dynamic>.from(raw));
    }
    if (parsed.isEmpty) return;

    final composeFromMs = event['composeFromMs'];
    final saved = await PumpBasalRecordPersist.persistRecords(
      pumpSn: sn,
      records: parsed,
      replaceFromCompose: event['replaceFromCompose'] == true,
      composeFromMs: composeFromMs is num ? composeFromMs.toInt() : 0,
      needUpload: needUpload,
    );
    if (saved > 0) {
      LogUtil().logI(tag: _tag, msg: 'saved basal $saved');
    }
  }

  Future<void> saveBolusRecords(
    Map<String, dynamic> event, {
    bool needUpload = true,
  }) {
    return _records.saveBolusRecords(event, needUpload: needUpload);
  }

  Future<void> saveAlertRecords({
    required String pumpSn,
    required List<Map<String, dynamic>> records,
    bool needUpload = true,
  }) {
    return _records.saveAlertRecords(
      pumpSn: pumpSn,
      records: records,
      needUpload: needUpload,
    );
  }

  Future<void> handlePumpEvent(Map<String, dynamic> event) async {
    final type = '${event['type'] ?? ''}';
    switch (type) {
      case 'basicStatus':
        await saveBasicStatus(event);
        break;
      case 'deliveryStatus':
        await saveDeliveryStatus(event);
        break;
      case 'basalRecords':
        await saveBasalRecords(event);
        break;
      case 'bolusRecords':
        await saveBolusRecords(event);
        break;
      default:
        break;
    }
  }

  double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse('$v');
  }
}
