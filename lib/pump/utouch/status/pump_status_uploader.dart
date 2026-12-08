import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/save_pump_info_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';

import '../model/pump_basic_status.dart';
import '../model/pump_delivery_status.dart';
import '../status/pump_basal_segment_live_rate.dart';
import '../storage/pump_live_status_store.dart';
import '../sync/pump_reconnect_sync_session.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';

/// 联影泵状态 HTTP 上传（对齐 cgm_dev [PumpStatusMqttCoordinator] / MQTT PUMP_STATUS）。
abstract final class PumpStatusUploader {
  static const String _tag = 'PumpStatusUploader';

  static final Map<String, _Snapshot> _lastReported = {};

  /// 重连同步结束：上报一次完整泵状态。
  static Future<void> reportAfterReconnectSync({
    required String pumpSn,
    required String pumpMac,
    PumpBasicStatus? basicStatus,
    PumpDeliveryStatus? deliveryStatus,
  }) async {
    if (pumpSn.isEmpty) {
      return;
    }
    _updateLiveCache(pumpSn, basicStatus, deliveryStatus);
    var basic = basicStatus ?? await PumpLiveStatusStore.getBasicStatus(pumpSn);
    final delivery =
        deliveryStatus ?? await PumpLiveStatusStore.getDeliveryStatus(pumpSn);
    if (basic != null) {
      final liveBasal = await PumpLiveStatusStore.getCurrentBasal(pumpSn);
      if (liveBasal >= 0) {
        basic = PumpBasicStatus(
          currentBasalUnitsPerHour: liveBasal,
          batteryPercent: basic.batteryPercent,
          insulinRemainUnits: basic.insulinRemainUnits,
          dailyTotalUnits: basic.dailyTotalUnits,
        );
      }
    }
    if (basic == null && delivery == null) {
      LogUtil().logW(tag: _tag, msg: 'skip sync-finish savePumpInfo: no status');
      return;
    }
    LogUtil().logI(
      tag: _tag,
      msg: 'sync finished -> savePumpInfo sn=$pumpSn '
          'paused=${delivery?.paused ?? false}',
    );
    await _reportNow(
      pumpSn: pumpSn,
      pumpMac: pumpMac,
      basicStatus: basic,
      deliveryStatus: delivery,
    );
  }

