import 'dart:convert';
import 'dart:io';

import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/bind_pump_entity.dart';

class UtouchPumpHelper {
  UtouchPumpHelper._();

  static const String pumpPairCodeKey = 'pumpPairCode';

  /// 联影 uAP_550S 绑定落库与列表展示的默认设备名。
  static const String defaultEquipmentName = '联影550S';

  /// 「我的设备」目录中的默认联影泵条目（配置无联影型号时兜底）。
  static DeviceData defaultCatalogDevice({String? categoryName}) {
    return DeviceData(
      categoryType: DeviceCategoryType.DEVICE_PUMP,
      categoryName:
          (categoryName ?? '').trim().isNotEmpty
              ? categoryName!.trim()
              : DeviceCategoryName.DEVICE_PUMP_NAME,
      equipmentType: EquipmentType.EQUIPMENT_UTOUCH_550S,
      equipmentName: defaultEquipmentName,
      manufacturer: '联影',
      communicationMethod: '2',
    );
  }

  /// iOS 扫描「mac」实为 CBPeripheral UUID，不能当作泵 SN。
  static final RegExp _iosPeripheralUuid = RegExp(
    r'^[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}$',
    caseSensitive: false,
  );

  /// 广播 AD 0x24 解析出的硬件 SN（8~20 位字母数字，非 iOS peripheral UUID）。
  static bool isHardwarePumpSn(String? value) {
    final sn = (value ?? '').trim();
    if (sn.isEmpty || _iosPeripheralUuid.hasMatch(sn)) {
      return false;
    }
    if (sn.length < 8 || sn.length > 20) {
      return false;
    }
    if (sn.toUpperCase().contains('UAP')) {
      return false;
    }
    return RegExp(r'^[0-9A-Za-z]+$').hasMatch(sn);
  }

  static String normalizedHardwarePumpSn(String? value) {
    return isHardwarePumpSn(value) ? value!.trim() : '';
  }

  /// 本地 SQLite / LocalStorage 用的泵标识：优先硬件 SN，iOS 无 SN 时回退 peripheral UUID。
  static String resolveStorageSn(BindDeviceData device) {
    return resolveStorageSnFromParts(
      deviceSn: device.deviceSN,
      deviceMac: device.deviceMac,
    );
  }

  static String resolveStorageSnFromParts({
    required String? deviceSn,
    required String? deviceMac,
  }) {
    final hardware = normalizedHardwarePumpSn(deviceSn);
    if (hardware.isNotEmpty) {
      return hardware;
    }
    if (Platform.isIOS) {
      final mac = (deviceMac ?? '').trim();
      if (mac.isNotEmpty) {
        return mac;
      }
    }
    return (deviceSn ?? '').trim();
  }

  /// 设备目录/绑定记录中的联影泵设备名（兼容历史「胰岛素泵」）。
  static String catalogEquipmentName(String? equipmentType, String? equipmentName) {
    if (equipmentType == EquipmentType.EQUIPMENT_UTOUCH_550S) {
      return defaultEquipmentName;
    }
    return (equipmentName ?? '').trim();
  }

  /// 已绑定联影泵展示用设备名。
  static String resolveEquipmentName(BindDeviceData device) {
    if (!isUtouchPump(device)) {
      return device.equipmentName.trim();
    }
    final name = device.equipmentName.trim();
    if (name.isEmpty || name == '胰岛素泵') {
      return defaultEquipmentName;
    }
    return name;
  }

  /// 「我的 / 我的设备」列表主标题：优先显示 SN，否则显示设备名。
  /// 联影泵仍用硬件 SN 规则；CGM 等其它设备直接展示 [BindDeviceData.deviceSN]。
  static String deviceListPrimaryLabel(BindDeviceData device) {
    if (isUtouchPump(device)) {
      final sn = normalizedHardwarePumpSn(device.deviceSN);
      if (sn.isNotEmpty) {
        return sn;
      }
      // 本地 SN 占位等：允许非硬件规则 SN 直接展示。
      final rawSn = device.deviceSN.trim();
      if (rawSn.isNotEmpty) {
        return rawSn;
      }
      return resolveEquipmentName(device);
    }
    final sn = device.deviceSN.trim();
    if (sn.isNotEmpty) {
      return sn;
    }
    final equipmentName = device.equipmentName.trim();
    if (equipmentName.isNotEmpty) {
      return equipmentName;
    }
    return device.categoryName.trim();
  }

  /// iOS 无 SN 时按 deviceMac（peripheral UUID）判断是否已绑定。
  static Future<bool> isUtouchPumpBoundByMac(String? deviceMac) async {
    final mac = (deviceMac ?? '').trim();
    if (mac.isEmpty) {
      return false;
    }
    final all = await DBUtil().getBindDeviceList(
      categoryType: DeviceCategoryType.DEVICE_PUMP,
      status: '1',
    );
    return all.any(
      (d) => isUtouchPump(d) && (d.deviceMac ?? '').trim() == mac,
    );
  }

  /// 协议 3.4.2：1=成功，2=错 1 次可重试，3=错 2 次失败。
  static const int pairingSuccess = 1;
  static const int pairingWrongOnce = 2;
  static const int pairingWrongTwice = 3;

  static bool isPairingSuccess(int? result) => result == pairingSuccess;

