import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/save_pump_alert_info_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/utouch/protocol/pump_protocol_util.dart';

/// 联影泵报警 HTTP 上传（对齐 cgm_dev MQTT PUMP_ALARM，走 savePumpAlertInfo）。
abstract final class PumpAlarmUploader {
  static const String _tag = 'PumpAlarmUploader';

  static Future<bool> upload({
    required String pumpSn,
    required int protocolAlarmType,
    required int alarmStatus,
    String? alertTime,
    String recordIndex = '',
  }) async {
    final item = _buildItem(
      pumpSn: pumpSn,
      protocolAlarmType: protocolAlarmType,
      alarmStatus: alarmStatus,
      alertTime: alertTime,
      recordIndex: recordIndex,
    );
    if (item == null) {
      return false;
    }
    return HttpRequestManager().savePumpAlertInfo([item]);
  }

  static Future<void> uploadPendingForPump(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return;
    }
    final pending = await DBUtil().getPumpAlert(pumpSn, needUpload: true);
    if (pending.isEmpty) {
      return;
    }

    final items = <SavePumpAlertInfoEntity>[];
    final rows = <PumpAlertData>[];
    for (final row in pending) {
      final item = _buildItem(
        pumpSn: row.pumpSN,
        protocolAlarmType: row.alertType,
        alarmStatus: row.alarmStatus,
        alertTime: row.alertTime,
      );
      if (item != null) {
        items.add(item);
        rows.add(row);
      }
    }
    if (items.isEmpty) {
      return;
    }

    final ok = await HttpRequestManager().savePumpAlertInfo(items);
    if (!ok) {
      return;
    }
    for (final row in rows) {
      if (row.id != null) {
        await DBUtil().updatePumpAlertNeedUpload(row.id!, false);
      }
    }
    LogUtil().logI(
      tag: _tag,
      msg: 'uploaded pending alerts sn=$pumpSn count=${items.length}',
    );
  }

  static SavePumpAlertInfoEntity? _buildItem({
    required String pumpSn,
    required int protocolAlarmType,
    required int alarmStatus,
    String? alertTime,
    String recordIndex = '',
  }) {
    if (pumpSn.isEmpty || protocolAlarmType <= 0) {
      return null;
    }
    final httpAlertType =
        PumpProtocolUtil.mapProtocolAlarmCodeToHttpAlertType(protocolAlarmType);
    if (httpAlertType <= 0) {
      LogUtil().logW(
        tag: _tag,
        msg: 'skip alert upload: unknown protocol type=$protocolAlarmType',
      );
      return null;
    }
    return SavePumpAlertInfoEntity()
      ..pumpSn = pumpSn
      ..alertTime = alertTime ?? MyDateUtil.formatyDateMdHmss(DateTime.now())
      ..alertType = httpAlertType
      ..alarmStatus = alarmStatus
      ..recordIndex = recordIndex;
  }
}
