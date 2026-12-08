import 'dart:async';

import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:ecare_health_flutter/channels/ble_channel.dart';
import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/eaglenos/eaglenos_cgm_operator.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/common/storage/pump_bind_time_helper.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';
import 'package:ecare_health_flutter/pump/utouch/storage/utouch_pump_local_storage.dart';
import 'package:ecare_health_flutter/ui/bgm_glucose/bgm_glucose_logic.dart';
import 'package:ecare_health_flutter/ui/biochemical/biochemical_logic.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_connection_coordinator.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:get/get.dart';
import 'package:drift/drift.dart' as drift;

//设备绑定/删除工具类
class DeviceOperatorUtils {
  static final String TAG = 'DeviceOperatorUtils';

  //删除生化分析仪
  static Future<void> deleteAnalyzerDevice(BindDeviceData bindDevice) async {
    Get.delete<BiochemicalLogic>(force: true);
    Get.delete<BgmGlucoseLogic>(force: true);
    if(BleChannel().connectDeviceMap.containsKey(bindDevice.deviceMac ?? '')) {
      BleChannel().connectDeviceMap.remove(bindDevice.deviceMac ?? '');
    }
    if(BleChannel().connectDeviceMap.isEmpty) {
      BleChannel().stopScan();
    }
    Map<String, String> params = {};
    params['bluetoothName'] = bindDevice.deviceName ?? '';
    params['macAddress'] = bindDevice.deviceMac ?? '';
    BleChannel().disconnectBle(params);
    BleChannel().clearAnalyzerCache();
    BleChannel().releaseBle(params);

    //解绑成功, 删除该设备
    await DBUtil().deleteBindDevice('', bindDevice.categoryType);
    //通知我的设备界面刷新
    EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
    //通知数据界面刷新
    EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
    LogUtil().logE(tag: TAG, msg: 'unbind analyzer, refresh page');
  }

  //删除胰岛素泵（解绑/移除绑定关系；联影泵清本地泵库并隐藏 Tab，对齐 CGM [deleteCGMDevice]）
  static Future<void> deletePumpDevice(BindDeviceData bindDevice) async {
    if (UtouchPumpHelper.isUtouchPump(bindDevice)) {
      if (UtouchPumpChannel.instance.isNativeSupported) {
        await UtouchPumpConnectionCoordinator.instance.releaseAfterUnbind();
      }
      final sn = bindDevice.deviceSN;
      if (sn.isNotEmpty) {
        await PumpBindTimeHelper.clearLocalPumpHistory(sn);
        await UtouchPumpLocalStorage.clearForPump(sn);
        await PumpBindTimeHelper.clearBindTimeMs(sn);
      }
      await UtouchPumpHelper.clearPairingCode(bindDevice.patientId);
      await UtouchPumpHelper.clearPairingBlocked(bindDevice.patientId);
    }
    await DBUtil().deleteBindDevice('', bindDevice.categoryType);
    //通知我的设备界面刷新
    EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
    //通知数据界面刷新,隐藏胰岛素泵Tab
    EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
    LogUtil().logE(tag: TAG, msg: 'unbind pump, refresh page');
  }

