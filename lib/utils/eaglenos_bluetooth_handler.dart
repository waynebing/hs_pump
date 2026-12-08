import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/channels/ble_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/common_widget/loading_dialog.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/eaglenos/cgm/device_status.dart';
import 'package:ecare_health_flutter/eaglenos/cgm/measurement_data.dart';
import 'package:ecare_health_flutter/eaglenos/eaglenos_cgm_operator.dart';
import 'package:ecare_health_flutter/entity/bluetooth_device_entity.dart';
import 'package:ecare_health_flutter/entity/cgm_active_entity.dart';
import 'package:ecare_health_flutter/entity/cgm_data_entity.dart';
import 'package:ecare_health_flutter/entity/cgm_entity.dart';
import 'package:ecare_health_flutter/entity/cgm_info_entity.dart';
import 'package:ecare_health_flutter/entity/upload_cgm_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';

class BluetoothHandler {
  final String TAG = 'BluetoothHandler';
  static final BluetoothHandler _instance = BluetoothHandler._internal();
  factory BluetoothHandler() => _instance;
  BluetoothHandler._internal() {
    EventBus().on(EventBusName.EAGLENOS_BIND_EAGLENOS_DEVICE, _eaglenosCGMBind);
    EventBus().on(EventBusName.EAGLENOS_BIND_PATIENT, _eaglenosCGMBindPatient);
    initEaglenosEventBus();
  }

  void unInit() {
    _stopTimer();
    isSyncCgmData = false;
    uploadCGMCancelToken?.cancel();
    downloadCGMCancelToken?.cancel();
    if (_adapterStateSubscription != null) {
      _adapterStateSubscription!.cancel();
      _adapterStateSubscription = null;
    }
    EventBus().off(EventBusName.EAGLENOS_BIND_EAGLENOS_DEVICE, _eaglenosCGMBind);
    EventBus().off(EventBusName.EAGLENOS_BIND_PATIENT, _eaglenosCGMBindPatient);
    unInitEaglenosEventBus();
  }

  //Eaglenos CGM
  BluetoothDeviceEntity? mBluetoothDevice;
  int mSensorType = SensorType.EAGLENOS_TYPE;
  String? mCgmSN;
  //预热期间数据最后一条的序号
  int warmUpLastIndex = 20;
  //是否正在同步数据
  bool isSyncCgmData = false;
  StreamSubscription? _adapterStateSubscription;
  //请求超时倒计时
  Timer? _timer;
  int countDownTime = 0;
  //超时后取消当前网络请求
  CancelToken? uploadCGMCancelToken;
  CancelToken? downloadCGMCancelToken;

  Future<void> _eaglenosCGMBind(device) async{
    mBluetoothDevice = device;
    EaglenosCgmOperator.instance.getRunTime(mBluetoothDevice?.bluetoothName ?? '',
        mBluetoothDevice?.macAddress ?? '');
  }

  //绑定设备成功, 绑定患者
  Future<void> _eaglenosCGMBindPatient(companion) async {
    BindDeviceCompanion bindDevice = companion;
    mCgmSN = bindDevice.deviceSN.value;
    CgmInfoEntity cgmInfo = CgmInfoEntity();
    cgmInfo.mSensorSN = bindDevice.deviceSN.value;
    cgmInfo.mStartTime = bindDevice.bindTime.value;
    cgmInfo.mSensorRunTime = 0;
    //匹配患者
    await queryBindPatient(cgmInfo, 0);
    await _bindCGMDevice('', cgmInfo.mStartTime ?? '', bindDevice.deviceMac.value ?? '');
    _synCgmData();
  }

