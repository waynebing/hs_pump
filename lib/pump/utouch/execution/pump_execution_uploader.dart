import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/save_pump_execution_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/utouch/compose/pump_basal_segment_record_persist.dart';
import 'package:ecare_health_flutter/pump/utouch/execution/pump_execution_record_builder.dart';
import 'package:ecare_health_flutter/pump/common/storage/pump_bind_time_helper.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';

/// 联影泵基础率/大剂量 HTTP 上传（对齐 cgm_dev MQTT BASAL_RATE_RECORD / BOLUS_RECORD）。
abstract final class PumpExecutionUploader {
  static const String _tag = 'PumpExecutionUploader';

  static Future<void> uploadPendingForPump(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return;
    }

    final pendingBasal =
        await DBUtil().getPumpBasal(pumpSn, needUpload: true);
    final pendingBolus =
        await DBUtil().getPumpBolus(pumpSn, needUpload: true);
    if (pendingBasal.isEmpty && pendingBolus.isEmpty) {
      return;
    }

    final uploadBasal = PumpExecutionRecordBuilder.coalesceBasalSegmentsForUpload(
      pendingBasal.map(_basalSegmentFromRow).toList(),
    );

    final patient = await DBUtil().getSinglePatient();
    final patientId = patient?.patientId;
    final bindMs = await PumpBindTimeHelper.resolveBindTimeMs(pumpSn);
    final entity = SavePumpExecutionEntity()
      ..pumpSn = pumpSn
      ..patientId = patientId != null && patientId > 0 ? '$patientId' : null
      ..baseStartTime = PumpExecutionRecordBuilder.resolveBaseStartTime(
        basalStartTimes: uploadBasal.map((e) => e.startTime),
        bindTimeMs: bindMs,
      )
      ..pumpBasal = uploadBasal.map(_basalItemFromSegment).toList()
      ..pumpBolus = pendingBolus.map(_bolusItemFromRow).toList();

    final ok = await HttpRequestManager().savePumpExecution(entity);
    if (!ok) {
      return;
    }

    for (final row in pendingBasal) {
      if (row.id != null) {
        await DBUtil().updatePumpBasalNeedUpload(row.id!, false);
      }
    }
    for (final row in pendingBolus) {
      if (row.id != null) {
        await DBUtil().updatePumpBolusNeedUpload(row.id!, false);
      }
    }
    LogUtil().logI(
      tag: _tag,
      msg: 'uploaded execution sn=$pumpSn basal=${uploadBasal.length} '
          'bolus=${pendingBolus.length} '
          'baseStartTime=${entity.baseStartTime}',
    );
  }

  static BasalUploadSegment _basalSegmentFromRow(PumpBasalRecord row) {
    return BasalUploadSegment(
      startTime: row.startTime,
      endTime: row.endTime,
      basalType: row.basalType,
      baseRate: row.baseRate == null
          ? null
          : double.parse(InsulinDosageFormat.forStorage(row.baseRate!)),
      recordIndex: row.recordIndex,
    );
  }

  static SavePumpBasalItem _basalItemFromSegment(BasalUploadSegment segment) {
    return SavePumpBasalItem()
      ..startTime = segment.startTime
      ..endTime = segment.endTime
      ..basalType = segment.basalType
      ..baseRate = segment.baseRate
      ..recordIndex = PumpBasalSegmentRecordPersist.isUploadableRecordIndex(
            segment.recordIndex,
          )
          ? segment.recordIndex
          : null;
  }

  static SavePumpBolusItem _bolusItemFromRow(PumpBolusRecord row) {
    final item = SavePumpBolusItem()
      ..measureTime = row.measureTime
      ..bolusType = row.bolusType
      ..recordIndex = row.recordIndex.isEmpty ? null : row.recordIndex;
    if (row.dose != null) {
      item.dose = double.parse(InsulinDosageFormat.forStorage(row.dose!));
    }
    if ((row.measureEndTime ?? '').isNotEmpty) {
      item.measureEndTime = row.measureEndTime;
    }
    if (row.targetDosage != null) {
      item.targetDosage =
          double.parse(InsulinDosageFormat.forStorage(row.targetDosage!));
    }
    return item;
  }
}
