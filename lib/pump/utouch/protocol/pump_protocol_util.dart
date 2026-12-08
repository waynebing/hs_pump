import 'dart:typed_data';

import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/pump/utouch/protocol/pump_history_index_types.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';

import 'package:ecare_health_flutter/pump/common/model/pump_basal_profile.dart';
import '../model/pump_daily_total_history_record.dart';
import '../model/pump_parser_support_models.dart';
import '../model/pump_wall_time.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_preset_bolus_config.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_byte_util.dart';
import 'indexed_history_record_layout.dart';
import 'pump_frame.dart';

/// uTouch 泵协议公共编解码（与《uTouchpump_550S_SE通信协议》一致）。
abstract final class PumpProtocolUtil {
  static const int yearOffset = 2000;

  static const int historyRecordLen = 12;
  static const int dailyTotalHistoryRecordLen = 8;
  static const int basalProfileSegments = 48;
  static const int presetBolusMealCount = 4;
  static const int presetBolusSetAllMeals = 0x0f;
  static const int presetBolusOptionBreakfast = 0x01;
  static const int presetBolusOptionLunch = 0x02;
  static const int presetBolusOptionDinner = 0x04;
  static const int presetBolusOptionSnack = 0x08;
  static const int presetBolusDoseQuantum = 25;
  static const int presetBolusMaxDurationMinutes = 480;

  static const int indexTypeAlarm = PumpHistoryIndexTypes.alarm;
  static const int indexTypeBasalTemp = PumpHistoryIndexTypes.basalTemp;
  static const int indexTypeBolus = PumpHistoryIndexTypes.bolus;
  static const int indexTypeDailyTotal = PumpHistoryIndexTypes.dailyTotal;
  static const int indexTypeResetFill = PumpHistoryIndexTypes.resetFill;
  static const int indexTypeSettingsMod = PumpHistoryIndexTypes.settingsMod;
  static const int indexTypeBasalProfileMod = PumpHistoryIndexTypes.basalProfileMod;
  static const int indexTypeBasalSegment = PumpHistoryIndexTypes.basalSegment;

  static const int settingsFlagInfusionControl = 0;
  static const int settingsControlPauseInfusion = 0;
  static const int settingsControlResumeInfusion = 1;

  /// 0x0206 §5.3 四通道报警分级（对齐 Android [PumpProtocolUtil]）。
  static const int alarmChannelBattery = 0;
  static const int alarmChannelInsulin = 1;
  static const int alarmChannelTube = 2;
  static const int alarmChannelMotor = 3;
  static const int alarmChannelCount = 4;

  /// HTTP/MQTT 上报字段 alarmStatus：报警结束。
  static const String alarmStatusEnd = '0';

  /// HTTP/MQTT 上报字段 alarmStatus：报警产生。
  static const String alarmStatusActive = '1';

  static bool isIndexedHistoryType(int type) {
    return PumpHistoryIndexTypes.isIndexedHistoryType(type);
  }

  static int indexedHistoryRecordLength(int type) {
    switch (type) {
      case indexTypeAlarm:
        return IndexedHistoryRecordLayout.alarmRecordLen;
      case indexTypeBasalTemp:
        return IndexedHistoryRecordLayout.basalRecordLen;
      case indexTypeBolus:
        return IndexedHistoryRecordLayout.bolusRecordLen;
      case indexTypeDailyTotal:
        return IndexedHistoryRecordLayout.dailyTotalRecordLen;
      case indexTypeResetFill:
        return 10;
      case indexTypeSettingsMod:
        return IndexedHistoryRecordLayout.settingsModRecordLen;
      case indexTypeBasalProfileMod:
        return IndexedHistoryRecordLayout.basalProfileModRecordLen;
      case indexTypeBasalSegment:
        return IndexedHistoryRecordLayout.basalSegmentRecordLen;
      default:
        return 0;
    }
  }

  static double unitsFromEnc100HiLo(int hi, int lo) {
    final enc = ((hi & 0xff) << 8) | (lo & 0xff);
    return enc / 100.0;
  }