  //同步CGM数据
  Future _synCgmData() async{
    LogUtil().logE(tag: TAG, msg: 'isSyncCgmData = ${isSyncCgmData}');
    if(isSyncCgmData)
    {
      LogUtil().logE(tag: TAG, msg: '正在同步血糖数据');
      return;
    }
    isSyncCgmData = true;
    HSPatientModelData? patient = await DBUtil().getSinglePatient();
    List<CgmDataData> uploadData = await DBUtil().getPatientUploadData(patient?.cgmSn ?? '');
    if (uploadData.isEmpty)
    {
      await _downloadCgmData(patient);
    } else {
      await _uploadCgmData(uploadData,patient);
    }
    await LocalStorage.save(LocalStorageKey.TIME_SYNC_CGM_DATA, MyDateUtil.formatyDateMdHmss(DateTime.now()));
    isSyncCgmData = false;
  }

  //获取历史CGM数据（v2 分页接口）
  Future _downloadCgmData(HSPatientModelData? patient) async {
    if(await NetUtils.isNetWorkConnected())
    {
      if(patient != null && (mCgmSN ?? '').isNotEmpty){
        //网络请求超时倒计时
        _startTimeOutTimer();
        downloadCGMCancelToken = CancelToken();
        Map<String,dynamic> params = {};
        params['cgmSN'] = mCgmSN;
        if(patient.patientId != -1) {
          params['patientId'] = patient.patientId;
        }
        params['pageNum'] = 1;
        params['pageSize'] = 20000;
        ResultBean ret = await HttpManager().post(
          CommonNetUrl.cgmDatalist,
          params: params,
          cancelToken: downloadCGMCancelToken,
        );
        _stopTimer();
        if (ret.isSuccess())
        {
          CgmDataEntity? pageData =
              JsonConvert.fromJsonAsT<CgmDataEntity>(ret.content);
          List<CgmEntity> cgmList = pageData?.rows ?? [];
          LogUtil().logE(tag: TAG, msg: '_downloadCgmData length = ${cgmList.length}');
          if(cgmList.isNotEmpty) {
            List<CgmDataCompanion> companionList = [];
            for (var cgmData in cgmList) {
              CgmDataData cgmDataData = CgmDataData(
                  patientId: patient.patientId, index: int.parse(cgmData.index ?? '0'),
                  value: cgmData.value ?? 0, originalValue: cgmData.originalValue,measureTime: cgmData.measureTime ?? '',
                  dataType: cgmData.dataType ?? 2, cgmSN: cgmData.cgmSN ?? '',
                  manufactor: cgmData.manufactor ?? '', needUpload: false);
              CgmDataCompanion companion = cgmDataData.toCompanion(false);
              companionList.add(companion);
            }
            await DBUtil().clearCgmDataDB();
            await DBUtil().insertCgmDataList(companionList, mCgmSN ?? '');
            EventBus().emit(EventBusName.REFRESH_CGM_LOCAL_DATA);
          }
        }
      }
    }
  }

  //批量上传CGM数据
  Future _uploadCgmData(List<CgmDataData> uploadData,HSPatientModelData? patient) async {
    if(await NetUtils.isNetWorkConnected())
    {
      if(patient != null){
        //只有一条实时值时,不上传
        if(uploadData.length == 1 && uploadData[0].index == 100001) {
        } else {
          List<UploadCgmEntity> cgmDataList = [];
          for (var cgmData in uploadData)
          {
            UploadCgmEntity uploadCgm = UploadCgmEntity();
            uploadCgm.patientId = patient.patientId;
            uploadCgm.cgmSN = cgmData.cgmSN;
            uploadCgm.manufactor = cgmData.manufactor;
            uploadCgm.measureTime = cgmData.measureTime;
            uploadCgm.value = cgmData.value;
            uploadCgm.dataType = cgmData.dataType;
            uploadCgm.index = cgmData.index;
            uploadCgm.originalValue = cgmData.originalValue;
            cgmDataList.add(uploadCgm);
          }
          LogUtil().logE(tag: TAG, msg: 'upload cgmDataList size = ${cgmDataList.length}');
          //网络请求超时倒计时
          _startTimeOutTimer();
          uploadCGMCancelToken = CancelToken();
          ResultBean result = await HttpManager().post(CommonNetUrl.uploadCgmData,params: json.encode(cgmDataList),cancelToken: uploadCGMCancelToken);
          _stopTimer();
          if (result.isSuccess()) {
            await Future.delayed(const Duration(milliseconds: 3000));
            await _downloadCgmData(patient);
          }
        }
      }
    }
  }

