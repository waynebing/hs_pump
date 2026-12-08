import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';

/// 泵绑定时间：绑定成功后仅处理该时刻及之后的数据（对齐 cgm_dev [PumpBindTimeHelper]）。
///
/// 优先级：本地 [BindDevice.bindTime]（登录时由患者接口 `pumpStudyInfo.studyStartTime` 写入）
/// → LocalStorage 缓存。新绑泵时写入当前时刻；重装后从服务端绑泵时间恢复，不再用 sessionReady 时刻覆盖。
abstract final class PumpBindTimeHelper {
  static const String _tag = 'PumpBindTimeHelper';
  /// LocalStorage 绑泵时刻；前缀 `utouch_` 为历史命名，按 pumpSN 隔离，贴敷泵/联影泵共用。
  static const String _keyBindMsPrefix = 'utouch_pump_bind_ms_v1_';
  static const bool _enforceBindTimeFilter = true;

  static String _bindKey(String pumpSn) => '$_keyBindMsPrefix$pumpSn';

  /// 连泵 / 同步前：用 DB 或已有缓存对齐绑泵时间，**不会**误写为当前时刻。
  static Future<void> ensureBindTimeCached(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await resolveBindTimeMs(pumpSn);
  }

  /// 登录或患者信息同步后，用服务端绑泵时间种子化（不覆盖本地已记录的更晚绑泵时刻）。
  /// 返回 true 表示已切换绑定期次并清本地泵库。
  static Future<bool> seedFromServerBindTime(
    String pumpSn,
    String bindTimeText,
  ) async {
    if (pumpSn.isEmpty || bindTimeText.trim().isEmpty) {
      return false;
    }
    final serverMs = PumpDateUtils.parseRecordEpochMs(bindTimeText);
    if (serverMs <= 0) {
      return false;
    }
    final localMs = await _readLocalBindMs(pumpSn);
    if (localMs <= 0 || serverMs > localMs) {
      await prepareLocalHistoryForBindSession(
        pumpSn,
        newBindEpochMs: serverMs,
      );
      await _writeLocalBindMs(pumpSn, serverMs);
      return true;
    }
    return false;
  }

  /// 新绑泵 / 二次绑泵 / 登出后再登录：丢弃该 SN 上一绑定期次的本地泵历史。
  /// 返回 true 表示已清本地泵库。
  static Future<bool> prepareLocalHistoryForBindSession(
    String pumpSn, {
    required int newBindEpochMs,
  }) async {
    if (pumpSn.isEmpty || newBindEpochMs <= 0) {
      return false;
    }
    final localMs = await _readLocalBindMs(pumpSn);
    if (localMs <= 0 || newBindEpochMs > localMs) {
      await clearLocalPumpHistory(pumpSn);
      return true;
    }
    return false;
  }

  /// 解绑、登出或绑定期次切换：清除该 SN 的本地泵基础信息、基础率、大剂量（SQLite）。
  /// 联影泵 index/临时大剂量 LocalStorage 由 [UtouchPumpLocalStorage] 单独清理。
  static Future<void> clearLocalPumpHistory(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await DBUtil().deletePumpBaseInfo(pumpSn);
    await DBUtil().deletePumpBasal(pumpSn);
    await DBUtil().deletePumpBolus(pumpSn);
    await DBUtil().deletePumpAlert(pumpSn);
    LogUtil().logI(tag: _tag, msg: 'clearLocalPumpHistory sn=$pumpSn');
  }

  /// 用户在 APP 内新绑泵：绑泵时刻写入缓存（与 [BindDevice.bindTime] 一致）。
  static Future<void> saveBindTimeOnNewBind(
    String pumpSn, {
    String? bindTimeText,
    int? epochMs,
  }) async {
    if (pumpSn.isEmpty) {
      return;
    }
    var ms = epochMs ?? 0;
    if (ms <= 0 && bindTimeText != null && bindTimeText.trim().isNotEmpty) {
      ms = PumpDateUtils.parseRecordEpochMs(bindTimeText);
    }
    ms = ms > 0 ? ms : DateTime.now().millisecondsSinceEpoch;
    await _writeLocalBindMs(pumpSn, ms);
  }

  /// 兼容旧调用：等同 [ensureBindTimeCached]，不再写入「现在」。
  static Future<void> saveBindTimeMs(String pumpSn) async {
    await ensureBindTimeCached(pumpSn);
  }

  static Future<void> clearBindTimeMs(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await LocalStorage.save(_bindKey(pumpSn), '0');
  }

