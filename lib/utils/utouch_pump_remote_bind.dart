import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/bind_pump_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/common/storage/pump_bind_time_helper.dart';
import 'package:ecare_health_flutter/pump/utouch/storage/utouch_pump_local_storage.dart';
import 'package:ecare_health_flutter/pump/utouch/utouch_pump_service.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_connection_coordinator.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:drift/drift.dart' as drift;
import 'package:flutter/widgets.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';

/// 联影泵 HTTP 绑定 + 本地正式落库（无页面跳转）。
///
/// 供 SN 待绑定流程在配对成功后调用；原有 [MyDeviceLogic.bindUtouchPumpDevice]
/// 仍可走自己的 UI 收尾，互不影响。
class UtouchPumpRemoteBind {
  UtouchPumpRemoteBind._();

  static const String _tag = 'UtouchPumpRemoteBind';

  /// 调用 `/pump/bind` 成功后写入 `status=1` 并恢复自动重连。
  static Future<bool> bindAfterPairing({
    required String pumpSN,
    required String pumpMac,
    required int pairingCode,
  }) async {
    // 配对弹窗刚关闭时立即弹 EasyLoading / 刷新页面，易触发
    // `_dependents.isEmpty`（键盘 MediaQuery 与 Overlay 交错卸载）。
    FocusManager.instance.primaryFocus?.unfocus();
    await Future<void>.delayed(const Duration(milliseconds: 160));

    final bool hasNetwork = await NetUtils.isNetWorkConnected();
    if (!hasNetwork) {
      ToastUtil.showToast(NetworkTips.NET_NOT_CONNECTED);
      return false;
    }

    final patient = await DBUtil().getSinglePatient();
    final int patientId = patient?.patientId ?? -1;
    final bindTime = MyDateUtil.formatyDateMdHmss(DateTime.now());
    final storageSn = UtouchPumpHelper.resolveStorageSnFromParts(
      deviceSn: pumpSN,
      deviceMac: pumpMac,
    );
    if (storageSn.isNotEmpty) {
      await PumpBindTimeHelper.saveBindTimeOnNewBind(
        storageSn,
        bindTimeText: bindTime,
      );
    }

    final BindPumpEntity bindPump = BindPumpEntity()
      ..pumpSn = pumpSN
      ..bindTime = bindTime
      ..equipmentType = EquipmentType.EQUIPMENT_UTOUCH_550S
      ..operatType = 1;
    if (patientId != -1) {
      bindPump.patientId = patientId;
    }
    UtouchPumpHelper.fillBindPumpBleFields(
      bindPump,
      deviceMac: pumpMac,
      pairingCode: pairingCode,
    );

    EasyLoading.show();
    final ResultBean ret =
        await HttpRequestManager().bindPumpDevice(<BindPumpEntity>[bindPump]);
    EasyLoading.dismiss();
    if (!ret.isSuccess()) {
      ToastUtil.showToast(ret.message ?? '设备绑定失败');
      LogUtil().logE(tag: _tag, msg: 'bind failed: ${ret.message}');
      return false;
    }

    await DBUtil().deleteBindDevice('', DeviceCategoryType.DEVICE_PUMP);
    await DBUtil().insertBindDevice(
      BindDeviceCompanion.insert(
        patientId: patientId,
        deviceSN: storageSn,
        categoryName: DeviceCategoryName.DEVICE_PUMP_NAME,
        categoryType: DeviceCategoryType.DEVICE_PUMP,
        equipmentName: UtouchPumpHelper.defaultEquipmentName,
        manufacturer: '联影',
        equipmentType: EquipmentType.EQUIPMENT_UTOUCH_550S,
        communicationMethod: 2,
        bindTime: bindTime,
        status: drift.Value('1'),
        deviceMac: drift.Value(pumpMac),
        needUpload: const drift.Value(false),
      ),
    );
    await UtouchPumpHelper.clearPairingBlocked(patientId);
    await UtouchPumpHelper.persistPairingCode(patientId, pairingCode);
    await UtouchPumpLocalStorage.clearForPump(storageSn);
    await DBUtil().deletePumpBasal(storageSn);
    await DBUtil().deletePumpBolus(storageSn);

    // 等 EasyLoading dismiss 动画结束再刷新页面，避免 Overlay dependents 断言。
    await Future<void>.delayed(const Duration(milliseconds: 50));
    EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
    EventBus().emit(EventBusName.REFRESH_DATA_PAGE);

    if (UtouchPumpChannel.instance.isNativeSupported) {
      UtouchPumpConnectionCoordinator.instance.resumeAutoReconnect();
      UtouchPumpConnectionCoordinator.instance.installEventHandler();
      await UtouchPumpConnectionCoordinator.instance.ensureConnectedIfBound(
        reason: 'snRemoteBind',
        bypassThrottle: true,
      );
      await UtouchPumpService.instance.recoverDataSyncAfterBind(
        pumpSn: storageSn,
        pumpMac: pumpMac,
        pairingCode: pairingCode,
      );
    }

    ToastUtil.showToast('设备绑定成功');
    LogUtil().logI(
      tag: _tag,
      msg: 'bind ok sn=$storageSn mac=$pumpMac',
    );
    return true;
  }
}