  Future _startTimeOutTimer() async {
    //先停止之前的定时器
    _stopTimer();
    _timer = Timer.periodic(Duration(seconds: 1), (timer) {
      countDownTime++;
      // 计时器执行完成后释放资源
      if(countDownTime >= HttpManager().TIMEOUT) {
        countDownTime = 0;
        _timer?.cancel();
        _timer = null;
        isSyncCgmData = false;
        uploadCGMCancelToken?.cancel();
        downloadCGMCancelToken?.cancel();
      }
    });
  }

  void _stopTimer() {
    countDownTime = 0;
    _timer?.cancel();
    _timer = null;
  }

  //保存患者信息
  Future queryBindPatient(CgmInfoEntity cgmInfo, int offset) async {
    HSPatientModelData? patient = await DBUtil().getSinglePatient();
    int patientId = -1;
    String patientName = '';
    String cgmSN = cgmInfo.mSensorSN ?? '';
    String cgmStartTime = cgmInfo.mStartTime ?? '';
    int cgmStudyStatus = (cgmInfo.mSensorRunTime ?? 0) >= (14 * 24 * 60) ? 2 : 1;

    HSPatientModelCompanion companion;
    if (patient == null) {
      companion = HSPatientModelCompanion.insert(
          patientId: patientId,
          patientName: patientName,
          cgmSn: cgmSN,
          cgmStartTime: cgmStartTime,
          cgmStudyStatus: cgmStudyStatus,
          mobile: Value(''),
          cgmDataOffset: offset, cgmStatus: Value(0),sex: Value('2'), sensorType: Value(mSensorType));
    } else {
      if (cgmInfo.mSensorSN != patient.cgmSn) {
        await DBUtil().clearCgmDataDB();
      }
      companion = patient
          .copyWith(
          cgmSn: cgmSN,
          cgmStartTime: cgmStartTime,
          cgmStudyStatus: cgmStudyStatus,
          cgmDataOffset: offset, cgmStatus: Value(cgmInfo.mState), sensorType: Value(mSensorType))
          .toCompanion(false);
    }
    await DBUtil().insertPatientData(companion);
  }

