import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:drift/drift.dart' as drift;

/// 联影泵「仅 SN 本地占位」绑定（尚未 BLE / HTTP）。
///
/// 与正式绑定隔离：使用 [pendingStatus]，无 `deviceMac`、无配对码。
/// 原有 `status=1` 连接 / 重连逻辑不会处理该状态。
class UtouchPumpSnLocalBind {
  UtouchPumpSnLocalBind._();

  static const String _tag = 'UtouchPumpSnLocalBind';

  /// 本地 SN 占位：数据页可显示泵 Tab，但未完成服务端绑定。
  static const String pendingStatus = '3';

  static bool isPendingSnBind(BindDeviceData device) {
    return UtouchPumpHelper.isUtouchPump(device) &&
        device.status == pendingStatus;
  }

  static bool isTabVisibleStatus(String? status) {
    return status == '1' || status == '2' || status == pendingStatus;
  }

  static Future<BindDeviceData?> findPending() async {
    final all = await DBUtil()
        .getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_PUMP);
    for (final d in all) {
      if (isPendingSnBind(d)) return d;
    }
    return null;
  }

  /// 仅写本地占位行；不扫 BLE、不调 HTTP、不写配对码。SN 不做格式限制。
  static Future<bool> savePendingBySn(String rawSn) async {
    final sn = rawSn.trim();
    if (sn.isEmpty) {
      LogUtil().logW(tag: _tag, msg: 'empty sn');
      return false;
    }

    final patient = await DBUtil().getSinglePatient();
    final int patientId = patient?.patientId ?? -1;
    final bindTime = DateTime.now().toIso8601String();

    // 清空既有泵绑定，避免与正式绑定 / 旧占位并存。
    await DBUtil().deleteBindDevice('', DeviceCategoryType.DEVICE_PUMP);
    // 占位阶段不沿用旧配对码，泵页搜连后重新输入。
    await UtouchPumpHelper.clearPairingCode(patientId);
    await UtouchPumpHelper.clearPairingBlocked(patientId);

    final companion = BindDeviceCompanion.insert(
      patientId: patientId,
      deviceSN: sn,
      categoryName: DeviceCategoryName.DEVICE_PUMP_NAME,
      categoryType: DeviceCategoryType.DEVICE_PUMP,
      equipmentName: UtouchPumpHelper.defaultEquipmentName,
      manufacturer: '联影',
      equipmentType: EquipmentType.EQUIPMENT_UTOUCH_550S,
      communicationMethod: 2,
      bindTime: bindTime,
      status: drift.Value(pendingStatus),
      deviceMac: const drift.Value(''),
      needUpload: const drift.Value(false),
    );
    await DBUtil().insertBindDevice(companion);
    LogUtil().logI(tag: _tag, msg: 'saved pending sn=$sn patientId=$patientId');
    return true;
  }
}
