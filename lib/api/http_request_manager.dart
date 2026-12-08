import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/eaglenos/eaglenos_cgm_operator.dart';
import 'package:ecare_health_flutter/entity/ai_history_dialogue_entity.dart';
import 'package:ecare_health_flutter/entity/ai_history_dialogue_page_entity.dart';
import 'package:ecare_health_flutter/entity/ai_login_info_entity.dart';
import 'package:ecare_health_flutter/entity/ai_chat_stream_chunk.dart';
import 'package:ecare_health_flutter/entity/ai_report_details_entity.dart';
import 'package:ecare_health_flutter/entity/ai_reports_entity.dart';
import 'package:ecare_health_flutter/entity/ai_upload_glu_data_entity.dart';
import 'package:ecare_health_flutter/entity/glucose_overview_entity.dart';
import 'package:ecare_health_flutter/entity/sop_session_entity.dart';
import 'package:ecare_health_flutter/entity/ai_user_info_entity.dart';
import 'package:ecare_health_flutter/entity/bind_analyzer_entity.dart';
import 'package:ecare_health_flutter/entity/bind_pump_entity.dart';
import 'package:ecare_health_flutter/entity/cgm_active_entity.dart';
import 'package:ecare_health_flutter/entity/cgm_algorithm_data_entity.dart';
import 'package:ecare_health_flutter/entity/login_info_entity.dart';
import 'package:ecare_health_flutter/entity/save_pump_alert_info_entity.dart';
import 'package:ecare_health_flutter/entity/save_pump_execution_entity.dart';
import 'package:ecare_health_flutter/entity/save_pump_preset_value_entity.dart';
import 'package:ecare_health_flutter/pump/common/storage/pump_bind_time_helper.dart';
import 'package:ecare_health_flutter/pump/utouch/storage/utouch_pump_local_storage.dart';
import 'package:ecare_health_flutter/pump/utouch/upload/pump_ai_uploader.dart';
import 'package:ecare_health_flutter/entity/save_pump_info_entity.dart';
import 'package:ecare_health_flutter/entity/patient_entity.dart';
import 'package:ecare_health_flutter/entity/upload_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/jpush/jpush_manager.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/ble_permission_manager.dart';
import 'package:ecare_health_flutter/utils/device_operator_utils.dart';
import 'package:ecare_health_flutter/utils/ai_login_coordinator.dart';
import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_connection_coordinator.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:ecare_health_flutter/utils/upload_manager.dart';

import '../db/base/db_utils.dart';

class HttpRequestManager {
  static const String TAG = 'HttpRequestManager';

  static final HttpRequestManager _instance = HttpRequestManager._internal();
  factory HttpRequestManager() => _instance;
  HttpRequestManager._internal();

  //登录, loginType: 1:一键登录  2:验证码登录
  Future<LoginInfoEntity?> login(int loginType,
      {String? token, String? mobile, String? mobileCode}) async {
    ResultBean loginRet;
    LoginInfoEntity? loginInfo;
    Map<String, dynamic> params = {};
    if (loginType == 1) {
      params['loginType'] = 1;
      params['mobileParams'] = token;
    } else if (loginType == 2) {
      params['loginType'] = 2;
      params['mobile'] = mobile;
      params['mobileCode'] = mobileCode;
    }
    loginRet = await HttpManager().post(CommonNetUrl.login, params: params);
    if (loginRet.isSuccess()) {
      loginInfo = JsonConvert.fromJsonAsT<LoginInfoEntity>(loginRet.content) ??
          LoginInfoEntity();
      String patientId = loginInfo.patientId ?? '';
      if (patientId.isNotEmpty) {
        ResultBean patientInfoBean = await HttpManager().post(
            CommonNetUrl.getPatientInfo,
            params: {'patientId': patientId});
        if (patientInfoBean.isSuccess()) {
          PatientEntity? patient =
              JsonConvert.fromJsonAsT<PatientEntity>(patientInfoBean.content);
          if (patient != null) {
            loginInfo.patient = patient;
            // 主登录成功即保存 token 与本地设备信息，不依赖 AI 登录结果。
            await LocalStorage.save(
                LocalStorageKey.TOKEN_KEY, loginInfo.token);
            await _saveDeviceInfo(loginInfo, null);
            // AI 登录尽力而为，失败不阻断主流程；成功后由协调器通知 AI 页面刷新。
            unawaited(
              AiLoginCoordinator.instance
                  .ensureAiLoggedIn(loginInfo: loginInfo),
            );
          }
        }
      }
    }
    return loginInfo;
  }

  //保存设备信息
  Future<void> _saveDeviceInfo(
      LoginInfoEntity? loginInfo, AiUserInfoEntity? userInfo) async {
    String patientId = loginInfo?.patientId ?? '';
    final cgmStudyInfo = loginInfo?.patient?.cgmStudyInfo;
    int sensorType = 0;
    String serviceBindCgmSn = '';
    String studyStartTime = '';
    if (cgmStudyInfo != null) {
      String cgmMac = cgmStudyInfo.cgmMac ?? '';
      String btUniqueCode = cgmStudyInfo.btUniqueCode ?? '';
      String equipmentType = cgmStudyInfo.equipmentType ?? '';
      serviceBindCgmSn = cgmStudyInfo.cgmSn ?? '';
      studyStartTime = cgmStudyInfo.studyStartTime ?? '';
      if (equipmentType == EquipmentType.EQUIPMENT_FREESTYLE) {
        equipmentType = EquipmentType.EQUIPMENT_LIBREH;
        sensorType = SensorType.LIBREH_TYPE;
      } else if (equipmentType == EquipmentType.EQUIPMENT_LIBREH) {
        sensorType = SensorType.LIBREH_TYPE;
      } else if (serviceBindCgmSn.isNotEmpty &&
          equipmentType == EquipmentType.EQUIPMENT_LIBRE2) {
        // iOS Libre2 常为 NFC-only，服务端可能不下发 cgmMac/btUniqueCode。
        sensorType = SensorType.LIBRE2_TYPE;
      } else if (serviceBindCgmSn.isNotEmpty &&
          equipmentType == EquipmentType.EQUIPMENT_EAGLENOS) {
        sensorType = SensorType.EAGLENOS_TYPE;
      }
      if ((cgmMac.isNotEmpty && cgmMac != serviceBindCgmSn) ||
          (btUniqueCode.isNotEmpty && btUniqueCode != serviceBindCgmSn)) {
        if ((Platform.isAndroid && cgmMac.isNotEmpty) ||
            (Platform.isIOS && btUniqueCode.isNotEmpty)) {
          if (equipmentType == EquipmentType.EQUIPMENT_LIBRE2) {
            sensorType = SensorType.LIBRE2_TYPE;
          } else if (equipmentType == EquipmentType.EQUIPMENT_EAGLENOS) {
            sensorType = SensorType.EAGLENOS_TYPE;
          }
        }
      }
    }

    List<BindDeviceData> deviceList =
        await DBUtil().getBindDeviceList(status: '1');
    BindDeviceData? bindCgmDevice;
    BindDeviceData? bindPumpDevice;
    BindDeviceData? bindAnalyzerDevice;

    bool hasAnalyzer = false;
    bool hasCGM = false;
    for (var device in deviceList) {
      if (device.categoryType == DeviceCategoryType.DEVICE_CGM) {
        bindCgmDevice = device;
        if (serviceBindCgmSn == bindCgmDevice.deviceSN) {
          bindCgmDevice = bindCgmDevice.copyWith(bindTime: studyStartTime);
        } else {
          serviceBindCgmSn = bindCgmDevice.deviceSN;
          studyStartTime = bindCgmDevice.bindTime;
        }
        String equipmentType = bindCgmDevice.equipmentType;
        if (equipmentType == EquipmentType.EQUIPMENT_FREESTYLE) {
          equipmentType = EquipmentType.EQUIPMENT_LIBREH;
          sensorType = SensorType.LIBREH_TYPE;
        } else if (equipmentType == EquipmentType.EQUIPMENT_LIBREH) {
          sensorType = SensorType.LIBREH_TYPE;
        } else if (equipmentType == EquipmentType.EQUIPMENT_LIBRE2) {
          sensorType = SensorType.LIBRE2_TYPE;
        } else if (equipmentType == EquipmentType.EQUIPMENT_EAGLENOS) {
          sensorType = SensorType.EAGLENOS_TYPE;
        }
        hasCGM = true;
        _bindCGMDevice(device, loginInfo, userInfo);
      } else if (device.categoryType == DeviceCategoryType.DEVICE_PUMP) {
        bindPumpDevice = device;
        _bindPumpDevice(device, patientId);
      } else if (device.categoryType == DeviceCategoryType.DEVICE_ANALYZER) {
        bindAnalyzerDevice = device;
        hasAnalyzer = true;
        _bindAnalyzer(device, patientId);
      }
    }

    //保存患者信息
    await _savePatientInfo(
        loginInfo, sensorType, serviceBindCgmSn, studyStartTime);

    try {
      await _processPump(bindPumpDevice, loginInfo?.patient, patientId);
    } catch (e, stack) {
      LogUtil().logE(
        tag: TAG,
        msg: '_processPump after login failed: $e\n$stack',
      );
    }
    if (!hasAnalyzer) {
      try {
        await _processAnalyzer(bindAnalyzerDevice, loginInfo?.patient, patientId);
      } catch (e, stack) {
        LogUtil().logE(
          tag: TAG,
          msg: '_processAnalyzer after login failed: $e\n$stack',
        );
      }
    }
    if (!hasCGM) {
      try {
        await _processCgm(bindCgmDevice, loginInfo?.patient, patientId);
      } catch (e, stack) {
        LogUtil().logE(
          tag: TAG,
          msg: '_processCgm after login failed: $e\n$stack',
        );
      }
    }

    try {
      await BluetoothPermissionManager().notifyBleConnectIfNeeded();
      if (UtouchPumpChannel.instance.isNativeSupported) {
        unawaited(
          UtouchPumpConnectionCoordinator.instance.ensureConnectedIfBound(
            reason: 'afterLogin',
            bypassThrottle: true,
          ),
        );
      }
    } catch (e, stack) {
      LogUtil().logE(
        tag: TAG,
        msg: 'notifyBleConnectIfNeeded after login failed: $e\n$stack',
      );
    }
  }

