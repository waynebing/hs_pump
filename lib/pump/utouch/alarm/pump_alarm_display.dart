import '../protocol/pump_protocol_util.dart';

/// 页头展示的当前一条实时报警。
class PumpPrimaryAlarm {
  const PumpPrimaryAlarm({
    required this.channel,
    required this.level,
    required this.message,
    required this.urgent,
  });

  final int channel;
  final int level;
  final String message;
  final bool urgent;
}

/// 联影泵页头报警徽章：紧急 / 普通两档样式。
abstract final class PumpAlarmDisplay {
  /// 紧急：电量耗尽、电机异常、药量耗尽、管路堵塞。
  static bool isUrgentLevel(int channel, int level) {
    if (level <= 0) {
      return false;
    }
    switch (channel) {
      case PumpProtocolUtil.alarmChannelBattery:
      case PumpProtocolUtil.alarmChannelInsulin:
      case PumpProtocolUtil.alarmChannelMotor:
        return level == 1;
      case PumpProtocolUtil.alarmChannelTube:
        return level == 1;
      default:
        return false;
    }
  }

  /// 普通：储药器空、管路脱落、电量低、药量低。
  static bool isNormalLevel(int channel, int level) {
    if (level <= 0) {
      return false;
    }
    return !isUrgentLevel(channel, level);
  }

  /// 是否存在任意紧急报警（不限于当前展示条）。
  static bool hasUrgentFromLevels(List<int> levels) {
    for (var ch = 0;
        ch < PumpProtocolUtil.alarmChannelCount && ch < levels.length;
        ch++) {
      if (isUrgentLevel(ch, levels[ch])) {
        return true;
      }
    }
    return false;
  }

  /// 页头仅展示一条：紧急优先，同档内按电量→药量→管路→电机。
  static PumpPrimaryAlarm? selectPrimaryFromLevels(List<int> levels) {
    final urgent = _selectInTier(levels, urgentTier: true);
    if (urgent != null) {
      return urgent;
    }
    return _selectInTier(levels, urgentTier: false);
  }

  static String formatPrimaryMessageFromLevels(List<int> levels) {
    return selectPrimaryFromLevels(levels)?.message ?? '';
  }

  static bool isPrimaryUrgentFromLevels(List<int> levels) {
    return selectPrimaryFromLevels(levels)?.urgent ?? false;
  }

  static PumpPrimaryAlarm? _selectInTier(
    List<int> levels, {
    required bool urgentTier,
  }) {
    for (var ch = 0;
        ch < PumpProtocolUtil.alarmChannelCount && ch < levels.length;
        ch++) {
      final level = levels[ch];
      if (level <= 0) {
        continue;
      }
      final urgent = isUrgentLevel(ch, level);
      if (urgentTier ? !urgent : urgent) {
        continue;
      }
      final label = PumpProtocolUtil.alarmStatusLevelLabel(ch, level);
      if (label.isEmpty) {
        continue;
      }
      return PumpPrimaryAlarm(
        channel: ch,
        level: level,
        message: label,
        urgent: urgent,
      );
    }
    return null;
  }

  /// 多报警顿号拼接（调试/兼容用；页头请用 [formatPrimaryMessageFromLevels]）。
  static String formatMessageFromLevels(List<int> levels) {
    final urgent = <String>[];
    final normal = <String>[];
    for (var ch = 0;
        ch < PumpProtocolUtil.alarmChannelCount && ch < levels.length;
        ch++) {
      final label = PumpProtocolUtil.alarmStatusLevelLabel(ch, levels[ch]);
      if (label.isEmpty) {
        continue;
      }
      if (isUrgentLevel(ch, levels[ch])) {
        urgent.add(label);
      } else {
        normal.add(label);
      }
    }
    return [...urgent, ...normal].join('、');
  }
}