  static int percentFromHiLo(int hi, int lo) {
    return ((hi & 0xff) << 8) | (lo & 0xff);
  }

  static double basalRateFromEnc1000Bytes(int b1, int b2, int b3, int b4) {
    final enc = ((b1 & 0xff) << 24) |
        ((b2 & 0xff) << 16) |
        ((b3 & 0xff) << 8) |
        (b4 & 0xff);
    return enc / 1000.0;
  }

  /// §4.4.3.8 / §5.10：速率 uint16 LE ÷1000 → U/h
  static double basalRateFromEnc1000Uint16(int enc) {
    return enc / 1000.0;
  }

  static String formatCmdHex(int cmd16) {
    return (cmd16 & 0xffff).toRadixString(16).padLeft(4, '0').toUpperCase();
  }

  static String formatByteHex(int value) {
    return (value & 0xff).toRadixString(16).padLeft(2, '0').toUpperCase();
  }

  static bool isPumpResponseFrame(List<int>? frame) {
    if (frame == null || frame.length < 4) {
      return false;
    }
    final res = PumpFrame.readResByte(frame);
    return res == 0xf2 || res == 0xf3;
  }

  static int readUint16Be(List<int> buf, int offset) =>
      PumpByteUtil.readUint16Be(buf, offset);

  static int readUint16Le(List<int> buf, int offset) =>
      PumpByteUtil.readUint16Le(buf, offset);

  static int readUint32Le(List<int> buf, int offset) =>
      PumpByteUtil.readUint32Le(buf, offset);

  static int readUint24Le(List<int> buf, int offset) =>
      PumpByteUtil.readUint24Le(buf, offset);

  static double readFloatLe(List<int> buf, int offset) =>
      PumpByteUtil.readFloatLe(buf, offset);

  static String formatFloatLeHex(List<int> buf, int offset) {
    if (buf.length < offset + 4) {
      return '';
    }
    return '${formatByteHex(buf[offset])}'
        '${formatByteHex(buf[offset + 1])}'
        '${formatByteHex(buf[offset + 2])}'
        '${formatByteHex(buf[offset + 3])}';
  }

  static double unitsFromDosage750(int encoded) => encoded / 750.0;

  static double bolusUnitsFromEnc1000(int enc) => enc / 1000.0;

  static double bolusUnitsFromEncRecent(int enc) => enc * 10.0 / 10000.0;

  static double dailyTotalUnitsFromEnc100(int enc) => enc / 100.0;

  static PumpDailyTotalHistoryRecord? parseDailyTotalRecord(
    List<int> payload,
    int offset,
  ) {
    if (offset < 0 || offset + dailyTotalHistoryRecordLen > payload.length) {
      return null;
    }
    final code = payload[offset] & 0xff;
    final date = PumpWallTime(
      payload[offset + 1],
      payload[offset + 2],
      payload[offset + 3],
      0,
      0,
      0,
    );
    final basalEnc =
        ((payload[offset + 4] & 0xff) << 8) | (payload[offset + 5] & 0xff);
    final bolusEnc =
        ((payload[offset + 6] & 0xff) << 8) | (payload[offset + 7] & 0xff);
    final basal = dailyTotalUnitsFromEnc100(basalEnc);
    final bolus = dailyTotalUnitsFromEnc100(bolusEnc);
    return PumpDailyTotalHistoryRecord(
      code: code,
      date: date,
      basalUnits: basal,
      bolusUnits: bolus,
      totalUnits: basal + bolus,
    );
  }

  static List<PumpDailyTotalHistoryRecord> parseDailyTotalHistory(
    List<int>? payload,
  ) {
    final out = <PumpDailyTotalHistoryRecord>[];
    if (payload == null || payload.length < dailyTotalHistoryRecordLen) {
      return out;
    }
    var off = historyPayloadOffset(payload, dailyTotalHistoryRecordLen);
    for (; off + dailyTotalHistoryRecordLen <= payload.length;
        off += dailyTotalHistoryRecordLen) {
      final rec = parseDailyTotalRecord(payload, off);
      if (rec != null) {
        out.add(rec);
      }
    }
    return out;
  }

