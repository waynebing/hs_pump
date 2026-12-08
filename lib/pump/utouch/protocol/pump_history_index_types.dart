/// 泵历史索引类型（协议 4.4 / 0x0293），联影泵专用。
abstract final class PumpHistoryIndexTypes {
  static const int alarm = 0;
  static const int basalTemp = 1;
  static const int bolus = 2;
  static const int dailyTotal = 3;
  static const int resetFill = 4;
  static const int settingsMod = 5;
  static const int basalProfileMod = 6;
  static const int basalSegment = 7;

  static const int recordIndexUnset = -1;

  /// 泵协议 uint16 无效/哨兵 index（全量同步末尾常见 0xFFFF）。
  static const int invalidSentinel = 0xFFFF;

  /// [UtouchPumpLocalStorage.clearForPump] 清游标时使用。
  static const List<int> allClearTypes = [
    basalProfileMod,
    basalTemp,
    basalSegment,
    settingsMod,
    bolus,
    alarm,
    dailyTotal,
    resetFill,
  ];

  static bool isIndexedHistoryType(int type) {
    return type >= alarm && type <= basalSegment;
  }

  static String label(int type) {
    switch (type) {
      case alarm:
        return '报警';
      case basalTemp:
        return '基础率/临时基础率';
      case bolus:
        return '大剂量';
      case dailyTotal:
        return '日输注总量';
      case resetFill:
        return '复位充盈';
      case settingsMod:
        return '泵设置修改';
      case basalProfileMod:
        return '基础率修改';
      case basalSegment:
        return '基础率分段';
      default:
        return 'type=$type';
    }
  }
}
