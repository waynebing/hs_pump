import 'package:drift/drift.dart' as drift;

import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

import '../alarm/pump_alarm_uploader.dart';
import '../model/pump_parser_support_models.dart';
import '../protocol/pump_protocol_util.dart';
import '../storage/pump_alarm_status_store.dart';
import '../storage/pump_display_status.dart';

/// 0x0206 当前报警：对比四通道分级变化 → 落库 → HTTP 上传。
/// 输注暂停由 0x0303 单独处理，见 [PumpDisplayStatus]。
abstract final class PumpAlarmCoordinator {
  static const String _tag = 'PumpAlarmCoordinator';

  static Future<void> onAlarmStatusReceived({
    required String pumpSn,
    required String pumpMac,
    required PumpAlarmStatus status,
  }) async {
    if (pumpSn.isEmpty || status.instantAlarmCode >= 0) {
      return;
    }
    for (var channel = 0;
        channel < PumpProtocolUtil.alarmChannelCount;
        channel++) {
      final newLevel = PumpProtocolUtil.alarmLevelForChannel(status, channel);
      final oldLevel = await PumpAlarmStatusStore.getLevel(pumpSn, channel);
      if (oldLevel < 0) {
        await PumpAlarmStatusStore.setLevel(pumpSn, channel, newLevel);
        if (newLevel > 0) {
          await _reportChannelChange(
            pumpSn: pumpSn,
            pumpMac: pumpMac,
            channel: channel,
            newLevel: newLevel,
            oldLevel: oldLevel,
          );
        }
        continue;
      }
      if (newLevel == oldLevel) {
        continue;
      }
      await PumpAlarmStatusStore.setLevel(pumpSn, channel, newLevel);
      await _reportChannelChange(
        pumpSn: pumpSn,
        pumpMac: pumpMac,
        channel: channel,
        newLevel: newLevel,
        oldLevel: oldLevel,
      );
    }
    await PumpDisplayStatus.applyForPump(pumpSn);
    await PumpAlarmUploader.uploadPendingForPump(pumpSn);
  }

  /// §5.4 泵主动推送的单字节即时报警。
  static Future<void> onInstantAlarmReceived({
    required String pumpSn,
    required String pumpMac,
    required int alarmCode,
  }) async {
    if (pumpSn.isEmpty || alarmCode <= 0) {
      return;
    }
    LogUtil().logI(
      tag: _tag,
      msg: 'instant alarm sn=$pumpSn code=$alarmCode '
          '${PumpProtocolUtil.alarmCodeLabel(alarmCode)}',
    );
    final mapping =
        PumpProtocolUtil.channelLevelFromInstantAlarmCode(alarmCode);
    if (mapping != null) {
      final channel = mapping[0];
      final level = mapping[1];
      final oldLevel = await PumpAlarmStatusStore.getLevel(pumpSn, channel);
      if (oldLevel != level) {
        await PumpAlarmStatusStore.setLevel(pumpSn, channel, level);
      }
    }
    await _saveAndUpload(
      pumpSn: pumpSn,
      pumpMac: pumpMac,
      alarmType: alarmCode,
      alarmActive: true,
    );
    await PumpDisplayStatus.applyForPump(pumpSn);
    await PumpAlarmUploader.uploadPendingForPump(pumpSn);
  }

  static Future<void> _reportChannelChange({
    required String pumpSn,
    required String pumpMac,
    required int channel,
    required int newLevel,
    required int oldLevel,
  }) async {
    final levelForType = newLevel > 0 ? newLevel : oldLevel;
    final alarmType =
        PumpProtocolUtil.mapAlarmStatusLevelToProtocolCode(channel, levelForType);
    if (alarmType <= 0) {
      return;
    }
    LogUtil().logI(
      tag: _tag,
      msg: '0x0206 channel=${PumpProtocolUtil.alarmChannelLabel(channel)} '
          '$oldLevel -> $newLevel http type=$alarmType',
    );
    await _saveAndUpload(
      pumpSn: pumpSn,
      pumpMac: pumpMac,
      alarmType: alarmType,
      alarmActive: newLevel > 0,
    );
  }

  static Future<void> _saveAndUpload({
    required String pumpSn,
    required String pumpMac,
    required int alarmType,
    required bool alarmActive,
  }) async {
    final alarmTime = MyDateUtil.formatyDateMdHmss(DateTime.now());
    await DBUtil().insertPumpAlert(
      PumpAlertCompanion.insert(
        pumpSN: pumpSn,
        alertTime: alarmTime,
        alertType: alarmType,
        alarmStatus: drift.Value(alarmActive ? 1 : 0),
        needUpload: const drift.Value(true),
      ),
    );
    final uploaded = await PumpAlarmUploader.upload(
      pumpSn: pumpSn,
      protocolAlarmType: alarmType,
      alarmStatus: alarmActive ? 1 : 0,
      alertTime: alarmTime,
    );
    if (uploaded) {
      final pending = await DBUtil().getPumpAlert(pumpSn, needUpload: true);
      for (final row in pending) {
        if (row.alertType == alarmType &&
            row.alertTime == alarmTime &&
            row.alarmStatus == (alarmActive ? 1 : 0) &&
            row.id != null) {
          await DBUtil().updatePumpAlertNeedUpload(row.id!, false);
          break;
        }
      }
    }
  }
}