  static int historyPayloadOffset(List<int> payload, int recordLen) {
    if (payload.length < recordLen) {
      return 0;
    }
    final rem0 = payload.length % recordLen;
    final rem2 = payload.length >= 2 + recordLen
        ? (payload.length - 2) % recordLen
        : -1;
    if (rem0 == 0) {
      return 0;
    }
    if (rem2 == 0) {
      return 2;
    }
    return 0;
  }

  static double tempBasalDisplayValue(int type, int rateEnc) {
    if (type == 0x01) {
      return rateEnc / 100.0;
    }
    if (type == 0x02) {
      return rateEnc / 1000.0;
    }
    return rateEnc / 1000.0;
  }

  static int wallMillis(
    int yearByte,
    int month,
    int day,
    int hour,
    int minute,
    int second,
  ) {
    final y = yearOffset + (yearByte & 0xff);
    if (month < 1 ||
        month > 12 ||
        day < 1 ||
        day > 31 ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59 ||
        second < 0 ||
        second > 59) {
      return 0;
    }
    try {
      return DateTime(y, month, day, hour, minute, second).millisecondsSinceEpoch;
    } catch (_) {
      return 0;
    }
  }

  static String formatWallTime(
    int yearByte,
    int month,
    int day,
    int hour,
    int minute,
    int second,
  ) {
    final ms = wallMillis(yearByte, month, day, hour, minute, second);
    if (ms <= 0) {
      return '(无效)';
    }
    final y = yearOffset + (yearByte & 0xff);
    return '${y.toString().padLeft(4, '0')}-'
        '${month.toString().padLeft(2, '0')}-'
        '${day.toString().padLeft(2, '0')} '
        '${hour.toString().padLeft(2, '0')}:'
        '${minute.toString().padLeft(2, '0')}:'
        '${second.toString().padLeft(2, '0')}';
  }

  static String bolusTypeLabel(int typeByte) {
    if (typeByte == 0xA0) {
      return '常规';
    }
    if ((typeByte & 0xC0) == 0xC0) {
      return '方波';
    }
    if ((typeByte & 0x80) == 0x80) {
      return '双波';
    }
    return '0x${formatByteHex(typeByte)}';
  }

  static String alarmCodeLabel(int code) {
    switch (code) {
      case 1:
        return '电量耗尽';
      case 2:
        return '电机异常';
      case 3:
        return '药量耗尽';
      case 4:
        return '管路堵塞';
      case 5:
        return '储药器空';
      case 6:
        return '管路脱落';
      case 7:
        return '电量低';
      case 8:
        return '药量低';
      default:
        return '';
    }
  }

  static String alarmChannelLabel(int channel) {
    switch (channel) {
      case alarmChannelBattery:
        return '电量';
      case alarmChannelInsulin:
        return '药量';
      case alarmChannelTube:
        return '管路';
      case alarmChannelMotor:
        return '电机';
      default:
        return 'ch$channel';
    }
  }

  /// §5.3 四通道分级文案；[level]==0 返回空串。
  static String alarmStatusLevelLabel(int channel, int level) {
    if (level <= 0) {
      return '';
    }
    switch (channel) {
      case alarmChannelBattery:
        return level == 1 ? '电量耗尽' : (level == 2 ? '电量低' : '');
      case alarmChannelInsulin:
        return level == 1 ? '药量耗尽' : (level == 2 ? '药量低' : '');
      case alarmChannelTube:
        if (level == 1) {
          return '管路堵塞';
        }
        if (level == 2) {
          return '管路脱落';
        }
        if (level == 3) {
          return '储药器空';
        }
        return '';
      case alarmChannelMotor:
        return level == 1 ? '电机异常' : '';
      default:
        return '';
    }
  }