  /// 连接期间收到基本状态（0x0a02）。
  static Future<void> onBasicStatusReceived({
    required String pumpSn,
    required String pumpMac,
    required PumpBasicStatus status,
    String? pumpTime,
  }) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await PumpLiveStatusStore.saveBasicStatus(
      pumpSn,
      status,
      updateCurrentBasal: false,
    );
    if (PumpReconnectSyncSession.instance.isCollecting) {
      return;
    }
    final liveBasal = await PumpLiveStatusStore.getCurrentBasal(pumpSn);
    final reportStatus = PumpBasicStatus(
      currentBasalUnitsPerHour:
          liveBasal >= 0 ? liveBasal : status.currentBasalUnitsPerHour,
      batteryPercent: status.batteryPercent,
      insulinRemainUnits: status.insulinRemainUnits,
      dailyTotalUnits: status.dailyTotalUnits,
    );
    await _maybeReportIfChanged(
      pumpSn: pumpSn,
      pumpMac: pumpMac,
      basicStatus: reportStatus,
      pumpTime: pumpTime,
    );
  }

  /// 连接期间收到输注状态（0x0303），非暂停/恢复边沿时按变化上报。
  static Future<void> onDeliveryStatusSnapshot({
    required String pumpSn,
    required String pumpMac,
    required PumpDeliveryStatus status,
    String? pumpTime,
  }) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await PumpLiveStatusStore.saveDeliveryStatus(pumpSn, status);
    if (PumpReconnectSyncSession.instance.isCollecting) {
      return;
    }
    await _maybeReportIfChanged(
      pumpSn: pumpSn,
      pumpMac: pumpMac,
      deliveryStatus: status,
      pumpTime: pumpTime,
    );
  }

  /// 连接期间收到 §5.10 基础率分段状态（0x02b3），按运行态更新当前基础率后上报。
  static Future<void> onBasalSegmentLiveRate({
    required String pumpSn,
    required String pumpMac,
  }) async {
    if (pumpSn.isEmpty) {
      return;
    }
    if (PumpReconnectSyncSession.instance.isCollecting) {
      return;
    }
    final basic = await PumpLiveStatusStore.getBasicStatus(pumpSn);
    final delivery = await PumpLiveStatusStore.getDeliveryStatus(pumpSn);
    await _maybeReportIfChanged(
      pumpSn: pumpSn,
      pumpMac: pumpMac,
      basicStatus: basic,
      deliveryStatus: delivery,
    );
  }

  /// 暂停/恢复等明确事件：立即上报。
  static Future<void> reportDeliveryStateNow({
    required String pumpSn,
    required String pumpMac,
    required PumpDeliveryStatus deliveryStatus,
    String? pumpTime,
  }) async {
    if (pumpSn.isEmpty) {
      return;
    }
    await PumpLiveStatusStore.saveDeliveryStatus(pumpSn, deliveryStatus);
    final basic = await PumpLiveStatusStore.getBasicStatus(pumpSn);
    LogUtil().logI(
      tag: _tag,
      msg: 'infusion event -> savePumpInfo '
          '${deliveryStatus.paused ? 'PAUSE' : 'RESUME'}',
    );
    await _reportNow(
      pumpSn: pumpSn,
      pumpMac: pumpMac,
      basicStatus: basic,
      deliveryStatus: deliveryStatus,
      pumpTime: pumpTime,
    );
  }

  static void clear(String pumpSn) {
    if (pumpSn.isNotEmpty) {
      _lastReported.remove(pumpSn);
    }
  }

  static void _updateLiveCache(
    String pumpSn,
    PumpBasicStatus? basicStatus,
    PumpDeliveryStatus? deliveryStatus,
  ) {
    if (basicStatus != null) {
      PumpLiveStatusStore.saveBasicStatus(
        pumpSn,
        basicStatus,
        updateCurrentBasal: false,
      );
    }
    if (deliveryStatus != null) {
      PumpLiveStatusStore.saveDeliveryStatus(pumpSn, deliveryStatus);
    }
  }

  static Future<void> _maybeReportIfChanged({
    required String pumpSn,
    required String pumpMac,
    PumpBasicStatus? basicStatus,
    PumpDeliveryStatus? deliveryStatus,
    String? pumpTime,
  }) async {
    if (PumpReconnectSyncSession.instance.isCollecting) {
      return;
    }
    final basic = basicStatus ?? await PumpLiveStatusStore.getBasicStatus(pumpSn);
    final delivery =
        deliveryStatus ?? await PumpLiveStatusStore.getDeliveryStatus(pumpSn);
    if (!_hasChanged(pumpSn, basic, delivery)) {
      return;
    }
    LogUtil().logI(tag: _tag, msg: 'pump status changed -> savePumpInfo sn=$pumpSn');
    await _reportNow(
      pumpSn: pumpSn,
      pumpMac: pumpMac,
      basicStatus: basic,
      deliveryStatus: delivery,
      pumpTime: pumpTime,
    );
  }

  static Future<void> _reportNow({
    required String pumpSn,
    required String pumpMac,
    PumpBasicStatus? basicStatus,
    PumpDeliveryStatus? deliveryStatus,
    String? pumpTime,
  }) async {
    if (pumpSn.isEmpty) {
      return;
    }
    // 未建立 BLE 会话时禁止用本地缓存误报（如亮屏重连失败、他机已占用泵）
    if (!await UtouchPumpChannel.instance.isSessionReady()) {
      LogUtil().logW(
        tag: _tag,
        msg: 'skip savePumpInfo: session not ready sn=$pumpSn',
      );
      return;
    }
    if (basicStatus == null && deliveryStatus == null) {
      return;
    }
    var effectiveBasic = basicStatus;
    if (effectiveBasic != null) {
      final resolved =
          await PumpBasalSegmentLiveRate.resolveDisplayRateForPump(pumpSn);
      if (resolved >= 0) {
        effectiveBasic = PumpBasicStatus(
          currentBasalUnitsPerHour: resolved,
          batteryPercent: effectiveBasic.batteryPercent,
          insulinRemainUnits: effectiveBasic.insulinRemainUnits,
          dailyTotalUnits: effectiveBasic.dailyTotalUnits,
        );
      }
    }
    _lastReported[pumpSn] = _Snapshot(effectiveBasic, deliveryStatus);
    final entity = await _buildEntity(
      pumpSn: pumpSn,
      basicStatus: effectiveBasic,
      deliveryStatus: deliveryStatus,
      pumpTime: pumpTime,
    );
    if (entity == null) {
      return;
    }
    await HttpRequestManager().savePumpInfo(entity);
  }

  static Future<SavePumpInfoEntity?> _buildEntity({
    required String pumpSn,
    PumpBasicStatus? basicStatus,
    PumpDeliveryStatus? deliveryStatus,
    String? pumpTime,
  }) async {
    final devices = await DBUtil().getBindDeviceList(
      categoryType: DeviceCategoryType.DEVICE_PUMP,
      status: '1',
    );
    BindDeviceData? device;
    for (final item in devices) {
      if (item.deviceSN == pumpSn) {
        device = item;
        break;
      }
    }
    if (device == null) {
      LogUtil().logW(tag: _tag, msg: 'buildEntity skip: bind device missing');
      return null;
    }

    final patient = await DBUtil().getSinglePatient();
    final pairingCode = await UtouchPumpHelper.readPairingCode(
      patient?.patientId ?? -1,
    );
    final extraInfo = UtouchPumpHelper.buildExtralInfo(pairingCode: pairingCode);

    final entity = SavePumpInfoEntity()
      ..manufacturer = _resolveManufacturer(
        device.equipmentType,
        device.manufacturer,
      )
      ..equipmentType = device.equipmentType
      ..communicationMethod = device.communicationMethod
      ..pumpSn = pumpSn
      ..pumpTime = pumpTime ?? MyDateUtil.formatyDateMdHmss(DateTime.now());

    if (basicStatus != null) {
      entity.battery = basicStatus.batteryPercent;
      entity.surplus = InsulinDosageFormat.toRemainingStorageDouble(
        basicStatus.insulinRemainUnits,
      );
      entity.basalRate = basicStatus.currentBasalUnitsPerHour;
    }
    if (deliveryStatus != null) {
      entity.pumpStatus =
          deliveryStatus.paused ? PumpState.PAUSE : PumpState.NORMAL;
    }

    if (extraInfo.isNotEmpty) {
      entity.extraInfo = extraInfo;
    }
    return entity;
  }

  static String? _resolveManufacturer(
    String equipmentType,
    String bindManufacturer,
  ) {
    if (equipmentType == EquipmentType.EQUIPMENT_UTOUCH_550S ||
        bindManufacturer.contains('联影')) {
      return 'lianying';
    }
    return 'lianying';
  }

  static bool _hasChanged(
    String pumpSn,
    PumpBasicStatus? basic,
    PumpDeliveryStatus? delivery,
  ) {
    final last = _lastReported[pumpSn];
    if (last == null) {
      return basic != null || delivery != null;
    }
    return !_basicEquals(last.basic, basic) ||
        !_deliveryEquals(last.delivery, delivery);
  }

  static bool _basicEquals(PumpBasicStatus? a, PumpBasicStatus? b) {
    if (identical(a, b)) {
      return true;
    }
    if (a == null || b == null) {
      return false;
    }
    return a.batteryPercent == b.batteryPercent &&
        _dosageEquals(a.currentBasalUnitsPerHour, b.currentBasalUnitsPerHour) &&
        _dosageEquals(a.insulinRemainUnits, b.insulinRemainUnits) &&
        _dosageEquals(a.dailyTotalUnits, b.dailyTotalUnits);
  }

  static bool _deliveryEquals(PumpDeliveryStatus? a, PumpDeliveryStatus? b) {
    if (identical(a, b)) {
      return true;
    }
    if (a == null || b == null) {
      return false;
    }
    return a.status == b.status && a.squareWaveSwitch == b.squareWaveSwitch;
  }

  static bool _dosageEquals(double left, double right) {
    return (left * 100).round() == (right * 100).round();
  }
}

class _Snapshot {
  _Snapshot(this.basic, this.delivery);

  final PumpBasicStatus? basic;
  final PumpDeliveryStatus? delivery;
}
