import 'package:drift/drift.dart' as drift;

import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

import '../protocol/pump_protocol_util.dart';
import '../storage/pump_alarm_status_store.dart';
import '../storage/pump_runtime_pause_store.dart';

/// 合并 0x0206 报警态与 0x0303 输注态，写入 pumpBaseInfo.pumpStatus。
abstract final class PumpDisplayStatus {
  static Future<void> applyForPump(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return;
    }
    final existing = await DBUtil().getPumpBaseInfo(pumpSn);
    if (existing == null) {
      return;
    }
    final levels = await PumpAlarmStatusStore.readAllLevels(pumpSn);
    final alarmState = PumpProtocolUtil.resolveAlarmPumpState(levels);
    final paused = await PumpRuntimePauseStore.isPaused(pumpSn);
    final merged = PumpProtocolUtil.mergePumpStatus(
      alarmState: alarmState,
      deliveryPaused: paused,
    );
    if (existing.pumpStatus == merged) {
      return;
    }
    await DBUtil().insertPumpBaseInfo(
      PumpStatusInfoCompanion.insert(
        pumpSN: pumpSn,
        pumpBattery: drift.Value(existing.pumpBattery),
        pumpTime: existing.pumpTime,
        pumpRemainingDosage: drift.Value(existing.pumpRemainingDosage),
        pumpStatus: drift.Value(merged),
        pumpTotalDosage: drift.Value(existing.pumpTotalDosage),
      ),
    );
    LogUtil().logI(
      tag: 'PumpDisplayStatus',
      msg: 'sn=$pumpSn pumpStatus -> $merged '
          '(alarm=$alarmState paused=$paused)',
    );
  }
}