  /// §5.3 四通道分级 → HTTP alarmType（1–8）；[level]<=0 返回 0。
  static int mapAlarmStatusLevelToProtocolCode(int channel, int level) {
    if (level <= 0) {
      return 0;
    }
    switch (channel) {
      case alarmChannelBattery:
        if (level == 1) {
          return 1;
        }
        if (level == 2) {
          return 7;
        }
        break;
      case alarmChannelInsulin:
        if (level == 1) {
          return 3;
        }
        if (level == 2) {
          return 8;
        }
        break;
      case alarmChannelTube:
        if (level == 1) {
          return 4;
        }
        if (level == 2) {
          return 6;
        }
        if (level == 3) {
          return 5;
        }
        break;
      case alarmChannelMotor:
        if (level == 1) {
          return 2;
        }
        break;
    }
    return 0;
  }

  /// §5.4 即时报警码 → [channel, level]；无法映射时返回 null。
  static List<int>? channelLevelFromInstantAlarmCode(int alarmCode) {
    switch (alarmCode) {
      case 1:
        return [alarmChannelBattery, 1];
      case 7:
        return [alarmChannelBattery, 2];
      case 3:
        return [alarmChannelInsulin, 1];
      case 8:
        return [alarmChannelInsulin, 2];
      case 4:
        return [alarmChannelTube, 1];
      case 6:
        return [alarmChannelTube, 2];
      case 5:
        return [alarmChannelTube, 3];
      case 2:
        return [alarmChannelMotor, 1];
      default:
        return null;
    }
  }

  static int alarmLevelForChannel(PumpAlarmStatus status, int channel) {
    switch (channel) {
      case alarmChannelBattery:
        return status.batteryAlarm;
      case alarmChannelInsulin:
        return status.insulinAlarm;
      case alarmChannelTube:
        return status.tubeAlarm;
      case alarmChannelMotor:
        return status.motorAlarm;
      default:
        return 0;
    }
  }

  static bool hasActiveChannelAlarm(PumpAlarmStatus status) {
    return status.batteryAlarm > 0 ||
        status.insulinAlarm > 0 ||
        status.tubeAlarm > 0 ||
        status.motorAlarm > 0;
  }

  static String formatChannelAlarmMessage(PumpAlarmStatus status) {
    final parts = <String>[];
    for (var ch = 0; ch < alarmChannelCount; ch++) {
      final label = alarmStatusLevelLabel(ch, alarmLevelForChannel(status, ch));
      if (label.isNotEmpty) {
        parts.add(label);
      }
    }
    return parts.join('、');
  }

  static String formatChannelAlarmMessageFromLevels(List<int> levels) {
    final parts = <String>[];
    for (var ch = 0; ch < alarmChannelCount && ch < levels.length; ch++) {
      final label = alarmStatusLevelLabel(ch, levels[ch]);
      if (label.isNotEmpty) {
        parts.add(label);
      }
    }
    return parts.join('、');
  }

  /// 协议报警码（1–8）→ HTTP savePumpAlertInfo alertType。
  static int mapProtocolAlarmCodeToHttpAlertType(int protocolCode) {
    switch (protocolCode) {
      case 1:
        return PumpState.NO_BATTERY;
      case 2:
        return 2;
      case 3:
        return PumpState.NO_MEDICINE;
      case 4:
        return PumpState.BLOCK;
      case 5:
        return 12;
      case 6:
        return 13;
      case 7:
        return PumpState.LOW_BATTERY;
      case 8:
        return PumpState.LOW_MEDICINE;
      default:
        return 0;
    }
  }

  /// 协议 alarmType（1–8）→ 本地 [PumpState]（用于 pumpBaseInfo.pumpStatus）。
  static int? pumpStateFromProtocolAlarmCode(int code) {
    switch (code) {
      case 1:
        return PumpState.NO_BATTERY;
      case 2:
        return null;
      case 3:
        return PumpState.NO_MEDICINE;
      case 4:
        return PumpState.BLOCK;
      case 5:
        return PumpState.NO_MEDICINE;
      case 6:
        return PumpState.BLOCK;
      case 7:
        return PumpState.LOW_BATTERY;
      case 8:
        return PumpState.LOW_MEDICINE;
      default:
        return null;
    }
  }