  /// 登录/同步患者信息：以服务端 pumpStudyInfo.equipmentType 为准；
  /// 仅同步联影 uAP_550s；其它厂家或为空视为未绑定胰岛素泵。
  Future<void> _processPump(BindDeviceData? bindPumpDevice,
      PatientEntity? patient, String patientId) async {
    final pumpStudyInfo = patient?.pumpStudyInfo;
    if (pumpStudyInfo == null) {
      if (bindPumpDevice != null) {
        await DeviceOperatorUtils.deletePumpDevice(bindPumpDevice);
      }
      return;
    }

    final equipmentType = pumpStudyInfo.equipmentType?.trim() ?? '';
    final isUtouchPump = equipmentType == EquipmentType.EQUIPMENT_UTOUCH_550S;
    if (equipmentType.isEmpty || !isUtouchPump) {
      if (bindPumpDevice != null) {
        await DeviceOperatorUtils.deletePumpDevice(bindPumpDevice);
      }
      return;
    }

    final serviceBindPumpSn = pumpStudyInfo.pumpSn ?? '';
    final studyStartTime = pumpStudyInfo.studyStartTime ?? '';
    final parsedPatientId = int.tryParse(patientId) ?? -1;
    final deviceMac = UtouchPumpHelper.resolveBluetoothAddress(
      pumpMac: pumpStudyInfo.pumpMac,
      btUniqueCode: pumpStudyInfo.btUniqueCode,
    );
    final pairingCode = UtouchPumpHelper.parsePairingCode(
      pumpStudyInfo.extralInfo,
    );
    final pumpMeta = await _resolvePumpDeviceMeta(equipmentType);
    var shouldBindDevice = false;

    if (bindPumpDevice != null) {
      if (bindPumpDevice.deviceSN == serviceBindPumpSn) {
        final companion = bindPumpDevice
            .copyWith(
              bindTime: studyStartTime,
              patientId: parsedPatientId,
              equipmentType: equipmentType,
              communicationMethod: pumpMeta.communicationMethod,
              manufacturer: pumpMeta.manufacturer,
              equipmentName: pumpMeta.equipmentName,
              deviceMac: deviceMac.isNotEmpty
                  ? Value(deviceMac)
                  : const Value.absent(),
            )
            .toCompanion(false);
        await DBUtil().insertBindDevice(companion);
        if (pairingCode > 0) {
          await UtouchPumpHelper.persistPairingCode(
            parsedPatientId,
            pairingCode,
          );
        } else {
          await UtouchPumpHelper.clearPairingCode(parsedPatientId);
        }
        if (deviceMac.isNotEmpty && pairingCode > 0) {
          await BluetoothPermissionManager().notifyBleConnectIfNeeded();
        }
        EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
        EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
      } else {
        await DeviceOperatorUtils.deletePumpDevice(bindPumpDevice);
        shouldBindDevice = true;
      }
    } else {
      shouldBindDevice = true;
    }

    if (shouldBindDevice) {
      if (deviceMac.isNotEmpty) {
        await DeviceOperatorUtils.bindUtouchPumpDevice(
          patientId: parsedPatientId,
          pumpSN: serviceBindPumpSn,
          studyStartTime: studyStartTime,
          deviceMac: deviceMac,
          pairingCode: pairingCode,
        );
      }
    }
    if (serviceBindPumpSn.isNotEmpty && studyStartTime.isNotEmpty) {
      final reset = await PumpBindTimeHelper.seedFromServerBindTime(
        serviceBindPumpSn,
        studyStartTime,
      );
      if (reset) {
        await UtouchPumpLocalStorage.clearForPump(serviceBindPumpSn);
      }
    }
  }

  Future<({int communicationMethod, String manufacturer, String equipmentName})>
      _resolvePumpDeviceMeta(String equipmentType) async {
    final deviceList =
        await DBUtil().getDeviceList(categoryType: DeviceCategoryType.DEVICE_PUMP);
    DeviceData? deviceData;
    for (final device in deviceList) {
      if (device.equipmentType == equipmentType) {
        deviceData = device;
        break;
      }
    }
    return (
      communicationMethod: int.tryParse(
            deviceData?.communicationMethod.isNotEmpty == true
                ? deviceData!.communicationMethod
                : '2',
          ) ??
          2,
      manufacturer: deviceData?.manufacturer ?? '联影',
      equipmentName: UtouchPumpHelper.defaultEquipmentName,
    );
  }

  Future<void> _processAnalyzer(BindDeviceData? bindAnalyzerDevice,
      PatientEntity? patient, String patientId) async {
    final analyzerStudyInfo = patient?.analyzerStudyInfo;
    if (analyzerStudyInfo != null) {
      String serviceBindAnalyzerSn = analyzerStudyInfo.analyzerSn ?? '';
      String studyStartTime = analyzerStudyInfo.studyStartTime ?? '';
      String equipmentType = analyzerStudyInfo.equipmentType ?? '';

      int parsedPatientId = int.tryParse(patientId) ?? -1;
      if (patientId.isEmpty) {
        parsedPatientId = -1;
      }

      bool shouldBindDevice = false;

      if (bindAnalyzerDevice != null) {
        // 本地已经绑定的有设备
        if (bindAnalyzerDevice.deviceSN == serviceBindAnalyzerSn) {
          // 服务端设备与本地设备 SN 相同，更新本地信息
          BindDeviceCompanion companion = bindAnalyzerDevice
              .copyWith(
                bindTime: studyStartTime,
                patientId: parsedPatientId,
              )
              .toCompanion(false);
          await DBUtil().insertBindDevice(companion);
        } else {
          // 服务端设备与本地设备 SN 不同，删除本地设备并绑定新设备
          await DeviceOperatorUtils.deleteAnalyzerDevice(bindAnalyzerDevice);
          shouldBindDevice = true;
        }
      } else {
        // 本地没有绑定设备，绑定新设备
        shouldBindDevice = true;
      }

      // 统一处理设备绑定逻辑，避免代码重复和逻辑不一致
      if (shouldBindDevice) {
        String macAddress = '';
        if (equipmentType == EquipmentType.EQUIPMENT_HS_BF02W) {
          //4G生化分析仪
          macAddress = analyzerStudyInfo.analyzerMac ?? '';
          await DeviceOperatorUtils.bindAnalyzerDevice(
            parsedPatientId,
            serviceBindAnalyzerSn,
            studyStartTime,
            equipmentType,
            macAddress,
          );
        } else {
          if (Platform.isAndroid) {
            String analyzerMac = analyzerStudyInfo.analyzerMac ?? '';
            if (analyzerMac.isNotEmpty &&
                analyzerMac != serviceBindAnalyzerSn) {
              macAddress = analyzerMac;
            }
          } else if (Platform.isIOS) {
            String btUniqueCode = analyzerStudyInfo.btUniqueCode ?? '';
            if (btUniqueCode.isNotEmpty &&
                btUniqueCode != serviceBindAnalyzerSn) {
              macAddress = btUniqueCode;
            }
          }

          if (macAddress.isNotEmpty) {
            await DeviceOperatorUtils.bindAnalyzerDevice(
              parsedPatientId,
              serviceBindAnalyzerSn,
              studyStartTime,
              equipmentType,
              macAddress,
            );
          }
        }
      }
    } else {
      // 服务端无设备信息，删除本地设备信息
      if (bindAnalyzerDevice != null) {
        await DeviceOperatorUtils.deleteAnalyzerDevice(bindAnalyzerDevice);
      }
    }
  }