  //删除CGM
  static Future<void> deleteCGMDevice(BindDeviceData bindDevice) async {
    await DBUtil().deleteBindDevice(bindDevice.deviceSN, bindDevice.categoryType);
    //清空报告信息
    await LocalStorage.save(LocalStorageKey.REPORT_IMAGE_KEY, '');
    await LocalStorage.save(LocalStorageKey.CGM_SN_KEY, '');
    await LocalStorage.save(LocalStorageKey.CGM_DATA_COUNT_KEY, '0');
    await LocalStorage.save(LocalStorageKey.CGM_REPORT_TIME_KEY, '');

    final String oldCgmSn = bindDevice.deviceSN;
    if (oldCgmSn.isNotEmpty) {
      await LocalStorage.remove('${LocalStorageKey.NFC_REALTIME_GLUCOSE_ABNORMAL_COUNT}_$oldCgmSn');
      await LocalStorage.remove('${LocalStorageKey.NFC_REALTIME_GLUCOSE_ABNORMAL_TIME}_$oldCgmSn');
    }

    HSPatientModelData? patient =  await DBUtil().getSinglePatient();
    // 与绑定对称：解绑时同步 AI 用户 isDeviceBound=false（失败仅打日志，不阻断本地清理）
    HttpRequestManager().unBindCGMDeviceToAI(bindDevice.deviceSN, patient);
    if(patient != null) {
      if(patient.sensorType == SensorType.LIBRE2_TYPE) {
        //停止Libre2重连服务
        BleChannel().stopConnectLibre2Timer();
        final String bluetoothName = await LocalStorage.get(LocalStorageKey.LIBRE2_BLE_NAME) ?? '';
        final String macAddress = await LocalStorage.get(LocalStorageKey.LIBRE2_MAC_ADDRESS) ?? '';

        if (bluetoothName.isNotEmpty && macAddress.isNotEmpty) {
          final Map<String, String> deviceMap = {
            'bluetoothName': bluetoothName,
            'macAddress': macAddress,
          };
          await BleChannel().releaseLibre2Ble(deviceMap);
        }

        await LocalStorage.save(LocalStorageKey.LIBRE2_BLE_NAME, '');
        await LocalStorage.save(LocalStorageKey.LIBRE2_AUTH_KEY, '');
        await LocalStorage.save(LocalStorageKey.LIBRE2_MAC_ADDRESS, '');
        await LocalStorage.save(LocalStorageKey.NFC_TAG_ID, '');
        await LocalStorage.save(LocalStorageKey.NFC_CALIBRATION, '');
      } else if(patient.sensorType == SensorType.EAGLENOS_TYPE) {
        final String bluetoothName = await LocalStorage.get(LocalStorageKey.EAGLENOS_BLE_NAME) ?? '';
        final String macAddress = await LocalStorage.get(LocalStorageKey.EAGLENOS_MAC_ADDRESS) ?? '';
        if (bluetoothName.isNotEmpty && macAddress.isNotEmpty) {
          if(BleChannel().connectDeviceMap.containsKey(macAddress)) {
            BleChannel().connectDeviceMap.remove(macAddress);
          }
          if(BleChannel().connectDeviceMap.isEmpty) {
            BleChannel().stopScan();
          }
          final Map<String, String> deviceMap = {
            'bluetoothName': bluetoothName,
            'macAddress': macAddress,
          };
          BleChannel().disconnectCgmBle(deviceMap: deviceMap);
          BleChannel().clearCgmCache();
          await BleChannel().releaseCgmBle(deviceMap);
        }
        await LocalStorage.save(LocalStorageKey.EAGLENOS_BLE_NAME, '');
        await LocalStorage.save(LocalStorageKey.EAGLENOS_MAC_ADDRESS, '');
        EaglenosCgmOperator.instance.readHistoricalGlucoseFinish([]);
      }
      HSPatientModelCompanion companion = patient
          .copyWith(
          cgmSn: '',
          cgmStartTime: '',
          cgmStudyStatus: 0,
          cgmDataOffset: 0, cgmStatus: drift.Value(0), sensorType: drift.Value(0))
          .toCompanion(false);
      await DBUtil().clearCgmDataDB();
      await DBUtil().insertPatientData(companion);
    }
    //通知数据界面刷新
    EventBus().emit(EventBusName.REFRESH_GLU_CGMINFO);
    //通知我的设备界面刷新
    EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
  }