  static int? resolveAlarmPumpState(List<int> channelLevels) {
    var bestPriority = -1;
    int? bestState;
    for (var ch = 0; ch < alarmChannelCount; ch++) {
      final level = ch < channelLevels.length ? channelLevels[ch] : 0;
      if (level <= 0) {
        continue;
      }
      final code = mapAlarmStatusLevelToProtocolCode(ch, level);
      final state = pumpStateFromProtocolAlarmCode(code);
      final priority = _alarmDisplayPriority(code, state);
      if (priority > bestPriority) {
        bestPriority = priority;
        bestState = state;
      }
    }
    return bestState;
  }

  /// 0x0303 输注暂停/恢复；无 0x0206 报警时写入 pumpStatus。
  static int mergePumpStatus({
    int? alarmState,
    required bool deliveryPaused,
  }) {
    if (alarmState != null) {
      return alarmState;
    }
    return deliveryPaused ? PumpState.PAUSE : PumpState.NORMAL;
  }

  static int _alarmDisplayPriority(int protocolCode, int? pumpState) {
    if (protocolCode == 2) {
      return 90;
    }
    switch (pumpState) {
      case PumpState.NO_BATTERY:
        return 100;
      case PumpState.NO_MEDICINE:
        return 80;
      case PumpState.BLOCK:
        return 70;
      case PumpState.LOW_BATTERY:
        return 60;
      case PumpState.LOW_MEDICINE:
        return 50;
      default:
        return protocolCode > 0 ? 40 : 0;
    }
  }

  static String changeMedTypeLabel(int type) {
    if (type == 7) {
      return '定量充盈';
    }
    if (type == 8) {
      return '复位充盈';
    }
    return type.toString();
  }

  static String indexedHistoryTypeLabel(int type) {
    return PumpHistoryIndexTypes.label(type);
  }

  static String pumpSettingsFlagLabel(int flag) {
    switch (flag) {
      case 1:
        return '修改基础率模式';
      case 6:
        return '低药量报警阈值';
      case 7:
        return '大剂量阈值';
      case 8:
        return '基础率阈值';
      case 9:
        return '快捷大剂量开关';
      case 10:
        return '报警方式';
      case 17:
      case 19:
      case 20:
      case 25:
      case 27:
      case 28:
      case 29:
      case 30:
      case 31:
        return '修改泵时间';
      case 26:
        return '设备开机';
      default:
        return 'flag=$flag';
    }
  }

  static String pumpSettingsControlLabel(int flag, int control) {
    if (isInfusionPauseSettingsMod(flag, control)) {
      return '暂停输注';
    }
    if (isInfusionResumeSettingsMod(flag, control)) {
      return '恢复输注';
    }
    return control == 0 ? 'N.A.' : 'res=$control';
  }

  static bool isInfusionPauseSettingsMod(int flag, int controlAction) {
    return flag == settingsFlagInfusionControl &&
        controlAction == settingsControlPauseInfusion;
  }

  static bool isInfusionResumeSettingsMod(int flag, int controlAction) {
    return flag == settingsFlagInfusionControl &&
        controlAction == settingsControlResumeInfusion;
  }

  static bool isInfusionControlSettingsMod(int flag, int controlAction) {
    return isInfusionPauseSettingsMod(flag, controlAction) ||
        isInfusionResumeSettingsMod(flag, controlAction);
  }

  static bool isIndexedAlarmCode(int code) => code >= 1 && code <= 8;