  Future<void> _processCgm(BindDeviceData? bindCgmDevice,
      PatientEntity? patient, String patientId) async {
    final cgmStudyInfo = patient?.cgmStudyInfo;
    if (cgmStudyInfo != null) {
      String serviceBindCgmSn = cgmStudyInfo.cgmSn ?? '';
      String studyStartTime = cgmStudyInfo.studyStartTime ?? '';
      String equipmentType = cgmStudyInfo.equipmentType ?? '';
      String longKey = cgmStudyInfo.nfcLongKey ?? '';
      String nfcTagId = cgmStudyInfo.nfcTagId ?? '';
      String calibration = cgmStudyInfo.calibration ?? '';
      if (equipmentType == EquipmentType.EQUIPMENT_FREESTYLE) {
        equipmentType = EquipmentType.EQUIPMENT_LIBREH;
      }
      // 判断是否需要绑定设备：本地无设备 或 设备 SN 不匹配
      bool needBind = (bindCgmDevice == null) ||
          (bindCgmDevice.deviceSN != serviceBindCgmSn);
      if (needBind) {
        if (bindCgmDevice != null) {
          await DeviceOperatorUtils.deleteCGMDevice(bindCgmDevice);
        }
        String cgmMac = cgmStudyInfo.cgmMac ?? '';
        String btUniqueCode = cgmStudyInfo.btUniqueCode ?? '';

        if (equipmentType == EquipmentType.EQUIPMENT_LIBREH) {
          await DeviceOperatorUtils.bindCGMDevice(int.parse(patientId),
              serviceBindCgmSn, studyStartTime, equipmentType, '', '', '', '');
        } else if (equipmentType == EquipmentType.EQUIPMENT_LIBRE2 &&
            serviceBindCgmSn.isNotEmpty) {
          // 仅 Libre2：有 SN 即写入「我的设备」。
          // 有效 MAC（非空且 != SN）一并落盘；空或 ==SN 只按 SN 建档，不写假 MAC。
          final String macToBind = Platform.isAndroid
              ? _validLibre2BleId(cgmMac, serviceBindCgmSn)
              : _validLibre2BleId(btUniqueCode, serviceBindCgmSn);
          if (macToBind.isEmpty) {
            LogUtil().logE(
              tag: TAG,
              msg: 'Libre2 login bind by SN only (no valid BLE id), '
                  'sn=$serviceBindCgmSn cgmMac=$cgmMac btUnique=$btUniqueCode',
            );
          }
          await DeviceOperatorUtils.bindCGMDevice(
            int.parse(patientId),
            serviceBindCgmSn,
            studyStartTime,
            equipmentType,
            macToBind,
            macToBind.isNotEmpty ? longKey : '',
            macToBind.isNotEmpty ? nfcTagId : '',
            macToBind.isNotEmpty ? calibration : '',
          );
        } else {
          // 晶捷等：保持原逻辑，必须有有效 MAC / btUniqueCode
          if ((cgmMac.isNotEmpty && cgmMac != serviceBindCgmSn) ||
              (btUniqueCode.isNotEmpty && btUniqueCode != serviceBindCgmSn)) {
            if (Platform.isAndroid && cgmMac.isNotEmpty) {
              if (equipmentType == EquipmentType.EQUIPMENT_EAGLENOS) {
                await _getCorrectParameters(serviceBindCgmSn);
              }
              await DeviceOperatorUtils.bindCGMDevice(
                  int.parse(patientId),
                  serviceBindCgmSn,
                  studyStartTime,
                  equipmentType,
                  cgmMac,
                  longKey,
                  nfcTagId,
                  calibration);
            } else if (Platform.isIOS && btUniqueCode.isNotEmpty) {
              if (equipmentType == EquipmentType.EQUIPMENT_EAGLENOS) {
                await _getCorrectParameters(serviceBindCgmSn);
              }
              await DeviceOperatorUtils.bindCGMDevice(
                  int.parse(patientId),
                  serviceBindCgmSn,
                  studyStartTime,
                  equipmentType,
                  btUniqueCode,
                  longKey,
                  nfcTagId,
                  calibration);
            }
          }
        }
      } else if (equipmentType == EquipmentType.EQUIPMENT_LIBRE2) {
        // 仅 Libre2：本地已有同 SN，本地 MAC 无效而服务端已有有效 MAC 时补写
        final BindDeviceData existing = bindCgmDevice;
        final String cgmMac = cgmStudyInfo.cgmMac ?? '';
        final String btUniqueCode = cgmStudyInfo.btUniqueCode ?? '';
        final String prevMac =
            _validLibre2BleId(existing.deviceMac ?? '', serviceBindCgmSn);
        final String macToBind = Platform.isAndroid
            ? _validLibre2BleId(cgmMac, serviceBindCgmSn)
            : _validLibre2BleId(btUniqueCode, serviceBindCgmSn);
        if (prevMac.isEmpty && macToBind.isNotEmpty) {
          final companion = existing
              .copyWith(
                deviceMac: Value(macToBind),
                bindTime: studyStartTime.isNotEmpty
                    ? studyStartTime
                    : existing.bindTime,
              )
              .toCompanion(false);
          await DBUtil().insertBindDevice(companion);
          await LocalStorage.save(LocalStorageKey.LIBRE2_MAC_ADDRESS, macToBind);
          if (longKey.isNotEmpty) {
            await LocalStorage.save(LocalStorageKey.LIBRE2_AUTH_KEY, longKey);
          }
          if (nfcTagId.isNotEmpty) {
            await LocalStorage.save(LocalStorageKey.NFC_TAG_ID, nfcTagId);
          }
          if (calibration.isNotEmpty) {
            await LocalStorage.save(LocalStorageKey.NFC_CALIBRATION, calibration);
          }
          final bleName = existing.deviceName?.isNotEmpty == true
              ? existing.deviceName!
              : 'ABBOTT$serviceBindCgmSn';
          await LocalStorage.save(LocalStorageKey.LIBRE2_BLE_NAME, bleName);
          EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
          EventBus().emit(EventBusName.BIND_SERVICE_DEVICE_CONNECT, companion);
          LogUtil().logE(
            tag: TAG,
            msg: 'Libre2 login backfill valid MAC, sn=$serviceBindCgmSn',
          );
        }
      }
    } else {
      if (bindCgmDevice != null) {
        await DeviceOperatorUtils.deleteCGMDevice(bindCgmDevice);
      }
    }
  }

  /// Libre2 BLE 标识有效：非空，且不能等于探头 SN（脏数据占位）。
  String _validLibre2BleId(String? raw, String cgmSn) {
    final id = (raw ?? '').trim();
    if (id.isEmpty || id == cgmSn) {
      return '';
    }
    return id;
  }

  Future<void> _getCorrectParameters(String cgmSN) async {
    ResultBean ret = await HttpManager()
        .post(CommonNetUrl.cgmConnCode, params: {'cgmSn': cgmSN});
    if (ret.isSuccess()) {
      CgmAlgorithmDataEntity? cgmAlgorithmData =
          JsonConvert.fromJsonAsT<CgmAlgorithmDataEntity>(ret.content);
      if ((cgmAlgorithmData?.connCode ?? '').isNotEmpty) {
        EaglenosCgmOperator.instance.setCgmAlgorithm(
            cgmAlgorithmData,
            double.parse(cgmAlgorithmData?.k2 ?? '1.0'),
            cgmAlgorithmData?.addition ?? '');
      }
    }
  }

