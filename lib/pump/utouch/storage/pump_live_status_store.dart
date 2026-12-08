import 'dart:convert';

import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';

import 'package:ecare_health_flutter/pump/common/model/pump_basal_profile.dart';
import '../model/pump_basal_segment_status.dart';
import '../model/pump_basic_status.dart';
import '../model/pump_delivery_status.dart';
import '../model/pump_parser_support_models.dart';
import '../model/pump_wall_time.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';

/// 泵实时状态缓存（对齐 cgm_dev [PumpLiveStatusCache]）。
abstract final class PumpLiveStatusStore {
  static const String _keyPrefix = 'utouch_pump_live_v1_';

  static String _key(String pumpSn, String field) => '$_keyPrefix${pumpSn}_$field';

  static Future<void> saveBasicStatus(
    String pumpSn,
    PumpBasicStatus status, {
    bool updateCurrentBasal = true,
  }) async {
    if (pumpSn.isEmpty) {
      return;
    }
    final json = jsonEncode({
      'basal': status.currentBasalUnitsPerHour,
      'battery': status.batteryPercent,
      'remain': status.insulinRemainUnits,
      'daily': status.dailyTotalUnits,
    });
    await LocalStorage.save(_key(pumpSn, 'basic'), json);
    if (updateCurrentBasal && status.currentBasalUnitsPerHour >= 0) {
      await saveCurrentBasal(pumpSn, status.currentBasalUnitsPerHour);
    }
  }