  static bool looksLikeIndexedAlarmRecord(List<int> data, int offset) {
    if (offset < 0 ||
        offset + IndexedHistoryRecordLayout.alarmRecordMinLen > data.length) {
      return false;
    }
    if (looksLikeIndexedBasalRecordPrefix(data, offset)) {
      return false;
    }
    final yearByte = data[offset] & 0xff;
    if (yearByte < 0x14 || yearByte > 0x3f) {
      return false;
    }
    final month = data[offset + 1] & 0xff;
    final day = data[offset + 2] & 0xff;
    if (month < 1 || month > 12 || day < 1 || day > 31) {
      return false;
    }
    return isIndexedAlarmCode(
      data[offset + IndexedHistoryRecordLayout.alarmCodeOff] & 0xff,
    );
  }

  static bool looksLikeIndexedBasalRecordPrefix(List<int> data, int offset) {
    if (offset + 8 > data.length) {
      return false;
    }
    final endYear = data[offset] & 0xff;
    if (endYear < 0x14 || endYear > 0x3f) {
      return false;
    }
    final endMonth = data[offset + 1] & 0xff;
    final endDay = data[offset + 2] & 0xff;
    if (endMonth < 1 || endMonth > 12 || endDay < 1 || endDay > 31) {
      return false;
    }
    final startYear =
        data[offset + IndexedHistoryRecordLayout.basalStartTimeOff] & 0xff;
    if (startYear < 0x14 || startYear > 0x3f) {
      return false;
    }
    final startMonth =
        data[offset + IndexedHistoryRecordLayout.basalStartTimeOff + 1] & 0xff;
    return startMonth >= 1 && startMonth <= 12;
  }

  /// 4.4.2：type + res(0) + startIndex uint32 LE。
  static Uint8List buildHistoryFromIndex(int historyType, int startIndex) {
    final p = Uint8List(6);
    p[0] = historyType & 0xff;
    p[1] = 0;
    p[2] = startIndex & 0xff;
    p[3] = (startIndex >> 8) & 0xff;
    p[4] = (startIndex >> 16) & 0xff;
    p[5] = (startIndex >> 24) & 0xff;
    return p;
  }

  /// 4.7 / 4.8 / 8.2 六字节墙钟：second, minute, hour, date, month, year(完整年−2000)。
  static Uint8List buildWallClockPayload(int epochMs) {
    final p = Uint8List(6);
    if (epochMs <= 0) {
      return p;
    }
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    p[0] = dt.second;
    p[1] = dt.minute;
    p[2] = dt.hour;
    p[3] = dt.day;
    p[4] = dt.month;
    p[5] = dt.year - yearOffset;
    return p;
  }

  static Uint8List buildWallClockPayloadFromTime(PumpWallTime? time) {
    if (time == null || time.epochMillis <= 0) {
      return buildWallClockPayload(0);
    }
    return buildWallClockPayload(time.epochMillis);
  }

  /// 7.4 设置预设大剂量：options + 4×(总量/方波/时长分钟/类型)。
  static Uint8List buildPresetBolusSetPayload({
    required int setOptions,
    required List<PumpPresetBolusMeal> meals,
  }) {
    final p = Uint8List(2 + presetBolusMealCount * 8);
    p[0] = setOptions & 0xff;
    p[1] = 0;
    for (var i = 0; i < presetBolusMealCount; i++) {
      final meal = i < meals.length
          ? meals[i]
          : const PumpPresetBolusMeal(
              name: '',
              totalUnits: 0,
              squareUnits: 0,
              durationMinutes: 0,
              type: 0,
            );
      final off = 2 + i * 8;
      PumpByteUtil.writeUint16Le(p, off, encodePresetBolusUnits(meal.totalUnits));
      PumpByteUtil.writeUint16Le(p, off + 2, encodePresetBolusUnits(meal.squareUnits));
      PumpByteUtil.writeUint16Le(p, off + 4, meal.durationMinutes & 0xffff);
      PumpByteUtil.writeUint16Le(p, off + 6, meal.type & 0xffff);
    }
    return p;
  }