  static bool isPairingFailure(int? result) =>
      result != null && result != pairingSuccess;

  /// 协议 3.4.2：错 2 次（result=3）视为配对码拒绝，需从「我的设备」隐藏。
  static bool isPairingCodeRejected(int? result) => result == pairingWrongTwice;

  static bool isUtouchPump(BindDeviceData device) {
    return device.communicationMethod == 2 &&
        device.equipmentType == EquipmentType.EQUIPMENT_UTOUCH_550S;
  }

  static String pairingCodeStorageKey(int patientId) {
    return '${LocalStorageKey.UTOUCH_PUMP_PAIRING_CODE_PREFIX}$patientId';
  }

  static String pairingBlockedStorageKey(int patientId) {
    return '${LocalStorageKey.UTOUCH_PUMP_PAIRING_BLOCKED_PREFIX}$patientId';
  }

  /// 按平台解析 BLE 连接地址：Android 用 pumpMac，iOS 用 btUniqueCode。
  static String resolveBluetoothAddress({
    String? pumpMac,
    String? btUniqueCode,
  }) {
    if (Platform.isAndroid) {
      return pumpMac ?? '';
    }
    if (Platform.isIOS) {
      return btUniqueCode ?? '';
    }
    return pumpMac ?? btUniqueCode ?? '';
  }

  static String buildExtralInfo({int? pairingCode}) {
    if (pairingCode == null || pairingCode <= 0) {
      return '';
    }
    return jsonEncode({pumpPairCodeKey: '$pairingCode'});
  }

  static int parsePairingCode(String? extralInfo) {
    if (extralInfo == null || extralInfo.isEmpty) {
      return 0;
    }
    try {
      final decoded = jsonDecode(extralInfo);
      if (decoded is Map) {
        return int.tryParse('${decoded[pumpPairCodeKey]}') ?? 0;
      }
    } catch (_) {}
    return 0;
  }

  /// 绑定/解绑 HTTP 请求：按平台填充 pumpMac、btUniqueCode、extralInfo。
  static void fillBindPumpBleFields(
    BindPumpEntity entity, {
    required String deviceMac,
    int? pairingCode,
    String? extralInfo,
  }) {
    if (deviceMac.isNotEmpty) {
      if (Platform.isAndroid) {
        entity.pumpMac = deviceMac;
      } else if (Platform.isIOS) {
        entity.btUniqueCode = deviceMac;
      }
    }
    final info = (extralInfo ?? '').isNotEmpty
        ? extralInfo
        : buildExtralInfo(pairingCode: pairingCode);
    if ((info ?? '').isNotEmpty) {
      entity.extralInfo = info;
    }
  }

  static Future<void> persistPairingCode(int patientId, int pairingCode) async {
    if (patientId <= 0 || pairingCode <= 0) {
      return;
    }
    if (await isPairingBlocked(patientId)) {
      return;
    }
    await LocalStorage.save(pairingCodeStorageKey(patientId), '$pairingCode');
  }

  static Future<void> clearPairingCode(int patientId) async {
    if (patientId <= 0) {
      return;
    }
    await LocalStorage.remove(pairingCodeStorageKey(patientId));
  }

  static Future<void> markPairingBlocked(int patientId) async {
    if (patientId <= 0) {
      return;
    }
    await LocalStorage.save(pairingBlockedStorageKey(patientId), '1');
  }

  static Future<void> clearPairingBlocked(int patientId) async {
    if (patientId <= 0) {
      return;
    }
    await LocalStorage.remove(pairingBlockedStorageKey(patientId));
  }

  static Future<bool> isPairingBlocked(int patientId) async {
    if (patientId <= 0) {
      return false;
    }
    return (await LocalStorage.get(pairingBlockedStorageKey(patientId)) ?? '') ==
        '1';
  }

  static Future<int> readPairingCode(int patientId, {String? extralInfo}) async {
    if (patientId > 0 && await isPairingBlocked(patientId)) {
      return 0;
    }
    if (patientId > 0) {
      final saved =
          await LocalStorage.get(pairingCodeStorageKey(patientId)) ?? '';
      final fromStorage = int.tryParse(saved) ?? 0;
      if (fromStorage > 0) {
        return fromStorage;
      }
    }
    return parsePairingCode(extralInfo);
  }

  /// 「我的」/「我的设备」列表：配对码错 2 次或本地无有效配对码时隐藏，绑定记录仍保留。
  /// SN 本地占位（status=3）无配对码也展示。
  static Future<bool> shouldShowInMineDeviceList(BindDeviceData device) async {
    if (device.categoryType == DeviceCategoryType.DEVICE_PUMP) {
      if (!isUtouchPump(device)) {
        return false;
      }
      if (device.status == '3') {
        return true;
      }
      if (await isPairingBlocked(device.patientId)) {
        return false;
      }
      final code = await readPairingCode(device.patientId);
      return code > 0;
    }
    return true;
  }

  /// 泵 Tab 内是否展示实时数据。配对失败 / SN 占位时 Tab 可保留，但清空数据展示。
  static Future<bool> shouldDisplayPumpData(BindDeviceData device) async {
    if (device.status == '3') {
      return false;
    }
    return shouldShowInMineDeviceList(device);
  }
}
