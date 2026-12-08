import 'package:ecare_health_flutter/pump/utouch/storage/pump_history_index_store.dart';
import 'package:ecare_health_flutter/pump/utouch/storage/pump_temp_bolus_day_store.dart';

/// 联影泵 LocalStorage 清理（历史 index 游标、临时大剂量日缓存）。
abstract final class UtouchPumpLocalStorage {
  static Future<void> clearForPump(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await PumpHistoryIndexStore.clearForPump(pumpSn);
    await PumpTempBolusDayStore.clearForPump(pumpSn);
  }
}