  /// 预设大剂量剂量编码：U×1000，且为 25 的整数倍（0.025U 步进）。
  static int encodePresetBolusUnits(double units) {
    if (units <= 0) {
      return 0;
    }
    var enc = (units * 1000).round();
    enc = ((enc + presetBolusDoseQuantum ~/ 2) ~/ presetBolusDoseQuantum) *
        presetBolusDoseQuantum;
    if (enc > 0xffff) {
      enc = 0xffff;
    }
    return enc;
  }

  static double decodePresetBolusUnits(int enc) => enc / 1000.0;

  static double quantizePresetBolusUnits(double units) =>
      decodePresetBolusUnits(encodePresetBolusUnits(units));

  static int quantizePresetBolusDurationMinutes(double hours) {
    if (hours <= 0) {
      return 0;
    }
    var minutes = (hours * 60).round();
    minutes =
        ((minutes + 29) ~/ 30) * 30; // 四舍五入到 30 分钟
    if (minutes > presetBolusMaxDurationMinutes) {
      minutes = presetBolusMaxDurationMinutes;
    }
    return minutes;
  }

  static String? validatePresetBolusMeal(
    PumpPresetBolusMeal meal, {
    double? maxBolusUnits,
  }) {
    if (meal.type < 0 || meal.type > 2) {
      return '${meal.name}大剂量类型无效';
    }
    final totalEnc = encodePresetBolusUnits(meal.totalUnits);
    final squareEnc = encodePresetBolusUnits(meal.squareUnits);
    if (totalEnc % presetBolusDoseQuantum != 0 ||
        squareEnc % presetBolusDoseQuantum != 0) {
      return '${meal.name}剂量需为0.025U的整数倍';
    }
    if (maxBolusUnits != null && meal.totalUnits > maxBolusUnits) {
      return '${meal.name}超出泵上大剂量最大值';
    }
    if (squareEnc > totalEnc) {
      return '${meal.name}方波剂量不能大于总剂量';
    }
    if (meal.type == 1 || meal.type == 2) {
      if (meal.durationMinutes <= 0 ||
          meal.durationMinutes > presetBolusMaxDurationMinutes ||
          meal.durationMinutes % 30 != 0) {
        return '${meal.name}方波时长需为30–480分钟且为30分钟整数倍';
      }
    }
    return null;
  }

  static String presetBolusSetResultMessage(int resultFlag) {
    switch (resultFlag) {
      case 0:
        return '设置成功';
      case 0xF1:
        return '设置失败：超出泵上大剂量阈值';
      case 0xF2:
        return '设置失败：方波剂量大于总剂量';
      case 0xF3:
        return '设置失败：方波时长无效';
      case 0xF4:
        return '设置失败：大剂量类型错误';
      case 0xF5:
        return '设置失败：剂量需为0.025U的整数倍';
      default:
        return '设置失败（0x${formatByteHex(resultFlag)}）';
    }
  }

  /// 7.6 暂停/恢复输注：pause=true 暂停，false 恢复。
  static Uint8List buildInfusionControlPayload(bool pause) {
    final p = Uint8List(6);
    p[0] = pause ? 1 : 0;
    return p;
  }

  static String infusionControlErrorMessage(int errorCode) {
    switch (errorCode) {
      case 0:
        return '';
      case 0x03:
        return '电机异常，无法执行';
      case 0x04:
        return '电量耗尽，无法执行';
      case 0x05:
        return '药量耗尽，无法执行';
      case 0x06:
        return '管路堵塞，无法执行';
      case 0x07:
        return '储药器空，无法执行';
      case 0x08:
        return '管路脱落，无法执行';
      case 0xF1:
        return '正在换药，无法执行';
      case 0xF2:
        return '泵已处于暂停输注状态';
      case 0xF4:
        return '参数错误';
      case 0xF5:
        return '泵已处于恢复输注状态';
      case 0xF6:
        return '泵上有未确认的医嘱，请先在泵端处理';
      default:
        return '无法执行（错误码 0x${formatByteHex(errorCode)}）';
    }
  }