  //绑定CGM设备
  Future _bindCGMDevice(String cgmSN,String startTime,String cgmMac) async {
    HSPatientModelData? patient = await DBUtil().getSinglePatient();
    int patientId = patient?.patientId ?? -1;
    //获取设备信息
    DeviceData? deviceData = await _getDeviceData();
    //获取本地已绑定的CGM设备
    List<BindDeviceData> mBindDeviceList = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_CGM);
    BindDeviceCompanion companion;
    //已有绑定的设备
    if(mBindDeviceList.isNotEmpty) {
      companion = mBindDeviceList[0].copyWith(patientId: patientId,
          deviceSN: mCgmSN ?? '', bindTime: startTime, categoryName: deviceData?.categoryName,
          categoryType: deviceData?.categoryType, equipmentName: deviceData?.equipmentName,
          manufacturer: deviceData?.manufacturer, equipmentType: deviceData?.equipmentType,
          communicationMethod: int.parse((deviceData?.communicationMethod ?? '0'))).toCompanion(false);
      //本地已经绑定了设备,且SN号本次扫描的设备SN不同, 调同步CGM状态接口
      if(mBindDeviceList[0].deviceSN != cgmSN) {
        //CGM状态同步
        _cgmActiveToService(patient, mCgmSN ?? '', deviceData?.equipmentType ?? '', startTime, cgmMac);
      }
    } else { //未绑定设备
      companion = BindDeviceCompanion.insert(patientId: patientId, deviceSN: mCgmSN ?? '',bindTime: startTime,
          categoryName: deviceData?.categoryName ?? '', categoryType: deviceData?.categoryType ?? '',
          equipmentName: deviceData?.equipmentName ?? '', manufacturer: deviceData?.manufacturer ?? '',
          equipmentType: deviceData?.equipmentType ?? '',
          communicationMethod: int.parse((deviceData?.communicationMethod ?? '0')),
          status: Value('1'),unBindTime: Value(''));
      //未绑定设备,调用CGM状态同步接口
      _cgmActiveToService(patient, mCgmSN ?? '', deviceData?.equipmentType ?? '', startTime, cgmMac);
    }
    await DBUtil().insertBindDevice(companion);
    //通知我的设备列表刷新
    EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
  }

  //同步CGM状态
  Future _cgmActiveToService(HSPatientModelData? patient, String cgmSN, String manufacturer,String activeTime,String cgmMac) async {
    if (activeTime.isNotEmpty) {
      List<CGMActiveEntity> activeList = [];
      CGMActiveEntity cgmActive = CGMActiveEntity();
      cgmActive.patientId = patient?.patientId ?? -1;
      cgmActive.cgmSN = cgmSN;
      cgmActive.translatorSN = '';
      cgmActive.manufactor = manufacturer;
      cgmActive.activeTime = activeTime;
      if(cgmMac.isNotEmpty) {
        if(Platform.isAndroid) {
          cgmActive.cgmMac = cgmMac;
        } else if(Platform.isIOS) {
          cgmActive.btUniqueCode = cgmMac;
        }
      }
      activeList.add(cgmActive);
      ResultBean ret = await HttpManager().post(CommonNetUrl.uploadCgmState, params: activeList);
      if (ret.isSuccess()) {
        LogUtil().logE(tag: TAG, msg: '_cgmActiveToService == Success');
        HttpRequestManager().bindCGMDeviceToAI(cgmSN, patient?.patientName, patient?.mobile, patient?.aiUserId,
            deviceBoundTime: activeTime);
      } else {
        LogUtil().logE(
            tag: TAG,
            msg: '_cgmActiveToService == ${ret.message ?? '设备绑定失败'}');
      }
    } else {
      LogUtil().logE(tag: TAG, msg: '_cgmActiveToService patient = null ');
    }
  }

  //获取设备信息
  Future<DeviceData?> _getDeviceData() async {
    List<DeviceData> deviceDataList = await DBUtil().getDeviceList(categoryType: DeviceCategoryType.DEVICE_CGM);
    DeviceData? deviceData;
    if(deviceDataList.isNotEmpty) {
      for (var device in deviceDataList) {
        if(device.equipmentType == EquipmentType.EQUIPMENT_EAGLENOS) {
          deviceData = device;
          break;
        }
      }
    }
    if(deviceData == null) {
      String categoryType = DeviceCategoryType.DEVICE_CGM;
      String categoryName = DeviceCategoryName.DEVICE_CGM_NAME;
      String equipmentType = '';
      String equipmentName = '';
      String manufacturer = '';
      String communicationMethod = '';
      equipmentType = EquipmentType.EQUIPMENT_EAGLENOS;
      equipmentName = CGMEquipmentName.EQUIPMENT_EAGLENOS;
      manufacturer = EquipmentType.EQUIPMENT_EAGLENOS;
      communicationMethod = '2'; //蓝牙
      deviceData ??= DeviceData(categoryType: categoryType, categoryName: categoryName,
          equipmentType: equipmentType, equipmentName: equipmentName, manufacturer: manufacturer,
          communicationMethod: communicationMethod);
    }
    return deviceData;
  }

  void initEaglenosEventBus() {
    EventBus().on(EventBusName.EAGLENOS_CGM_DEVICE_STATE_CHANGE, _eaglenosDeviceStateChange);
    EventBus().on(EventBusName.CGM_DEVICE_STATUS_RESULT, _eaglenosDeviceStatusResult);
    EventBus().on(EventBusName.CGM_RUN_TIME_RESULT, _eaglenosCGMRunTimeResult);
    EventBus().on(EventBusName.CGM_START_TIME_RESULT, _eaglenosStartTimeResult);
    EventBus().on(EventBusName.EAGLENOS_REALTIME_VALUE, _saveBluetoothValue);
    EventBus().on(EventBusName.HANDLE_COMMAND_ERROR, _handleCommandError);
    EventBus().on(EventBusName.EAGLENOS_HISTORY_GLU_RESULT, _checkHistoricalResult);
    EventBus().on(EventBusName.EAGLENOS_SENSOR_FAILURE, _eaglenosSensorFailure);
    EventBus().on(EventBusName.EAGLENOS_TEMPERATURE_ABNORMAL, _eaglenosTemperatureAbnormal);
    EventBus().on(EventBusName.EAGLENOS_CGM_FINISH, _eaglenosCgmFinish);
    EventBus().on(EventBusName.EAGLENOS_CGM_FINISH, _eaglenosCgmFinish);
    EventBus().on(EventBusName.BIND_SERVICE_DEVICE_CONNECT, _serviceDeviceBind);
  }

  void unInitEaglenosEventBus() {
    EventBus().off(EventBusName.EAGLENOS_CGM_DEVICE_STATE_CHANGE, _eaglenosDeviceStateChange);
    EventBus().off(EventBusName.CGM_DEVICE_STATUS_RESULT, _eaglenosDeviceStatusResult);
    EventBus().off(EventBusName.CGM_RUN_TIME_RESULT, _eaglenosCGMRunTimeResult);
    EventBus().off(EventBusName.CGM_START_TIME_RESULT, _eaglenosStartTimeResult);
    EventBus().off(EventBusName.EAGLENOS_REALTIME_VALUE, _saveBluetoothValue);
    EventBus().off(EventBusName.HANDLE_COMMAND_ERROR, _handleCommandError);
    EventBus().off(EventBusName.EAGLENOS_HISTORY_GLU_RESULT, _checkHistoricalResult);
    EventBus().off(EventBusName.EAGLENOS_SENSOR_FAILURE, _eaglenosSensorFailure);
    EventBus().off(EventBusName.EAGLENOS_TEMPERATURE_ABNORMAL, _eaglenosTemperatureAbnormal);
    EventBus().off(EventBusName.EAGLENOS_CGM_FINISH, _eaglenosCgmFinish);
    EventBus().off(EventBusName.EAGLENOS_CGM_FINISH, _eaglenosCgmFinish);
    EventBus().off(EventBusName.BIND_SERVICE_DEVICE_CONNECT, _serviceDeviceBind);
  }

  //绑定设备成功, 绑定患者
  Future<void> _serviceDeviceBind(companion) async {
    if (companion == null || companion is! BindDeviceCompanion) {
      return;
    }
    final BindDeviceCompanion bindDevice = companion;
    if(bindDevice.categoryType.value == DeviceCategoryType.DEVICE_CGM) {
      mCgmSN = bindDevice.deviceSN.value;
      String equipmentType = bindDevice.equipmentType.value;
      if(equipmentType == EquipmentType.EQUIPMENT_FREESTYLE) {
        mSensorType = SensorType.LIBREH_TYPE;
      } else if(equipmentType == EquipmentType.EQUIPMENT_LIBREH) {
        mSensorType = SensorType.LIBREH_TYPE;
      } else if(equipmentType == EquipmentType.EQUIPMENT_LIBRE2) {
        mSensorType = SensorType.LIBRE2_TYPE;
      } else if(equipmentType == EquipmentType.EQUIPMENT_EAGLENOS) {
        mSensorType = SensorType.EAGLENOS_TYPE;
      }
      CgmInfoEntity cgmInfo = CgmInfoEntity();
      cgmInfo.mSensorSN = bindDevice.deviceSN.value;
      cgmInfo.mStartTime = bindDevice.bindTime.value;
      cgmInfo.mSensorRunTime = 0;
      //匹配患者
      await queryBindPatient(cgmInfo, 0);
      _synCgmData();
    }
  }

  //Eaglenos 蓝牙连接状态变化
  Future<void> _eaglenosDeviceStateChange(device) async {
    mBluetoothDevice = device;
    if (mBluetoothDevice?.state == 0) {
      final Map<String, String> deviceMap = {};
      deviceMap['bluetoothName'] = mBluetoothDevice?.bluetoothName ?? '';
      deviceMap['macAddress'] = mBluetoothDevice?.macAddress ?? '';
      BleChannel().releaseCgmBle(deviceMap);
      EaglenosCgmOperator.instance.readHistoricalGlucoseFinish([]);
      String eaglenosBluetoothName = await LocalStorage.get(LocalStorageKey.EAGLENOS_BLE_NAME) ?? '';
      String eaglenosAddress = await LocalStorage.get(LocalStorageKey.EAGLENOS_MAC_ADDRESS) ?? '';
      if(eaglenosBluetoothName.isNotEmpty && eaglenosAddress.isNotEmpty) {
        BleChannel().startScanCgm(deviceName: eaglenosBluetoothName, deviceMac: eaglenosAddress);
      }
    } else if (mBluetoothDevice?.state == 2) {
      //获取设备状态
      EaglenosCgmOperator.instance.getDeviceStatus(mBluetoothDevice?.bluetoothName ?? '',
          mBluetoothDevice?.macAddress ?? '');
    }
  }

  Future<void> _eaglenosDeviceStatusResult(result) async {
    print('$TAG: _eaglenosDeviceStatus =   $result');
    DeviceStatus deviceStatus = result;
    if(deviceStatus.resetSource == 1 || deviceStatus.resetSource == 2
        || deviceStatus.resetSource == 3) {
      if(deviceStatus.firstMeasurementAfterReset == 0) {
        //获取运行时间
        EaglenosCgmOperator.instance.getRunTime(mBluetoothDevice?.bluetoothName ?? '',
            mBluetoothDevice?.macAddress ?? '');
      } else {
        //设备发生复位 1:霍尔唤醒 2:电池唤醒 3:软件唤醒
        _showResult('探头已失效，请更换');
        await LocalStorage.save(LocalStorageKey.EAGLENOS_BLE_NAME, '');
        await LocalStorage.save(LocalStorageKey.EAGLENOS_MAC_ADDRESS, '');

        final Map<String, String> deviceMap = {
          'bluetoothName': mBluetoothDevice?.bluetoothName ?? '',
          'macAddress': mBluetoothDevice?.macAddress ?? '',
        };
        BleChannel().disconnectCgmBle(deviceMap: deviceMap);
        BleChannel().clearCgmCache();
      }
    } else {
      //获取运行时间
      EaglenosCgmOperator.instance.getRunTime(mBluetoothDevice?.bluetoothName ?? '',
          mBluetoothDevice?.macAddress ?? '');
    }
  }

  _showResult(String content) {
    LoadingDialogUtil.instance.showLoading(content,false,onOkTap: (){
      LoadingDialogUtil.instance.hideLoading();
    });
  }

  Future<void> _eaglenosCGMRunTimeResult(time) async {
    print('$TAG: _eaglenosCGMGetRunTime');
    EaglenosCgmOperator.instance.getStartTime(mBluetoothDevice?.bluetoothName ?? '',
        mBluetoothDevice?.macAddress ?? '');
  }

  Future<void> _eaglenosStartTimeResult(time) async {
    print('$TAG: _eaglenos StartTime $time');
    HSPatientModelData? patient = await DBUtil().getSinglePatient();
    int patientId = patient?.patientId ?? -1;
    List<CgmDataData> cgmDataList = await DBUtil().getEaglenosCgmDataList(mCgmSN ?? '');
    if(cgmDataList.length < EaglenosCgmConstant.totalHistoryRecordCount) {
      EaglenosCgmOperator.instance.checkHistoricalData(mBluetoothDevice?.bluetoothName ?? '',
          mBluetoothDevice?.macAddress ?? '');
    }

  }

  //获取数据失败, 重试
  Future<void> _handleCommandError(commandCode) async {
    print('$TAG: _handleCommandError');
    if(commandCode == EaglenosCgmOperator.CMD_GET_RUNTIME) {
      EaglenosCgmOperator.instance.getRunTime(mBluetoothDevice?.bluetoothName ?? '',
          mBluetoothDevice?.macAddress ?? '');
    } else if(commandCode == EaglenosCgmOperator.CMD_GET_START_TIME) {
      EaglenosCgmOperator.instance.getStartTime(mBluetoothDevice?.bluetoothName ?? '',
          mBluetoothDevice?.macAddress ?? '');
    } else if(commandCode == EaglenosCgmOperator.CMD_GET_DEVICE_STATUS) {
      EaglenosCgmOperator.instance.getDeviceStatus(mBluetoothDevice?.bluetoothName ?? '',
          mBluetoothDevice?.macAddress ?? '');
    }
  }

  //晶捷CGM探头失效
  Future<void> _eaglenosSensorFailure(arg) async {
    _showResult('探头已失效，请更换');
    await LocalStorage.save(LocalStorageKey.EAGLENOS_BLE_NAME, '');
    await LocalStorage.save(LocalStorageKey.EAGLENOS_MAC_ADDRESS, '');

    final Map<String, String> deviceMap = {
      'bluetoothName': mBluetoothDevice?.bluetoothName ?? '',
      'macAddress': mBluetoothDevice?.macAddress ?? '',
    };
    BleChannel().disconnectCgmBle(deviceMap: deviceMap);
  }

  //晶捷CGM温度异常
  Future<void> _eaglenosTemperatureAbnormal(arg) async {
    _showResult('探头温度异常');
  }

  //保存Eaglenos 3分钟蓝牙数据
  Future<void> _saveBluetoothValue(result) async {
    try {
      MeasurementData data = result;
      List<CgmDataCompanion> cgmDataList = [];
      double value = data.originalValue ?? 0;
      CgmDataData? cgmDataData;
      HSPatientModelData? patient = await DBUtil().getSinglePatient();
      //所有的血糖数据中，从预热完成后的第7条开始需要做算法2处理
      if ((data.getTimeOffset() ?? 0) > (warmUpLastIndex + EaglenosCgmConstant.eaglenosPreCount)) {
        //获取当前序号数据之前的6条血糖，Fixme：没有6条 执行读取历史数据？？
        List<CgmDataData> glucoseLocal = await DBUtil().getCgmGlucoseLimit(patient?.cgmSn ?? '',EaglenosCgmConstant.eaglenosPreCount, result.timeOffset ?? 0);
        if (glucoseLocal.length < EaglenosCgmConstant.eaglenosPreCount) {
          await EaglenosCgmOperator.instance.checkHistoricalData(mBluetoothDevice?.bluetoothName ?? '',
              mBluetoothDevice?.macAddress ?? '');
          glucoseLocal = await DBUtil().getCgmGlucoseLimit(patient?.cgmSn ?? '',EaglenosCgmConstant.eaglenosPreCount, result.timeOffset ?? 0);
        }

        if (glucoseLocal.length != EaglenosCgmConstant.eaglenosPreCount) {
          LogUtil().logD(tag: TAG, msg: "no ${EaglenosCgmConstant.eaglenosPreCount} cgm glucose data(index > ${result.timeOffset}, length= ${glucoseLocal.length})");
          return;
        }

        //6个原始值
        List<double?> prevOriginalValues = List<double>.filled(EaglenosCgmConstant.eaglenosPreCount, 0.0);
        for (int i = 0; i < EaglenosCgmConstant.eaglenosPreCount; i++) {
          LogUtil().logD(tag: TAG, msg: 'glucose param ${glucoseLocal[i]}');
          prevOriginalValues[i] = glucoseLocal[i].originalValue;
        }

        //1血糖值
        double prevGlucoseVal = glucoseLocal[EaglenosCgmConstant.eaglenosPreCount-1].value;
        int preIndex = glucoseLocal[EaglenosCgmConstant.eaglenosPreCount-1].index;

        Map<String, dynamic> filterMap = {};
        filterMap['bluetoothName'] =  mBluetoothDevice?.bluetoothName ?? '';
        filterMap['macAddress'] =  mBluetoothDevice?.macAddress ?? '';
        filterMap['originalValues'] = [
          {
            'originalValue': result.originalValue ?? 0.0,
            'timeOffset': result.timeOffset ?? 0,
          }
        ];
        filterMap['prevOriginalValues'] = prevOriginalValues;
        filterMap['prevGlucoseVal'] = prevGlucoseVal;
        filterMap['preIndex'] = preIndex;
        filterMap['mK2'] = EaglenosCgmOperator.instance.mK2;
        filterMap['addition'] = EaglenosCgmOperator.instance.mAddition;
        String gluResult = await BleChannel().correctEaglenosGlu(filterMap);
        Map responseData = json.decode(gluResult);
        String resultData = responseData['data'];
        Map resultMap = json.decode(resultData);
        List<dynamic> finalGluValues = resultMap['glucoseValue'];
        for (int i = 0; i < finalGluValues.length; i++) {
          value = EaglenosCgmOperator.instance.thresholdValueCheck(finalGluValues[i]);
          cgmDataData = EaglenosCgmOperator.instance.generateCgmGlucose(patient, data, value);
        }
      } else {
        value = EaglenosCgmOperator.instance.thresholdValueCheck(value);
        HSPatientModelData? patient = await DBUtil().getSinglePatient();
        cgmDataData = EaglenosCgmOperator.instance.generateCgmGlucose(patient,data,value);
      }

      int dataType = 1;
      //数据序号
      int index = data.getTimeOffset() ?? 0;
      LogUtil().logE(tag: TAG, msg: 'eagleosCgm index=${index}, gluValue=${value}, measureTime=${cgmDataData?.measureTime}');
      CgmDataCompanion dataCompanion = CgmDataCompanion.insert(
          patientId: patient?.patientId ?? -1,
          index: index,
          value: value,
          originalValue: Value(cgmDataData?.originalValue),
          measureTime: cgmDataData?.measureTime ?? '',
          startTime: Value(cgmDataData?.startTime),
          dataType: dataType,
          cgmSN: mCgmSN ?? '',
          manufactor: EquipmentType.EQUIPMENT_EAGLENOS,
          needUpload: Value(true));
      cgmDataList.add(dataCompanion);
      //保存血糖信息
      await DBUtil().insertCgmDataList(cgmDataList, mCgmSN ?? '');
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '_saveRealTimeValue error ex = ${e.toString()}');
    }
  }

  //获取到历史值结果,修正数据
  Future<void> _checkHistoricalResult(historyList) async {
    List<MeasurementData> historyData = historyList;
    EaglenosCgmOperator.instance.historicalDataAlgorithmFilter(historyData, mBluetoothDevice?.bluetoothName ?? '',mBluetoothDevice?.macAddress ?? '');
  }

  Future<void> _eaglenosCgmFinish(arg) async {
    await LocalStorage.save(LocalStorageKey.EAGLENOS_BLE_NAME, '');
    await LocalStorage.save(LocalStorageKey.EAGLENOS_MAC_ADDRESS, '');
    final Map<String, String> deviceMap = {
      'bluetoothName': mBluetoothDevice?.bluetoothName ?? '',
      'macAddress': mBluetoothDevice?.macAddress ?? '',
    };
    BleChannel().disconnectCgmBle(deviceMap: deviceMap);
  }
}