  static Future<PumpBasicStatus?> getBasicStatus(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return null;
    }
    final raw = await LocalStorage.get(_key(pumpSn, 'basic'));
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return PumpBasicStatus(
        currentBasalUnitsPerHour: (map['basal'] as num?)?.toDouble() ?? 0,
        batteryPercent: (map['battery'] as num?)?.toInt() ?? 0,
        insulinRemainUnits: (map['remain'] as num?)?.toDouble() ?? 0,
        dailyTotalUnits: (map['daily'] as num?)?.toDouble() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveBasalProfile(String pumpSn, PumpBasalProfile profile) async {
    if (pumpSn.isEmpty || profile.segmentsUnitsPerHour.isEmpty) {
      return;
    }
    await LocalStorage.save(
      _key(pumpSn, 'profile'),
      jsonEncode(profile.segmentsUnitsPerHour),
    );
  }

  static Future<PumpBasalProfile?> getBasalProfile(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return null;
    }
    final raw = await LocalStorage.get(_key(pumpSn, 'profile'));
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final list = (jsonDecode(raw) as List<dynamic>)
          .map((e) => (e as num).toDouble())
          .toList();
      if (list.length < PumpBasalProfile.segmentCount) {
        return null;
      }
      return PumpBasalProfile(list);
    } catch (_) {
      return null;
    }
  }

  static Future<void> savePresetBolus(
    String pumpSn,
    PumpPresetBolusConfig config,
  ) async {
    if (pumpSn.isEmpty || config.meals.isEmpty) {
      return;
    }
    await LocalStorage.save(
      _key(pumpSn, 'presetBolus'),
      jsonEncode({
        'meals': config.meals
            .map(
              (m) => {
                'total': m.totalUnits,
                'square': m.squareUnits,
                'durationMin': m.durationMinutes,
                'type': m.type,
              },
            )
            .toList(),
      }),
    );
  }

  static Future<PumpPresetBolusConfig?> getPresetBolus(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return null;
    }
    final raw = await LocalStorage.get(_key(pumpSn, 'presetBolus'));
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final list = map['meals'] as List<dynamic>?;
      if (list == null || list.isEmpty) {
        return null;
      }
      final meals = <PumpPresetBolusMeal>[];
      for (var i = 0; i < list.length && i < PumpPresetBolusConfig.mealNames.length; i++) {
        final item = list[i] as Map<String, dynamic>;
        meals.add(
          PumpPresetBolusMeal(
            name: PumpPresetBolusConfig.mealNames[i],
            totalUnits: (item['total'] as num?)?.toDouble() ?? 0,
            squareUnits: (item['square'] as num?)?.toDouble() ?? 0,
            durationMinutes: (item['durationMin'] as num?)?.toInt() ??
                (item['duration30'] as num?)?.toInt() ??
                0,
            type: (item['type'] as num?)?.toInt() ?? 0,
          ),
        );
      }
      if (meals.isEmpty) {
        return null;
      }
      return PumpPresetBolusConfig(
        setOptionsFlag: 0,
        setResultFlag: 0,
        meals: meals,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveDeliveryStatus(
    String pumpSn,
    PumpDeliveryStatus status,
  ) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await LocalStorage.save(
      _key(pumpSn, 'delivery'),
      jsonEncode({
        'status': status.status,
        'sq': status.squareWaveSwitch,
      }),
    );
  }

  static Future<PumpDeliveryStatus?> getDeliveryStatus(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return null;
    }
    final raw = await LocalStorage.get(_key(pumpSn, 'delivery'));
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return PumpDeliveryStatus(
        status: (map['status'] as num?)?.toInt() ?? 0,
        squareWaveSwitch: (map['sq'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveCurrentBasal(String pumpSn, double rate) async {
    if (pumpSn.isEmpty || rate < 0) {
      return;
    }
    await LocalStorage.save(
      _key(pumpSn, 'currentBasal'),
      InsulinDosageFormat.forStorage(rate),
    );
  }

  /// §0x0264 备用：写入电量/药量/日总量/当前基础率（当前未启用权威模式）。
  static Future<void> applyAuthoritativeLiveStatus(
    String pumpSn,
    PumpBasicStatus status,
  ) async {
    await saveBasicStatus(
      pumpSn,
      status,
      updateCurrentBasal: status.currentBasalUnitsPerHour >= 0,
    );
  }

  /// 补充层：更新当前基础率，并同步 patch 已缓存的 basicStatus（若存在）。
  static Future<void> patchCurrentBasal(String pumpSn, double rate) async {
    if (pumpSn.isEmpty || rate < 0) {
      return;
    }
    await saveCurrentBasal(pumpSn, rate);
    final basic = await getBasicStatus(pumpSn);
    if (basic == null) {
      return;
    }
    await saveBasicStatus(
      pumpSn,
      PumpBasicStatus(
        currentBasalUnitsPerHour: rate,
        batteryPercent: basic.batteryPercent,
        insulinRemainUnits: basic.insulinRemainUnits,
        dailyTotalUnits: basic.dailyTotalUnits,
      ),
    );
  }

  static Future<double> getCurrentBasal(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return -1;
    }
    final raw = await LocalStorage.get(_key(pumpSn, 'currentBasal'));
    if (raw == null || raw.isEmpty) {
      return -1;
    }
    return double.tryParse(raw) ?? -1;
  }

  static Future<void> saveBasalSegmentLiveStatus(
    String pumpSn,
    PumpBasalSegmentStatus status,
  ) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await LocalStorage.save(
      _key(pumpSn, 'basalSegmentLive'),
      jsonEncode(_encodeBasalSegmentStatus(status)),
    );
  }

  static Future<PumpBasalSegmentStatus?> getBasalSegmentLiveStatus(
    String pumpSn,
  ) async {
    if (pumpSn.isEmpty) {
      return null;
    }
    final raw = await LocalStorage.get(_key(pumpSn, 'basalSegmentLive'));
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      return _decodeBasalSegmentStatus(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic> _encodeBasalSegmentStatus(
    PumpBasalSegmentStatus status,
  ) =>
      {
        'start': _encodeWall(status.startTime),
        'type': status.recordType,
        'rate': status.rateUnitsPerHour,
        'percent': status.percent,
        'run': status.runStatus,
        'end': _encodeWall(status.endTime),
      };

  static PumpBasalSegmentStatus _decodeBasalSegmentStatus(
    Map<String, dynamic> map,
  ) =>
      PumpBasalSegmentStatus(
        startTime: _decodeWall(map['start'] as Map<String, dynamic>?),
        recordType: (map['type'] as num?)?.toInt() ?? 0,
        rateUnitsPerHour: (map['rate'] as num?)?.toDouble() ?? 0,
        percent: (map['percent'] as num?)?.toInt() ?? 0,
        runStatus: (map['run'] as num?)?.toInt() ?? 0,
        endTime: _decodeWall(map['end'] as Map<String, dynamic>?),
      );

  static Map<String, dynamic> _encodeWall(PumpWallTime wall) => {
        'y': wall.yearByte,
        'mo': wall.month,
        'd': wall.day,
        'h': wall.hour,
        'mi': wall.minute,
        's': wall.second,
      };

  static PumpWallTime _decodeWall(Map<String, dynamic>? map) {
    if (map == null) {
      return PumpWallTime(0, 0, 0, 0, 0, 0);
    }
    return PumpWallTime(
      (map['y'] as num?)?.toInt() ?? 0,
      (map['mo'] as num?)?.toInt() ?? 0,
      (map['d'] as num?)?.toInt() ?? 0,
      (map['h'] as num?)?.toInt() ?? 0,
      (map['mi'] as num?)?.toInt() ?? 0,
      (map['s'] as num?)?.toInt() ?? 0,
    );
  }

  /// 清除 §5.10 维护的当前基础率（未运行/暂停段时界面展示 --）。
  static Future<void> clearCurrentBasal(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await LocalStorage.save(_key(pumpSn, 'currentBasal'), '');
  }

  static Future<void> clearForPump(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return;
    }
    for (final field in [
      'basic',
      'profile',
      'presetBolus',
      'delivery',
      'currentBasal',
      'basalSegmentLive',
    ]) {
      await LocalStorage.save(_key(pumpSn, field), '');
    }
  }
}