  static String infusionControlExecutionMessage(int executionStatus) {
    if (executionStatus == 0 || executionStatus == 1) {
      return '设置成功';
    }
    return '设置失败';
  }

  /// 7.3 设置 48 段基础率：每段 uint16 LE，值 = U/h × 1000。
  static int encodeBasalProfileSlot(double unitsPerHour) {
    var enc = (unitsPerHour * 1000).round();
    if (enc < 0) {
      enc = 0;
    }
    if (enc > 0xffff) {
      enc = 0xffff;
    }
    return enc;
  }

  static String basalProfileSetResultMessage(int resultCode) {
    switch (resultCode) {
      case 0:
        return '设置成功';
      case 0x0b:
        return '存在某段基础率超过泵上基础率上限';
      default:
        return '设置失败（0x${formatByteHex(resultCode)}）';
    }
  }

  static const int basalProfileSlotMinutes = 30;

  static bool basalRateEncExceedsMax(double rateUph, double maxBasalUph) {
    return encodeBasalProfileSlot(rateUph) > encodeBasalProfileSlot(maxBasalUph);
  }

  /// 找出 48 段中超过 [maxBasalUph] 的连续时段（与泵端 uint16 编码比较一致）。
  static List<BasalProfileExceedingRange> findBasalProfileExceedingRanges(
    List<double> rates,
    double maxBasalUph,
  ) {
    final out = <BasalProfileExceedingRange>[];
    final maxEnc = encodeBasalProfileSlot(maxBasalUph);
    var slot = 0;
    while (slot < basalProfileSegments) {
      final rate = slot < rates.length ? rates[slot] : 0.0;
      if (encodeBasalProfileSlot(rate) <= maxEnc) {
        slot++;
        continue;
      }
      final startMinutes = slot * basalProfileSlotMinutes;
      var peak = rate;
      slot++;
      while (slot < basalProfileSegments) {
        final next = slot < rates.length ? rates[slot] : 0.0;
        if (encodeBasalProfileSlot(next) <= maxEnc) {
          break;
        }
        if (next > peak) {
          peak = next;
        }
        slot++;
      }
      out.add(
        BasalProfileExceedingRange(
          startMinutes: startMinutes,
          endMinutes: slot * basalProfileSlotMinutes,
          peakRateUph: peak,
        ),
      );
    }
    return out;
  }

  static String formatBasalProfileLimitExceededMessage(
    double maxBasalUph,
    List<BasalProfileExceedingRange> ranges,
  ) {
    if (ranges.isEmpty) {
      return basalProfileSetResultMessage(0x0b);
    }
    final maxText = InsulinDosageFormat.forDoseDisplay(maxBasalUph);
    final segments = ranges
        .map((range) {
          final start = _formatBasalClockMinutes(range.startMinutes);
          final end = _formatBasalClockMinutes(range.endMinutes);
          final rateText = InsulinDosageFormat.forDoseDisplay(range.peakRateUph);
          return '$start-$end 为 $rateText U/h';
        })
        .join('、');
    return '$segments，超过泵基础率上限 $maxText U/h';
  }

  static String _formatBasalClockMinutes(int minutes) {
    final safe = minutes.clamp(0, 24 * 60);
    final hour = safe ~/ 60;
    final minute = safe % 60;
    return '${hour.toString().padLeft(2, '0')}:'
        '${minute.toString().padLeft(2, '0')}';
  }

  static Uint8List buildBasalProfile48Payload(double unitsPerHour) {
    return buildBasalProfile48PayloadFromRates(
      List<double>.filled(basalProfileSegments, unitsPerHour),
    );
  }

  static Uint8List buildBasalProfile48PayloadFromRates(List<double> rates) {
    final p = Uint8List(basalProfileSegments * 2);
    for (var i = 0; i < basalProfileSegments; i++) {
      final rate = i < rates.length ? rates[i] : 0.0;
      PumpByteUtil.writeUint16Le(p, i * 2, encodeBasalProfileSlot(rate));
    }
    return p;
  }
}