  //保存患者信息
  Future<void> _savePatientInfo(LoginInfoEntity? loginInfo, int sensorType,
      String serviceBindCgmSn, String studyStartTime) async {
    String id = loginInfo?.patientId ?? '';
    String? patientName = loginInfo?.patient?.patientName;
    String? mobile = loginInfo?.patient?.mobile;
    String? patientSex = loginInfo?.patient?.sex;
    String? userId = loginInfo?.aiUserId;

    HSPatientModelData? patient = await DBUtil().getSinglePatient();
    HSPatientModelCompanion companion;
    int patientId = -1;
    try {
      patientId = int.parse(id);
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: 'savePatientInfo ex = ${e.toString()}');
    }
    final int cgmStudyStatus =
        serviceBindCgmSn.isNotEmpty && studyStartTime.isNotEmpty ? 1 : 0;
    if (patient == null) {
      companion = HSPatientModelCompanion.insert(
          patientId: patientId,
          patientName: patientName ?? '',
          mobile: Value(mobile),
          cgmSn: serviceBindCgmSn,
          cgmStartTime: studyStartTime,
          cgmStudyStatus: cgmStudyStatus,
          cgmDataOffset: 0,
          cgmStatus: Value(0),
          sex: Value(patientSex ?? '2'),
          sensorType: Value(sensorType),
          aiUserId: Value(userId));
    } else {
      companion = patient
          .copyWith(
              patientId: patientId,
              cgmSn: serviceBindCgmSn,
              cgmStartTime: studyStartTime,
              cgmStudyStatus: cgmStudyStatus,
              patientName: patientName,
              mobile: Value(mobile),
              sex: Value(patientSex ?? '2'),
              sensorType: Value(sensorType),
              aiUserId: Value(userId))
          .toCompanion(false);
    }
    await DBUtil().insertPatientData(companion);
  }

  //绑定胰岛素泵
  Future<void> _bindPumpDevice(
      BindDeviceData bindDevice, String patientId) async {
    List<BindPumpEntity> pumpList = [];
    BindPumpEntity bindPump = BindPumpEntity();
    bindPump.pumpSn = bindDevice.deviceSN;
    bindPump.bindTime = bindDevice.bindTime;
    bindPump.equipmentType = bindDevice.equipmentType;
    int patientIdInt;
    try {
      patientIdInt = int.parse(patientId);
    } catch (e) {
      patientIdInt = -1;
    }
    if (patientIdInt != -1) {
      bindPump.patientId = patientIdInt;
    }
    if (UtouchPumpHelper.isUtouchPump(bindDevice)) {
      final pairingCode = await UtouchPumpHelper.readPairingCode(
        patientIdInt,
      );
      UtouchPumpHelper.fillBindPumpBleFields(
        bindPump,
        deviceMac: bindDevice.deviceMac ?? '',
        pairingCode: pairingCode,
      );
    }
    bindPump.operatType = 1; //1:绑定 0：解绑
    pumpList.add(bindPump);
    final ret = await bindPumpDevice(pumpList);
    if (ret.isSuccess()) {
      LogUtil().logE(tag: TAG, msg: '_bindPumpDevice == Success');
    } else {
      LogUtil()
          .logE(tag: TAG, msg: '_bindPumpDevice == ${ret.message ?? '设备绑定失败'}');
    }
  }

  //同步CGM状态
  Future<void> _bindCGMDevice(BindDeviceData bindDevice,
      LoginInfoEntity? loginInfo, AiUserInfoEntity? userInfo) async {
    if (bindDevice.bindTime.isEmpty) {
      LogUtil().logE(tag: TAG, msg: '_bindCGMDevice == bindDevice is empty');
      return;
    }
    final String cgmMac =
        await LocalStorage.get(LocalStorageKey.LIBRE2_MAC_ADDRESS) ?? '';
    final String nfcLongKey =
        await LocalStorage.get(LocalStorageKey.LIBRE2_AUTH_KEY) ?? '';
    final String nfcTagId =
        await LocalStorage.get(LocalStorageKey.NFC_TAG_ID) ?? '';
    final String calibration =
        await LocalStorage.get(LocalStorageKey.NFC_CALIBRATION) ?? '';

    List<CGMActiveEntity> activeList = [];
    CGMActiveEntity cgmActive = CGMActiveEntity();
    cgmActive.patientId = int.parse(loginInfo?.patientId ?? '-1');
    cgmActive.cgmSN = bindDevice.deviceSN;
    cgmActive.translatorSN = '';
    cgmActive.manufactor = bindDevice.equipmentType;
    cgmActive.activeTime = bindDevice.bindTime;
    if (cgmMac.isNotEmpty) {
      if (Platform.isAndroid) {
        cgmActive.cgmMac = cgmMac;
      } else if (Platform.isIOS) {
        cgmActive.btUniqueCode = cgmMac;
      }
    }
    if (nfcLongKey.isNotEmpty) {
      cgmActive.nfcLongKey = nfcLongKey;
    }
    if (nfcTagId.isNotEmpty) {
      cgmActive.nfcTagId = nfcTagId;
    }
    if (calibration.isNotEmpty) {
      cgmActive.calibration = calibration;
    }
    activeList.add(cgmActive);
    ResultBean ret = await HttpManager()
        .post(CommonNetUrl.uploadCgmState, params: activeList);
    if (ret.isSuccess()) {
      LogUtil().logE(tag: TAG, msg: '_bindCGMDevice == Success');
    } else {
      LogUtil()
          .logE(tag: TAG, msg: '_bindCGMDevice == ${ret.message ?? '设备绑定失败'}');
    }
    final String? aiUserId = loginInfo?.aiUserId;
    if (aiUserId != null && aiUserId.isNotEmpty) {
      bindCGMDeviceToAI(cgmActive.cgmSN ?? '', loginInfo?.patient?.patientName,
          loginInfo?.patient?.mobile, aiUserId,
          deviceBoundTime: cgmActive.activeTime);
    }
  }

  /// 主账号已登录前提下同步 AI 会话：登录、拉取用户信息、更新推送注册与 CGM 绑定。
  /// 失败返回 false，不抛异常。
  Future<bool> syncAiLoginSession({LoginInfoEntity? loginInfo}) async {
    try {
      PatientEntity? patient = loginInfo?.patient;
      String? patientName = patient?.patientName;
      String? mobile = patient?.mobile;

      if ((mobile ?? '').isEmpty) {
        final HSPatientModelData? localPatient =
            await DBUtil().getSinglePatient();
        mobile = localPatient?.mobile;
        patientName ??= localPatient?.patientName;
      }

      if ((mobile ?? '').isEmpty) {
        LogUtil().logD(tag: TAG, msg: 'syncAiLoginSession: mobile empty');
        return false;
      }

      final String token = await aiLogin(mobile);
      if (token.isEmpty) {
        return false;
      }

      final AiUserInfoEntity? userInfo = await aiGetUserInfo();
      if (userInfo == null) {
        return false;
      }

      final String? aiUserId = userInfo.id;
      if (loginInfo != null) {
        loginInfo.aiToken = token;
        loginInfo.aiUserId = aiUserId;
      }

      await _patchAiRegistrationId(aiUserId);
      await _updatePatientAiUserId(aiUserId);
      await _syncBoundCgmDevicesToAi(
        patientName: patientName,
        mobile: mobile,
        aiUserId: aiUserId,
      );
      return true;
    } catch (e, stack) {
      LogUtil().logE(
        tag: TAG,
        msg: 'syncAiLoginSession failed: $e\n$stack',
      );
      return false;
    }
  }

  Future<void> _patchAiRegistrationId(String? aiUserId) async {
    if (aiUserId == null || aiUserId.isEmpty) {
      return;
    }
    final String? registrationId = JPushManager().registrationId;
    final Map<String, String> updateParams = {};
    if (registrationId != null && registrationId.isNotEmpty) {
      updateParams['registrationId'] = registrationId;
    } else {
      LogUtil().logD(tag: TAG, msg: 'update registrationId = $registrationId');
    }
    HttpManager().patch(
      '${CommonNetUrl.aiUpdateUserInfo}$aiUserId',
      params: updateParams,
      baseKey: HttpManager.baseAIDioKey,
    );
  }

  Future<void> _updatePatientAiUserId(String? aiUserId) async {
    if (aiUserId == null || aiUserId.isEmpty) {
      return;
    }
    final HSPatientModelData? patient = await DBUtil().getSinglePatient();
    if (patient == null) {
      return;
    }
    final companion = patient
        .copyWith(aiUserId: Value(aiUserId))
        .toCompanion(false);
    await DBUtil().insertPatientData(companion);
  }

  Future<void> _syncBoundCgmDevicesToAi({
    String? patientName,
    String? mobile,
    String? aiUserId,
  }) async {
    if (aiUserId == null || aiUserId.isEmpty) {
      return;
    }
    final List<BindDeviceData> deviceList =
        await DBUtil().getBindDeviceList(status: '1');
    for (final BindDeviceData device in deviceList) {
      if (device.categoryType == DeviceCategoryType.DEVICE_CGM &&
          device.bindTime.isNotEmpty) {
        bindCGMDeviceToAI(device.deviceSN, patientName, mobile, aiUserId,
            deviceBoundTime: device.bindTime);
      }
    }
  }

  //绑定生化分析仪
  Future<void> _bindAnalyzer(
      BindDeviceData bindDevice, String patientId) async {
    List<BindAnalyzerEntity> analyzerList = [];
    BindAnalyzerEntity bindAnalyzer = BindAnalyzerEntity();
    bindAnalyzer.analyzerSn = bindDevice.deviceSN;
    if (bindDevice.patientId != -1 && '${bindDevice.patientId}' != patientId) {
      bindAnalyzer.bindTime = MyDateUtil.formatyDateMdHmss(DateTime.now());
    } else {
      bindAnalyzer.bindTime = bindDevice.bindTime;
    }
    bindAnalyzer.equipmentType = bindDevice.equipmentType;
    int patientIdInt;
    try {
      patientIdInt = int.parse(patientId);
    } catch (e) {
      patientIdInt = -1;
    }
    if (patientIdInt != -1) {
      bindAnalyzer.patientId = patientIdInt;
    }
    bindAnalyzer.operatType = 1; //1:绑定 0：解绑
    analyzerList.add(bindAnalyzer);
    ResultBean ret = await HttpManager()
        .post(CommonNetUrl.bindAnalyzer, params: analyzerList);
    if (ret.isSuccess()) {
      LogUtil().logE(tag: TAG, msg: 'bindAnalyzer == Success');
    } else {
      LogUtil()
          .logE(tag: TAG, msg: 'bindAnalyzer == ${ret.message ?? '设备绑定失败'}');
    }
  }

  /// 绑定/解绑胰岛素泵（同步上报 ecare 与 AI）。
  Future<ResultBean> bindPumpDevice(List<BindPumpEntity> pumpList) async {
    if (pumpList.isEmpty) {
      LogUtil().logW(tag: TAG, msg: 'bindPump skip: empty list');
      return ResultBean('Fail', '400', 'empty pump list');
    }
    final result =
        await HttpManager().post(CommonNetUrl.bindPump, params: pumpList);
    unawaited(PumpAiUploader.mirrorBindPump(pumpList));
    final ok = result.isSuccess();
    LogUtil().logI(
      tag: TAG,
      msg:
          'bindPump count=${pumpList.length} operatType=${pumpList.first.operatType} ok=$ok',
    );
    if (!ok) {
      LogUtil().logE(
        tag: TAG,
        msg: 'bindPump failed: ${result.message ?? 'unknown'}',
      );
    }
    return result;
  }

  /// 上传胰岛素泵基础状态（对齐 cgm_dev MQTT PUMP_STATUS）。
  Future<bool> savePumpInfo(SavePumpInfoEntity info) async {
    final pumpSn = info.pumpSn ?? '';
    final equipmentType = info.equipmentType ?? '';
    if (pumpSn.isEmpty || equipmentType.isEmpty) {
      LogUtil()
          .logW(tag: TAG, msg: 'savePumpInfo skip: pumpSn/equipmentType empty');
      return false;
    }
    final result = await HttpManager()
        .post(CommonNetUrl.savePumpInfo, params: info.toJson());
    unawaited(PumpAiUploader.mirrorSavePumpInfo(info));
    final ok = result.isSuccess();
    LogUtil().logI(
      tag: TAG,
      msg: 'savePumpInfo sn=$pumpSn status=${info.pumpStatus} ok=$ok',
    );
    if (!ok) {
      LogUtil().logE(
        tag: TAG,
        msg: 'savePumpInfo failed: ${result.message ?? 'unknown'}',
      );
    }
    return ok;
  }

  /// 2.4.9 保存胰岛素泵预设基础率/大剂量。
  Future<bool> savePumpPresetValue(SavePumpPresetValueEntity entity) async {
    if (entity.pumpSn.isEmpty) {
      LogUtil().logW(tag: TAG, msg: 'savePumpPresetValue skip: pumpSn empty');
      return false;
    }
    final hasBasal = entity.pumpBasal?.isNotEmpty ?? false;
    final hasBolus = entity.pumpBolus?.isNotEmpty ?? false;
    if (!hasBasal && !hasBolus) {
      LogUtil().logW(tag: TAG, msg: 'savePumpPresetValue skip: no preset data');
      return false;
    }
    final result = await HttpManager().post(
      CommonNetUrl.savePumpPresetValue,
      params: entity.toJson(),
    );
    unawaited(PumpAiUploader.mirrorSavePumpPresetValue(entity));
    final ok = result.isSuccess();
    LogUtil().logI(
      tag: TAG,
      msg: 'savePumpPresetValue sn=${entity.pumpSn} total=${entity.totalDose} '
          'basal=${entity.pumpBasal?.length ?? 0} bolus=${entity.pumpBolus?.length ?? 0} ok=$ok',
    );
    if (!ok) {
      LogUtil().logE(
        tag: TAG,
        msg: 'savePumpPresetValue failed: ${result.message ?? 'unknown'}',
      );
    }
    return ok;
  }

  /// 上传胰岛素泵基础率/大剂量执行记录（对齐 cgm_dev MQTT BASAL_RATE_RECORD / BOLUS_RECORD）。
  Future<bool> savePumpExecution(SavePumpExecutionEntity entity) async {
    final pumpSn = entity.pumpSn ?? '';
    if (pumpSn.isEmpty) {
      LogUtil().logW(tag: TAG, msg: 'savePumpExecution skip: pumpSn empty');
      return false;
    }
    final hasBasal = (entity.pumpBasal?.isNotEmpty ?? false);
    final hasBolus = (entity.pumpBolus?.isNotEmpty ?? false);
    if (!hasBasal && !hasBolus) {
      LogUtil().logW(tag: TAG, msg: 'savePumpExecution skip: no records');
      return false;
    }
    final result = await HttpManager()
        .post(CommonNetUrl.savePumpExecution, params: entity.toJson());
    unawaited(PumpAiUploader.mirrorSavePumpExecution(entity));
    final ok = result.isSuccess();
    LogUtil().logI(
      tag: TAG,
      msg:
          'savePumpExecution sn=$pumpSn basal=${entity.pumpBasal?.length ?? 0} '
          'bolus=${entity.pumpBolus?.length ?? 0} ok=$ok',
    );
    if (!ok) {
      LogUtil().logE(
        tag: TAG,
        msg: 'savePumpExecution failed: ${result.message ?? 'unknown'}',
      );
    }
    return ok;
  }

  /// 上传胰岛素泵报警（对齐 cgm_dev MQTT PUMP_ALARM）。
  Future<bool> savePumpAlertInfo(List<SavePumpAlertInfoEntity> alerts) async {
    if (alerts.isEmpty) {
      LogUtil().logW(tag: TAG, msg: 'savePumpAlertInfo skip: empty list');
      return false;
    }
    for (final alert in alerts) {
      if ((alert.pumpSn ?? '').isEmpty ||
          (alert.alertTime ?? '').isEmpty ||
          alert.alertType == null ||
          alert.alarmStatus == null ||
          alert.recordIndex == null) {
        LogUtil().logW(tag: TAG, msg: 'savePumpAlertInfo skip: invalid item');
        return false;
      }
    }
    final payload = alerts.map((e) => e.toJson()).toList();
    final result =
        await HttpManager().post(CommonNetUrl.savePumpAlert, params: payload);
    unawaited(PumpAiUploader.mirrorSavePumpAlertInfo(alerts));
    final ok = result.isSuccess();
    LogUtil().logI(
      tag: TAG,
      msg: 'savePumpAlertInfo count=${alerts.length} ok=$ok',
    );
    if (!ok) {
      LogUtil().logE(
        tag: TAG,
        msg: 'savePumpAlertInfo failed: ${result.message ?? 'unknown'}',
      );
    }
    return ok;
  }

  //AI用户登录
  Future<String> aiLogin(String? phone) async {
    if ((phone ?? '').isEmpty) {
      return '';
    }
    String? registrationId = JPushManager().registrationId;
    Map<String, String> params = {};
    params['phone'] = phone ?? '';
    if (registrationId != null && registrationId.isNotEmpty) {
      params['registrationId'] = registrationId;
    } else {
      LogUtil().logD(tag: TAG, msg: 'registrationId = $registrationId');
    }
    ResultBean result = await HttpManager().post(CommonNetUrl.aiLogin,
        params: params, baseKey: HttpManager.baseAIDioKey);
    if (result.isSuccess()) {
      AiLoginInfoEntity? loginInfo =
          JsonConvert.fromJsonAsT<AiLoginInfoEntity>(result.content);
      String token = loginInfo?.token ?? '';
      if (loginInfo != null && token.isNotEmpty) {
        await LocalStorage.save(LocalStorageKey.AI_TOKEN_KEY, token);
        return token;
      } else {
        return '';
      }
    } else {
      LogUtil().logD(tag: TAG, msg: 'AI 用户登录失败');
      return '';
    }
  }

  //AI获取用户信息
  Future<AiUserInfoEntity?> aiGetUserInfo() async {
    ResultBean result = await HttpManager()
        .get(CommonNetUrl.aiGetUserInfo, baseKey: HttpManager.baseAIDioKey);
    if (result.isSuccess()) {
      AiUserInfoEntity? userInfo =
          JsonConvert.fromJsonAsT<AiUserInfoEntity>(result.content);
      if (userInfo != null) {
        return userInfo;
      } else {
        return null;
      }
    } else {
      LogUtil().logD(tag: TAG, msg: 'AI 获取用户信息失败');
      return null;
    }
  }

  //AI用户绑定设备
  Future<void> bindCGMDeviceToAI(String deviceSN, String? patientName,
      String? mobile, String? aiUserId, {String? deviceBoundTime}) async {
    Map<String, dynamic> params = {};
    params['name'] = patientName;
    params['phone'] = mobile;
    // params['age'] = loginInfo?.patient?.age ?? 0;
    params['isDeviceBound'] = true;
    params['deviceId'] = deviceSN;
    final String boundTime = (deviceBoundTime ?? '').trim();
    if (boundTime.isNotEmpty) {
      // CGM 启动时间，格式 yyyy-MM-dd HH:mm:ss
      params['deviceBoundTime'] = boundTime;
    }
    ResultBean result = await HttpManager().patch(
        '${CommonNetUrl.aiUpdateUserInfo}$aiUserId',
        params: params,
        baseKey: HttpManager.baseAIDioKey);
    if (result.isSuccess()) {
      LogUtil().logD(tag: TAG, msg: '绑定设备, AI更新用户信息成功');
    } else {
      LogUtil().logD(tag: TAG, msg: '绑定设备, AI更新用户信息失败');
    }
  }

  //AI用户解绑设备
  Future<void> unBindCGMDeviceToAI(
      String deviceSN, HSPatientModelData? patient) async {
    final String aiUserId = (patient?.aiUserId ?? '').trim();
    if (aiUserId.isEmpty) {
      LogUtil().logD(tag: TAG, msg: '解绑设备, AI更新用户信息跳过: aiUserId empty');
      return;
    }
    final String sn = deviceSN.trim();
    if (sn.isEmpty) {
      LogUtil().logD(tag: TAG, msg: '解绑设备, AI更新用户信息跳过: deviceSN empty');
      return;
    }
    Map<String, dynamic> params = {};
    params['name'] = patient?.patientName ?? '';
    params['phone'] = patient?.mobile ?? '';
    // params['age'] = patient?.age ?? 0;
    params['isDeviceBound'] = false;
    params['deviceId'] = sn;
    ResultBean result = await HttpManager().patch(
        '${CommonNetUrl.aiUpdateUserInfo}$aiUserId',
        params: params,
        baseKey: HttpManager.baseAIDioKey);
    if (result.isSuccess()) {
      LogUtil().logD(tag: TAG, msg: '解绑设备, AI更新用户信息成功');
    } else {
      LogUtil().logD(tag: TAG, msg: '解绑设备, AI更新用户信息失败');
    }
  }

  /// 同步患者基本信息到 AI（昵称/手机号/性别）。失败仅打日志，不影响主流程。
  Future<bool> updateAiUserBasicInfo({
    String? aiUserId,
    String? name,
    String? phone,
    String? sex,
  }) async {
    final String userId = (aiUserId ?? '').trim();
    if (userId.isEmpty) {
      LogUtil().logD(tag: TAG, msg: 'updateAiUserBasicInfo skip: aiUserId empty');
      return false;
    }
    final Map<String, dynamic> params = <String, dynamic>{};
    if (name != null) {
      params['name'] = name;
    }
    if (phone != null) {
      params['phone'] = phone;
    }
    final String? gender = _mapPatientSexToAiGender(sex);
    if (gender != null) {
      params['gender'] = gender;
    }
    if (params.isEmpty) {
      return false;
    }
    final ResultBean result = await HttpManager().patch(
      '${CommonNetUrl.aiUpdateUserInfo}$userId',
      params: params,
      baseKey: HttpManager.baseAIDioKey,
    );
    if (result.isSuccess()) {
      LogUtil().logD(tag: TAG, msg: 'AI更新用户基本信息成功');
      return true;
    }
    LogUtil().logD(
      tag: TAG,
      msg: 'AI更新用户基本信息失败: ${result.message ?? ''}',
    );
    return false;
  }

  static String? _mapPatientSexToAiGender(String? sex) {
    switch (sex) {
      case '0':
        return '男';
      case '1':
        return '女';
      default:
        return null;
    }
  }

  //ai获取报告列表
  Future<ReportsEntity?> getReportsList(String pageNumber, String pageSize,
      {String? startTime, String? endTime}) async {
    Map<String, String> params = {};
    params['pageNumber'] = pageNumber;
    params['pageSize'] = pageSize;
    if (startTime != null) {
      params['startTime'] = startTime;
    }
    if (endTime != null) {
      params['endTime'] = endTime;
    }
    ResultBean result = await HttpManager().get(CommonNetUrl.aiGetReports,
        params: params, baseKey: HttpManager.baseAIDioKey);
    if (result.isSuccess()) {
      ReportsEntity? reportList =
          JsonConvert.fromJsonAsT<ReportsEntity>(result.content);
      return reportList;
    } else {
      LogUtil().logD(tag: TAG, msg: '获取报告列表失败, mesg : ${result.message}');
      return null;
    }
  }

  //ai 获取报告详情
  Future<AiReportDetailsEntity?> getReportsDetails(String reportId) async {
    ResultBean result = await HttpManager().get(
        '${CommonNetUrl.aiGetReportsDetails}$reportId',
        baseKey: HttpManager.baseAIDioKey);
    if (result.isSuccess()) {
      AiReportDetailsEntity? reportDetails =
          JsonConvert.fromJsonAsT<AiReportDetailsEntity>(result.content);
      return reportDetails;
    } else {
      LogUtil().logD(tag: TAG, msg: '获取报告详情失败, mesg : ${result.message}');
      return null;
    }
  }

  // AI - 获取猜你想问数据
  Future<List<String>> getGuessQuestionData() async {
    ResultBean result = await HttpManager()
        .get(CommonNetUrl.aiGuessQuestion, baseKey: HttpManager.baseAIDioKey);
    if (result.isSuccess()) {
      final dynamic questionsData = result.content;
      if (questionsData is List) {
        return questionsData.map((item) => item?.toString() ?? '').toList();
      } else {
        final dynamic questionsData = result.content?['questions'];
        if (questionsData is List) {
          return questionsData.map((item) => item?.toString() ?? '').toList();
        }
      }
      return [];
    } else {
      LogUtil().logD(tag: TAG, msg: '获取猜你想问数据失败, mesg : ${result.message}');
      return [];
    }
  }

  // AI - 创建会话
  Future<String> createDialogue(Map<String, String> params) async {
    ResultBean result = await HttpManager().post(CommonNetUrl.aiCreateDialogue,
        params: params, baseKey: HttpManager.baseAIDioKey);
    Map contentMap = result.content as Map;
    String sessionId = contentMap['id']?.toString() ?? '';
    if (result.isSuccess()) {
      return sessionId;
    } else {
      LogUtil().logD(tag: TAG, msg: '创建会话失败, mesg : ${result.message}');
      return '';
    }
  }

  /// 解析单行 SSE `data:` 负载。仅处理已完整的一行，分片拼接由上层负责。
  static Map<String, dynamic>? _parseSseJsonLine(String line) {
    final String t = line.trim();
    if (t.isEmpty) return null;
    if (t == 'data: [DONE]' || t == '[DONE]') return null;
    if (!t.startsWith('data:')) return null;
    final String pure = t.substring(5).trim();
    if (pure.isEmpty) return null;
    try {
      final dynamic decoded = jsonDecode(pure);
      if (decoded is Map<String, dynamic> && decoded.isNotEmpty) {
        return decoded;
      }
    } catch (e) {
      LogUtil().logD(tag: TAG, msg: '解析 SSE 行失败: $e, raw=$pure');
    }
    return null;
  }

  /// 兼容：部分网关返回整行 JSON（无 `data:` 前缀）或 NDJSON。
  static Map<String, dynamic>? _parseSseOrJsonLine(String line) {
    final Map<String, dynamic>? sse = _parseSseJsonLine(line);
    if (sse != null) return sse;
    final String t = line.trim();
    if (t.isEmpty || t == '[DONE]') return null;
    try {
      final dynamic decoded = jsonDecode(t);
      if (decoded is Map<String, dynamic> && decoded.isNotEmpty) {
        return decoded;
      }
    } catch (_) {}
    return null;
  }

  // AI - 发送消息（SSE 解析为 [AiChatStreamChunk]）
  Stream<AiChatStreamChunk> sendMessage(bool isSOP, Map<String, dynamic> params,
      CancelToken? cancelToken) async* {
    final httpManager = HttpManager();
    final dio = httpManager.getDio(HttpManager.baseAIDioKey);
    try {
      String url;
      if (isSOP) {
        url = CommonNetUrl.sopAdvice;
      } else {
        url = CommonNetUrl.aiSendMessage;
      }
      if (!url.startsWith('http')) {
        url = httpManager.baseAIUrl + url;
      }
      // 与其它 AI 接口（HttpManager + AITokenInterceptor）一致，显式携带 Bearer，避免仅传 Options 时未合并到拦截器头
      final Map<String, dynamic> chatHeaders = <String, dynamic>{
        'content-Type': 'application/json',
      };
      final String? aiBearer =
          await LocalStorage.get(LocalStorageKey.AI_TOKEN_KEY);
      if (aiBearer != null && aiBearer.isNotEmpty) {
        chatHeaders['Authorization'] = 'Bearer $aiBearer';
      }
      final Response<ResponseBody> response = await dio.post<ResponseBody>(
        url,
        data: params,
        cancelToken: cancelToken,
        options: Options(
          headers: chatHeaders,
          responseType: ResponseType.stream,
          validateStatus: (status) => status! >= 200 && status < 300,
        ),
      );
      final Stream<List<int>> byteStream = response.data!.stream;
      String pending = '';
      final StringBuffer sseRaw = StringBuffer();
      await for (List<int> chunkBytes in byteStream) {
        if (cancelToken?.isCancelled ?? false) break;
        final String decoded = utf8.decode(chunkBytes);
        sseRaw.write(decoded);
        pending += decoded;
        final List<String> lines = pending.split(RegExp(r'\r?\n'));
        pending = lines.removeLast();
        for (final String line in lines) {
          final Map<String, dynamic>? chunkJson = _parseSseOrJsonLine(line);
          if (chunkJson != null) {
            yield AiChatStreamChunk.fromSseMap(chunkJson);
          }
        }
      }
      if (pending.isNotEmpty) {
        final Map<String, dynamic>? chunkJson = _parseSseOrJsonLine(pending);
        if (chunkJson != null) {
          yield AiChatStreamChunk.fromSseMap(chunkJson);
        }
      }
    } catch (e) {
      LogUtil().logD(tag: TAG, msg: '发送消息失败, mesg : $e.message');
      rethrow;
    }
  }

  // AI - 获取历史对话
  Future<List<AiHistoryDialogueEntity>?> getHistoryDialogue(
      Map<String, String> params) async {
    final AiHistoryDialoguePageEntity? page =
        await getHistoryDialoguePage(params);
    return page?.items;
  }

  // AI - 获取历史对话分页
  Future<AiHistoryDialoguePageEntity?> getHistoryDialoguePage(
      Map<String, String> params) async {
    ResultBean result = await HttpManager().get(CommonNetUrl.aiHistoryDialogue,
        params: params, baseKey: HttpManager.baseAIDioKey);
    if (result.isSuccess()) {
      final AiHistoryDialoguePageEntity? page =
          AiHistoryDialoguePageEntity.fromApiContent(result.content);
      if (page != null) {
        return page;
      }
      LogUtil().logD(
          tag: TAG,
          msg: '获取历史对话成功但数据结构异常, contentType: ${result.content.runtimeType}');
      return const AiHistoryDialoguePageEntity(
        items: <AiHistoryDialogueEntity>[],
        total: 0,
      );
    } else {
      LogUtil().logD(tag: TAG, msg: '获取历史对话失败, mesg : ${result.message}');
      return null;
    }
  }

  //分批上传CGM数据；全部批次成功返回 true，无数据视为成功。
  Future<bool> batchUploadCgmData(
      List<CgmDataData> uploadData, String? cgmSN, int sensorType) async {
    if (uploadData.isEmpty) {
      LogUtil().logE(tag: TAG, msg: '分批上传CGM数据：无待上传数据，视为成功');
      return true;
    }
    const batchSize = 1000; // 每批次最大上传数量
    int totalBatches = (uploadData.length / batchSize).ceil(); // 总批次数
    LogUtil().logE(
        tag: TAG,
        msg: '开始分批上传CGM数据，总数量: ${uploadData.length}, 总批次数: $totalBatches');
    bool allSuccess = true;
    try {
      for (int batchIndex = 0; batchIndex < totalBatches; batchIndex++) {
        // 计算当前批次的起始和结束索引
        int startIndex = batchIndex * batchSize;
        int endIndex = (startIndex + batchSize < uploadData.length)
            ? startIndex + batchSize
            : uploadData.length;

        // 获取当前批次的数据
        List<CgmDataData> currentBatch =
            uploadData.sublist(startIndex, endIndex);

        LogUtil().logE(
            tag: TAG,
            msg:
                '上传第 ${batchIndex + 1}/$totalBatches 批数据，数量: ${currentBatch.length}');

        // 执行单批次上传
        bool batchSuccess = await _uploadSingleBatch(currentBatch);

        if (batchSuccess) {
          // 当前批次上传成功，立即更新该批次数据的上传状态
          await _updateBatchUploadStatus(currentBatch, cgmSN, sensorType);
          LogUtil().logE(tag: TAG, msg: '第 ${batchIndex + 1} 批数据上传成功，已更新上传状态');
        } else {
          allSuccess = false;
          LogUtil().logE(tag: TAG, msg: '第 ${batchIndex + 1} 批数据上传失败');
        }
      }
    } catch (e) {
      allSuccess = false;
      LogUtil().logE(tag: TAG, msg: '分批上传过程中发生异常: $e');
    }
    return allSuccess;
  }

  Future<bool> _uploadSingleBatch(List<CgmDataData> batchData) async {
    try {
      // 将批次数据转换为上传实体
      AiUploadGluDataEntity uploadEntity = AiUploadGluDataEntity();
      List<AiUploadGluDataRecords> cgmDataList = [];
      for (var cgmData in batchData) {
        uploadEntity.deviceSN = cgmData.cgmSN;
        uploadEntity.manuFactor = cgmData.manufactor;
        AiUploadGluDataRecords records = AiUploadGluDataRecords();
        records.value = cgmData.value;
        records.measureTime = cgmData.measureTime;
        cgmDataList.add(records);
      }
      uploadEntity.dataType = 'CGM';
      uploadEntity.records = cgmDataList;

      LogUtil().logE(tag: TAG, msg: '上传批次数据大小: ${cgmDataList.length}');

      // 执行上传请求
      ResultBean result = await HttpManager().post(CommonNetUrl.aiUploadGluData,
          params: json.encode(uploadEntity), baseKey: HttpManager.baseAIDioKey);

      // 检查上传结果
      if (result.isSuccess()) {
        return true;
      } else {
        return false;
      }
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '单批次上传异常: $e');
      return false;
    }
  }

  /// 更新单个批次数据的上传状态
  Future<void> _updateBatchUploadStatus(
      List<CgmDataData> batchData, String? cgmSN, int sensorType) async {
    try {
      LogUtil().logE(tag: TAG, msg: '开始更新 ${batchData.length} 条批次数据的上传状态');

      List<CgmDataCompanion> companionList = [];
      for (var data in batchData) {
        CgmDataCompanion companion =
            data.copyWith(needUpload: false).toCompanion(false);
        companionList.add(companion);
      }

      // 根据传感器类型插入数据
      if (sensorType == SensorType.LIBRE2_TYPE) {
        await DBUtil().insertLibre2CgmDataList(companionList, cgmSN ?? '');
      } else {
        await DBUtil().insertCgmDataList(companionList, cgmSN ?? '');
      }

      LogUtil().logE(tag: TAG, msg: '批次上传状态更新完成');
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '更新批次上传状态异常: $e');
    }
  }

  //上传文件（旧中转接口，保留兼容）
  Future<UploadResult> aiUploadFiles(
      {required String filePath,
      Function(String, int, int)? onProgress,
      CancelToken? cancelToken,
      Function(String)? onCancel,
      Function(String, String)? onError,
      String? taskId,
      Function(String)? onTaskId}) async {
    return UploadManager().uploadSingleFile(
        url: CommonNetUrl.aiUploadFiles,
        filePath: filePath,
        onProgress: onProgress,
        onCancel: onCancel,
        onError: onError,
        cancelToken: cancelToken,
        taskId: taskId,
        onTaskId: onTaskId,
        baseKey: HttpManager.baseAIDioKey);
  }

  /// 获取 OSS 直传预签名
  Future<Map<String, dynamic>?> aiCreateOssUploadSign({
    required String contentType,
    String? extension,
    String? fileName,
  }) async {
    final Map<String, dynamic> params = <String, dynamic>{
      'contentType': contentType,
    };
    if (extension != null && extension.isNotEmpty) {
      params['extension'] = extension;
    }
    if (fileName != null && fileName.isNotEmpty) {
      params['fileName'] = fileName;
    }
    final ResultBean result = await HttpManager().post(
      CommonNetUrl.aiOssUploadSign,
      params: params,
      baseKey: HttpManager.baseAIDioKey,
    );
    if (!result.isSuccess() || result.content is! Map) {
      LogUtil().logD(tag: TAG, msg: 'aiCreateOssUploadSign failed: ${result.message}');
      return null;
    }
    return Map<String, dynamic>.from(result.content as Map);
  }

  /// 图片优先直传 OSS；失败回退旧 /v1/uploadFiles，保证业务可用。
  Future<UploadResult> aiUploadFilesPreferDirect({
    required String filePath,
    required String type,
    Function(String, int, int)? onProgress,
    CancelToken? cancelToken,
    Function(String)? onCancel,
    Function(String, String)? onError,
    String? taskId,
    Function(String)? onTaskId,
  }) async {
    if (type == 'image') {
      final UploadResult direct = await UploadManager().uploadSingleFileDirectOss(
        filePath: filePath,
        onProgress: onProgress,
        onCancel: onCancel,
        onError: onError,
        cancelToken: cancelToken,
        taskId: taskId,
        onTaskId: onTaskId,
        signProvider: ({
          required String contentType,
          String? extension,
          String? fileName,
        }) =>
            aiCreateOssUploadSign(
              contentType: contentType,
              extension: extension,
              fileName: fileName,
            ),
      );
      if (direct.isSuccess) {
        return direct;
      }
      LogUtil().logD(
        tag: TAG,
        msg: 'direct OSS upload failed, fallback to /v1/uploadFiles: ${direct.message}',
      );
    }
    return aiUploadFiles(
      filePath: filePath,
      onProgress: onProgress,
      cancelToken: cancelToken,
      onCancel: onCancel,
      onError: onError,
      taskId: taskId,
      onTaskId: onTaskId,
    );
  }

  ///取消上传
  Future<void> aiCancelUpload(String taskId) {
    return UploadManager().cancelUpload(taskId);
  }

  //AI获取会话列表
  Future<String> getDialogueList() async {
    ResultBean result = await HttpManager()
        .get(CommonNetUrl.aiGetDialogue, baseKey: HttpManager.baseAIDioKey);
    List contentList = result.content as List;
    Map contentMap = contentList.first;
    String sessionId = contentMap['id']?.toString() ?? '';
    if (result.isSuccess()) {
      return sessionId;
    } else {
      LogUtil().logD(tag: TAG, msg: '获取会话列表失败, mesg : ${result.message}');
      return '';
    }
  }

  /// SOP 逐题提交答案（POST `/v1/sop/answer`）
  Future<SopSessionAnswerResult?> submitSopSessionAnswer({
    required String sessionId,
    required String sopType,
    required String questionId,
    required String questionText,
    required String answer,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{
      'sessionId': sessionId,
      'sopType': sopType,
      'questionId': questionId,
      'questionText': questionText,
      'answer': answer,
    };
    final ResultBean result = await HttpManager().post(
        CommonNetUrl.sopSessionAnswer,
        params: body,
        baseKey: HttpManager.baseAIDioKey);
    if (!result.isSuccess() || result.content is! Map) {
      LogUtil().logD(tag: TAG, msg: 'SOP 提交答案失败: ${result.message}');
      return null;
    }
    final Map<String, dynamic> root =
        Map<String, dynamic>.from(result.content as Map);
    final dynamic data = root['data'];
    Map<String, dynamic>? payload;
    if (data is Map) {
      payload = Map<String, dynamic>.from(data);
    } else {
      final String? st = root['status']?.toString();
      if (st == 'ongoing' || st == 'done') {
        payload = root;
      } else {
        LogUtil()
            .logD(tag: TAG, msg: 'SOP 提交答案无 data 字段: ${root.keys.join(",")}');
        return null;
      }
    }
    final SopSessionAnswerResult? parsed =
        SopSessionAnswerResult.fromApiData(payload);
    if (parsed == null) {
      LogUtil().logD(
          tag: TAG, msg: 'SOP 提交答案 data 无法解析: status=${payload['status']}');
    }
    return parsed;
  }

  int _aiBusinessCode(Map<String, dynamic> root) {
    final dynamic c = root['code'];
    if (c is num) return c.toInt();
    return int.tryParse(c?.toString() ?? '') ?? -1;
  }

  /// GET `/v1/glucose/overview`
  Future<GlucoseOverviewCardData?> getGlucoseOverview() async {
    try {
      final ResultBean result = await HttpManager().get(
        CommonNetUrl.glucoseOverview,
        baseKey: HttpManager.baseAIDioKey,
      );
      if (!result.isSuccess()) {
        LogUtil().logD(
          tag: TAG,
          msg:
              'getGlucoseOverview: HTTP 层失败 status=${result.status} code=${result.code} msg=${result.message}',
        );
        return null;
      }
      if (result.content is! Map) {
        LogUtil().logD(
          tag: TAG,
          msg:
              'getGlucoseOverview: content 非 Map，实际类型=${result.content.runtimeType}',
        );
        return null;
      }
      final Map<String, dynamic> root =
          Map<String, dynamic>.from(result.content as Map);
      final int biz = _aiBusinessCode(root);
      if (biz != 0) {
        LogUtil().logD(
          tag: TAG,
          msg:
              'getGlucoseOverview: 业务 code=$biz（非 0）message=${root['message']} keys=${root.keys.toList()}',
        );
        return null;
      }
      final dynamic data = root['data'];
      if (data is! Map) {
        LogUtil().logD(
          tag: TAG,
          msg: 'getGlucoseOverview: data 缺失或非 Map，实际类型=${data.runtimeType}',
        );
        return null;
      }
      final Map<String, dynamic> dataMap = Map<String, dynamic>.from(data);
      final GlucoseOverviewCardData card =
          GlucoseOverviewCardData.fromApiMap(dataMap);
      LogUtil().logD(
        tag: TAG,
        msg: 'getGlucoseOverview: 成功 isDeviceBound=${card.isDeviceBound} '
            'dataInsufficient=${card.dataInsufficient} cgmData 条数=${card.points.length} '
            'summaryLen=${card.summary.length} '
            'overviewRoundId=${card.overviewRoundId} '
            'needsOverviewAdvice=${card.needsOverviewAdvice}',
      );
      return card;
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: 'getGlucoseOverview 异常: $e');
      return null;
    }
  }

  /// POST `/v1/glucose/overview/answer`（与 `/v1/chat`、`/v1/sop/answer` 不同）
  Future<GlucoseOverviewAnswerResult?> postGlucoseOverviewAnswer({
    required String overviewRoundId,
    required String sessionId,
    required String questionId,
    required String answer,
  }) async {
    try {
      final Map<String, dynamic> body = <String, dynamic>{
        'overviewRoundId': overviewRoundId,
        'sessionId': sessionId,
        'questionId': questionId,
        'answer': answer,
      };
      final ResultBean result = await HttpManager().post(
        CommonNetUrl.glucoseOverviewAnswer,
        params: body,
        baseKey: HttpManager.baseAIDioKey,
      );
      if (!result.isSuccess() || result.content is! Map) {
        return null;
      }
      final Map<String, dynamic> root =
          Map<String, dynamic>.from(result.content as Map);
      final int biz = _aiBusinessCode(root);
      if (biz != 0 && biz != 409) {
        return null;
      }
      return GlucoseOverviewAnswerResult.fromApiRoot(root);
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: 'postGlucoseOverviewAnswer 异常: $e');
      return null;
    }
  }

  /// POST `/v1/glucose/overview/advice`（SSE 流式 C1 建议）
  Stream<AiChatStreamChunk> sendGlucoseOverviewAdvice({
    required String overviewRoundId,
    required String sessionId,
    CancelToken? cancelToken,
  }) async* {
    final httpManager = HttpManager();
    final dio = httpManager.getDio(HttpManager.baseAIDioKey);
    final Map<String, dynamic> params = <String, dynamic>{
      'overviewRoundId': overviewRoundId,
      'sessionId': sessionId,
    };
    try {
      String url = CommonNetUrl.glucoseOverviewAdvice;
      if (!url.startsWith('http')) {
        url = httpManager.baseAIUrl + url;
      }
      final Map<String, dynamic> headers = <String, dynamic>{
        'content-Type': 'application/json',
      };
      final String? aiBearer =
          await LocalStorage.get(LocalStorageKey.AI_TOKEN_KEY);
      if (aiBearer != null && aiBearer.isNotEmpty) {
        headers['Authorization'] = 'Bearer $aiBearer';
      }
      final Response<ResponseBody> response = await dio.post<ResponseBody>(
        url,
        data: params,
        cancelToken: cancelToken,
        options: Options(
          headers: headers,
          responseType: ResponseType.stream,
          validateStatus: (status) => status! >= 200 && status < 300,
        ),
      );
      final Stream<List<int>> byteStream = response.data!.stream;
      String pending = '';
      await for (List<int> chunkBytes in byteStream) {
        if (cancelToken?.isCancelled ?? false) break;
        pending += utf8.decode(chunkBytes);
        final List<String> lines = pending.split(RegExp(r'\r?\n'));
        pending = lines.removeLast();
        for (final String line in lines) {
          final Map<String, dynamic>? chunkJson = _parseSseOrJsonLine(line);
          if (chunkJson != null) {
            yield AiChatStreamChunk.fromSseMap(chunkJson);
          }
        }
      }
      if (pending.isNotEmpty) {
        final Map<String, dynamic>? chunkJson = _parseSseOrJsonLine(pending);
        if (chunkJson != null) {
          yield AiChatStreamChunk.fromSseMap(chunkJson);
        }
      }
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: 'sendGlucoseOverviewAdvice 失败: $e');
      rethrow;
    }
  }

  /// SOP 结束后更新用户 Profile（POST `/v1/sop/complete`）
  Future<SopCompleteResult?> sopComplete({
    required String sopType,
    required String sessionId,
    required Map<String, dynamic> collected,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{
      'sopType': sopType,
      'sessionId': sessionId,
      'collected': collected,
    };
    try {
      final ResultBean result = await HttpManager().post(
        CommonNetUrl.sopComplete,
        params: body,
        baseKey: HttpManager.baseAIDioKey,
      );
      if (!result.isSuccess()) {
        LogUtil().logE(tag: TAG, msg: 'sop/complete 失败: ${result.message}');
        return null;
      }
      if (result.content is Map) {
        return SopCompleteResult.fromApiRoot(
          Map<String, dynamic>.from(result.content as Map),
        );
      }
      return const SopCompleteResult();
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: 'sop/complete 异常: $e');
      return null;
    }
  }
}