  /// 解析绑泵 epoch ms：DB [BindDevice.bindTime] 与 LocalStorage 取**较晚**者（当前绑定时刻）。
  static Future<int> resolveBindTimeMs(String pumpSn) async {
    if (!_enforceBindTimeFilter || pumpSn.isEmpty) {
      return 0;
    }
    final dbMs = await _resolveBindTimeFromDb(pumpSn);
    final localMs = await _readLocalBindMs(pumpSn);

    if (dbMs > 0 && localMs > 0) {
      final resolved = dbMs > localMs ? dbMs : localMs;
      if (resolved != localMs) {
        await _writeLocalBindMs(pumpSn, resolved);
      }
      return resolved;
    }
    if (dbMs > 0) {
      await _writeLocalBindMs(pumpSn, dbMs);
      return dbMs;
    }
    return localMs;
  }

  /// 删除本地库中绑泵时刻之前的泵数据（二次绑定时泵内仍含前任用户历史）。
  static Future<void> purgeLocalRecordsBeforeBind(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return;
    }
    final bindMs = await resolveBindTimeMs(pumpSn);
    if (bindMs <= 0) {
      return;
    }
    await DBUtil().deletePumpBasalEndingBefore(pumpSn, bindMs);
    await DBUtil().deletePumpBolusMeasureBefore(pumpSn, bindMs);
  }

  /// 基础率/大剂量落库时间下界：绑泵时刻起；无绑泵时间则返回 0（不截断）。
  static Future<int> persistWindowStartMs(String pumpSn) async {
    if (!_enforceBindTimeFilter || pumpSn.isEmpty) {
      return 0;
    }
    return resolveBindTimeMs(pumpSn);
  }

  static Future<int> chartWindowStartMs(
    String pumpSn,
    int nowMs,
    int windowMs,
  ) async {
    var from = nowMs - windowMs;
    if (!_enforceBindTimeFilter) {
      return from;
    }
    final bindMs = await resolveBindTimeMs(pumpSn);
    if (bindMs > 0) {
      from = from > bindMs ? from : bindMs;
    }
    return from;
  }

  static Future<bool> isOnOrAfterBind(String pumpSn, int eventEpochMs) async {
    if (!_enforceBindTimeFilter) {
      return eventEpochMs > 0;
    }
    if (eventEpochMs <= 0) {
      return false;
    }
    final bindMs = await resolveBindTimeMs(pumpSn);
    if (bindMs <= 0) {
      return true;
    }
    return eventEpochMs >= bindMs;
  }

  /// 基础率段绑泵后是否仍有展示区间（与落库 [PumpBasalSegmentRecordPersist] 按分钟对齐一致）。
  static bool isBasalSegmentVisibleAfterBind(int bindMs, int segmentEndMs) {
    if (!_enforceBindTimeFilter || bindMs <= 0) {
      return true;
    }
    if (segmentEndMs <= 0) {
      return true;
    }
    final bindMinute = PumpDateUtils.truncateEpochToMinute(bindMs);
    final endMinute = PumpDateUtils.truncateEpochToMinute(segmentEndMs);
    return endMinute >= bindMinute;
  }

  /// 大剂量是否在绑泵后（与 [DBUtil.deletePumpBolusMeasureBefore] 按分钟对齐一致）。
  static bool isBolusVisibleAfterBind(int bindMs, int measureMs) {
    if (!_enforceBindTimeFilter || bindMs <= 0) {
      return true;
    }
    if (measureMs <= 0) {
      return true;
    }
    final bindMinute = PumpDateUtils.truncateEpochToMinute(bindMs);
    final measureMinute = PumpDateUtils.truncateEpochToMinute(measureMs);
    return measureMinute >= bindMinute;
  }

  static Future<int> _resolveBindTimeFromDb(String pumpSn) async {
    final devices = await DBUtil().getBindDeviceList(
      categoryType: DeviceCategoryType.DEVICE_PUMP,
      status: '1',
    );
    for (final device in devices) {
      if (device.deviceSN != pumpSn) {
        continue;
      }
      final bindTime = device.bindTime.trim();
      if (bindTime.isEmpty) {
        continue;
      }
      final ms = PumpDateUtils.parseRecordEpochMs(bindTime);
      if (ms > 0) {
        return ms;
      }
    }
    return 0;
  }

  static Future<int> _readLocalBindMs(String pumpSn) async {
    final raw = await LocalStorage.get(_bindKey(pumpSn));
    if (raw == null || raw.isEmpty) {
      return 0;
    }
    return int.tryParse(raw) ?? 0;
  }

  static Future<void> _writeLocalBindMs(String pumpSn, int epochMs) async {
    if (epochMs <= 0) {
      return;
    }
    await LocalStorage.save(_bindKey(pumpSn), '$epochMs');
  }
}