  /// 绑定联影蓝牙胰岛素泵（服务端下发或本地绑定落库）。
  static Future<void> bindUtouchPumpDevice({
    required int patientId,
    required String pumpSN,
    required String studyStartTime,
    required String deviceMac,
    int pairingCode = 0,
  }) async {
    BindDeviceCompanion companion = BindDeviceCompanion.insert(
      patientId: patientId,
      deviceSN: pumpSN,
      categoryName: DeviceCategoryName.DEVICE_PUMP_NAME,
      categoryType: DeviceCategoryType.DEVICE_PUMP,
      equipmentName: UtouchPumpHelper.defaultEquipmentName,
      manufacturer: '联影',
      equipmentType: EquipmentType.EQUIPMENT_UTOUCH_550S,
      communicationMethod: 2,
      bindTime: studyStartTime,
      status: drift.Value('1'),
      deviceMac: drift.Value(deviceMac),
      needUpload: const drift.Value(false),
    );
    await DBUtil().insertBindDevice(companion);
    if (pairingCode > 0) {
      await UtouchPumpHelper.persistPairingCode(patientId, pairingCode);
    } else {
      await UtouchPumpHelper.clearPairingCode(patientId);
    }
    if (studyStartTime.isNotEmpty) {
      final int bindMs = PumpDateUtils.parseRecordEpochMs(studyStartTime);
      final cleared = await PumpBindTimeHelper.prepareLocalHistoryForBindSession(
        pumpSN,
        newBindEpochMs: bindMs > 0 ? bindMs : DateTime.now().millisecondsSinceEpoch,
      );
      if (cleared) {
        await UtouchPumpLocalStorage.clearForPump(pumpSN);
      }
      await PumpBindTimeHelper.saveBindTimeOnNewBind(
        pumpSN,
        bindTimeText: studyStartTime,
      );
    }
    if (UtouchPumpChannel.instance.isNativeSupported) {
      UtouchPumpConnectionCoordinator.instance.resumeAutoReconnect();
      unawaited(
        UtouchPumpConnectionCoordinator.instance.ensureConnectedIfBound(
          reason: 'afterBind',
          bypassThrottle: true,
        ),
      );
    }
    EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
    EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
    EventBus().emit(EventBusName.BIND_SERVICE_DEVICE_CONNECT, companion);
    LogUtil().logE(tag: TAG, msg: 'bind utouch pump, sn=$pumpSN mac=$deviceMac');
  }

  //绑定生化分析仪
  static Future<void> bindAnalyzerDevice(int patientId,String deviceSn,String studyStartTime,
      String equipmentType,String deviceMac) async {
    List<DeviceData> deviceList = await DBUtil().getDeviceList(categoryType: DeviceCategoryType.DEVICE_ANALYZER);
    DeviceData deviceData = deviceList.firstWhere((device) => device.equipmentType == equipmentType);
    //获取患者Id
    BindDeviceCompanion companion = BindDeviceCompanion.insert(
        patientId: patientId,
        deviceSN: deviceSn,
        deviceName: drift.Value('HS$deviceSn'),
        deviceMac: drift.Value(deviceMac),
        categoryName: deviceData.categoryName,
        categoryType: deviceData.categoryType,
        equipmentName: deviceData.equipmentName,
        manufacturer: deviceData.manufacturer,
        equipmentType: deviceData.equipmentType,
        communicationMethod: int.parse(deviceData.communicationMethod.isNotEmpty ? deviceData.communicationMethod : '0'),
        bindTime: studyStartTime,status: drift.Value('1'),unBindTime: drift.Value(''), needUpload: drift.Value(false));
    //设备保存到本地数据库中
    await DBUtil().insertBindDevice(companion);
    //通知我的设备界面刷新
    EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
    //通知数据界面刷新,显示BGM血糖/血脂Tab
    EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
    EventBus().emit(EventBusName.BIND_SERVICE_DEVICE_CONNECT,companion);
    LogUtil().logE(tag: TAG, msg: 'bind service analyzer, refresh page');
  }

