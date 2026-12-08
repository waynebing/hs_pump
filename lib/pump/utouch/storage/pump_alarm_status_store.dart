import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';

import 'package:ecare_health_flutter/logcat/log_util.dart';



import '../alarm/pump_alarm_display.dart';
import '../protocol/pump_protocol_util.dart';



/// 按泵 SN 缓存 0x0206 四通道报警分级（对齐 cgm_dev [PumpAlarmStatusStore]）。

abstract final class PumpAlarmStatusStore {

  static const String _tag = 'PumpAlarmStatusStore';

  static const String _keyPrefix = 'utouch_pump_alarm_lvl_v1_';

  static const int levelUnset = -1;



  static String _levelKey(String pumpSn, int channel) =>

      '$_keyPrefix${pumpSn}_$channel';



  static Future<int> getLevel(String pumpSn, int channel) async {

    if (pumpSn.isEmpty ||

        channel < 0 ||

        channel >= PumpProtocolUtil.alarmChannelCount) {

      return levelUnset;

    }

    final raw = await LocalStorage.get(_levelKey(pumpSn, channel));

    if (raw == null || raw.isEmpty) {

      return levelUnset;

    }

    return int.tryParse(raw) ?? levelUnset;

  }



  static Future<List<int>> readAllLevels(String pumpSn) async {

    final levels = <int>[];

    for (var ch = 0; ch < PumpProtocolUtil.alarmChannelCount; ch++) {

      final level = await getLevel(pumpSn, ch);

      levels.add(level < 0 ? 0 : level);

    }

    return levels;

  }



  static Future<void> setLevel(String pumpSn, int channel, int level) async {

    if (pumpSn.isEmpty ||

        channel < 0 ||

        channel >= PumpProtocolUtil.alarmChannelCount ||

        level < 0) {

      return;

    }

    await LocalStorage.save(_levelKey(pumpSn, channel), '$level');

    LogUtil().logI(

      tag: _tag,

      msg: 'sn=$pumpSn channel=${PumpProtocolUtil.alarmChannelLabel(channel)} '

          'level -> $level',

    );

  }



  static Future<String> formatActiveAlarmMessage(String pumpSn) async {
    final levels = await readAllLevels(pumpSn);
    return PumpAlarmDisplay.formatPrimaryMessageFromLevels(levels);
  }



  static Future<bool> hasActiveAlarm(String pumpSn) async {

    final levels = await readAllLevels(pumpSn);

    return levels.any((level) => level > 0);

  }



  static Future<void> clearForPump(String pumpSn) async {

    if (pumpSn.isEmpty) {

      return;

    }

    for (var ch = 0; ch < PumpProtocolUtil.alarmChannelCount; ch++) {

      await LocalStorage.save(_levelKey(pumpSn, ch), '');

    }

  }

}


