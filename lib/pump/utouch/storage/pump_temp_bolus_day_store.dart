import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_temp_bolus_item.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 联影泵：按 pumpSN + 自然日持久化已下发的临时大剂量记录。
abstract final class PumpTempBolusDayStore {
  static const String _keyPrefix = 'utouch_temp_bolus_day_v1_';

  static String _dayKey(String pumpSn, DateTime day) {
    final date = DateFormat('yyyy-MM-dd').format(day);
    return '$_keyPrefix${pumpSn}_$date';
  }

  static Future<List<PumpTempBolusItem>> loadToday(String pumpSn) {
    return loadForDay(pumpSn, DateTime.now());
  }

  static Future<List<PumpTempBolusItem>> loadForDay(
    String pumpSn,
    DateTime day,
  ) async {
    if (pumpSn.isEmpty) {
      return [];
    }
    final raw = await LocalStorage.get(_dayKey(pumpSn, day));
    if (raw == null || raw.isEmpty) {
      return [];
    }
    return PumpTempBolusItem.decodeList(raw);
  }

  static Future<void> appendDispatched(
    String pumpSn,
    PumpTempBolusItem item,
  ) async {
    if (pumpSn.isEmpty) {
      return;
    }
    final list = await loadToday(pumpSn);
    list.add(item);
    await LocalStorage.save(
      _dayKey(pumpSn, DateTime.now()),
      PumpTempBolusItem.encodeList(list),
    );
  }

  /// 解绑 / 登出 / 换绑：清除该泵全部自然日的已下发临时大剂量记录。
  static Future<void> clearForPump(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final prefix = '$_keyPrefix${pumpSn}_';
    for (final key in prefs.getKeys()) {
      if (key.startsWith(prefix)) {
        await prefs.remove(key);
      }
    }
  }
}