  //绑定CGM
  static Future<void> bindCGMDevice(int patientId,String deviceSn,String studyStartTime,
      String equipmentType,String deviceMac,String longKey,String nfcTagId,String calibration) async {
    //获取患者Id
    DeviceData? deviceData = await _getDeviceData(equipmentType);
    if(deviceData != null) {
      String deviceName = '';
      if(equipmentType == EquipmentType.EQUIPMENT_EAGLENOS) {
        deviceName = 'Eaglenos CGM $deviceSn';
      } else if(equipmentType == EquipmentType.EQUIPMENT_LIBRE2) {
        deviceName = 'ABBOTT$deviceSn';
      }
      // 仅 Libre2：空或等于 SN 的 MAC 存空串；晶捷/LibreH 保持原样写入
      final String macForDb = equipmentType == EquipmentType.EQUIPMENT_LIBRE2
          ? ((deviceMac.isNotEmpty && deviceMac != deviceSn) ? deviceMac : '')
          : deviceMac;
      BindDeviceCompanion companion = BindDeviceCompanion.insert(patientId: patientId,
          deviceSN: deviceSn,bindTime: studyStartTime,deviceName: drift.Value(deviceName),
          deviceMac: drift.Value(macForDb), categoryName: deviceData.categoryName,
          categoryType: deviceData.categoryType, equipmentName: deviceData.equipmentName,
          manufacturer: deviceData.manufacturer, equipmentType: deviceData.equipmentType,
          communicationMethod: int.parse((deviceData.communicationMethod.isNotEmpty ? deviceData.communicationMethod : '0')),
          status: drift.Value('1'),unBindTime: drift.Value(''));
      await DBUtil().insertBindDevice(companion);
      if(equipmentType == EquipmentType.EQUIPMENT_EAGLENOS) {
        await LocalStorage.save(LocalStorageKey.EAGLENOS_BLE_NAME, deviceName);
        await LocalStorage.save(LocalStorageKey.EAGLENOS_MAC_ADDRESS, deviceMac);
      } else if(equipmentType == EquipmentType.EQUIPMENT_LIBRE2) {
        // BindDevice 可仅凭 SN 展示；BLE 凭证仅在有效 MAC 时写入 LocalStorage
        if (deviceName.isNotEmpty) {
          await LocalStorage.save(LocalStorageKey.LIBRE2_BLE_NAME, deviceName);
        }
        if (macForDb.isNotEmpty) {
          await LocalStorage.save(LocalStorageKey.LIBRE2_MAC_ADDRESS, macForDb);
          if (longKey.isNotEmpty) {
            await LocalStorage.save(LocalStorageKey.LIBRE2_AUTH_KEY, longKey);
          }
          if (nfcTagId.isNotEmpty) {
            await LocalStorage.save(LocalStorageKey.NFC_TAG_ID, nfcTagId);
          }
          if (calibration.isNotEmpty) {
            await LocalStorage.save(LocalStorageKey.NFC_CALIBRATION, calibration);
          }
        }
      }
      //通知我的设备界面刷新
      EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
      EventBus().emit(EventBusName.BIND_SERVICE_DEVICE_CONNECT,companion);
      LogUtil().logE(tag: TAG, msg: 'bind service CGM, refresh page');
    }
  }

  static Future<DeviceData?> _getDeviceData(String equipmentType) async {
    List<DeviceData> deviceDataList = await DBUtil().getDeviceList(categoryType: DeviceCategoryType.DEVICE_CGM);
    DeviceData? deviceData;
    if(deviceDataList.isNotEmpty) {
      for (var device in deviceDataList) {
        if(device.equipmentType == equipmentType) {
          deviceData = device;
          break;
        }
      }
    }
    if(deviceData == null && equipmentType == EquipmentType.EQUIPMENT_EAGLENOS) {
      String categoryType = DeviceCategoryType.DEVICE_CGM;
      String categoryName = DeviceCategoryName.DEVICE_CGM_NAME;
      String equipmentType = EquipmentType.EQUIPMENT_EAGLENOS;
      String equipmentName = CGMEquipmentName.EQUIPMENT_EAGLENOS;
      String manufacturer = CGMDeviceModel.DEVICE_MODEL_EAGLENOS;
      String communicationMethod = '2'; // 蓝牙
      deviceData ??= DeviceData(categoryType: categoryType, categoryName: categoryName,
          equipmentType: equipmentType, equipmentName: equipmentName, manufacturer: manufacturer,
          communicationMethod: communicationMethod);
    }
    if (deviceData == null && equipmentType == EquipmentType.EQUIPMENT_LIBRE2) {
      deviceData = DeviceData(
        categoryType: DeviceCategoryType.DEVICE_CGM,
        categoryName: DeviceCategoryName.DEVICE_CGM_NAME,
        equipmentType: EquipmentType.EQUIPMENT_LIBRE2,
        equipmentName: CGMEquipmentName.EQUIPMENT_FREESTYLE2,
        manufacturer: CGMDeviceModel.DEVICE_MODEL_FREESTYLEH,
        communicationMethod: '1',
      );
    }
    if (deviceData == null && equipmentType == EquipmentType.EQUIPMENT_LIBREH) {
      deviceData = DeviceData(
        categoryType: DeviceCategoryType.DEVICE_CGM,
        categoryName: DeviceCategoryName.DEVICE_CGM_NAME,
        equipmentType: EquipmentType.EQUIPMENT_LIBREH,
        equipmentName: CGMEquipmentName.EQUIPMENT_FREESTYLEH,
        manufacturer: CGMDeviceModel.DEVICE_MODEL_FREESTYLEH,
        communicationMethod: '1',
      );
    }
    return deviceData;
  }
}