import 'dart:async';

import 'package:drift/drift.dart';
import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/biochemical_history_entity.dart';
import 'package:ecare_health_flutter/entity/blue_data_entity.dart';
import 'package:ecare_health_flutter/entity/bluetooth_device_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/ui/data_page/data_logic.dart';
import 'package:ecare_health_flutter/ui/data_page/data_state.dart';
import 'package:ecare_health_flutter/utils/dialog_utils.dart';
import 'package:ecare_health_flutter/utils/math_utils.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';
import 'package:intl/intl.dart';
import 'package:get/get.dart' as Getx;

import 'biochemical_state.dart';

class BiochemicalLogic extends BaseGetxController {
  final String TAG = 'BiochemicalLogic';

  final BiochemicalState state = BiochemicalState();
  final DataState dataState = Getx.Get.find<DataLogic>().state;

  //定时获取血脂数据
  Timer? _bloodLipidTimer;

  @override
  void onInit() {
    super.onInit();
    setBusy();
    //患者信息刷新
    EventBus().on(EventBusName.REFRESH_GLU_LOGININFO, _getLoginInfo);
    //手动录入刷新界面
    EventBus().on(EventBusName.ADD_BLOOD_LIPID_REFRESH_PAGE, _onAddLipidRefreshPage);
    EventBus().on(EventBusName.ADD_KETONE_REFRESH_PAGE, _onAddKetoneRefreshPage);
    EventBus().on(EventBusName.ADD_URIC_ACID_REFRESH_PAGE, _onAddUricAcidRefreshPage);
    EventBus().on(EventBusName.REFRESH_BLOOD_LIPID, _notifyMeasureData);
    dataState.needTempBleData = false;
    state.bleDataMap = Map.from(dataState.bleDataMap);
  }

  @override
  void onClose() {
    dataState.needTempBleData = true;
    state.bleDataMap.clear();
    EventBus().off(EventBusName.REFRESH_GLU_LOGININFO, _getLoginInfo);
    EventBus().off(EventBusName.ADD_BLOOD_LIPID_REFRESH_PAGE);
    EventBus().off(EventBusName.ADD_KETONE_REFRESH_PAGE);
    EventBus().off(EventBusName.ADD_URIC_ACID_REFRESH_PAGE);
    EventBus().off(EventBusName.REFRESH_BLOOD_LIPID);

    if(state.isBluetoothDevice) {
      unInitBluetoothEventBus();
    } else {
      stopBloodLipidTimer();
    }
    super.onClose();
  }

  // 停止定时任务
  void stopBloodLipidTimer() {
    _bloodLipidTimer?.cancel();
    _bloodLipidTimer = null;
  }

  //监听亮屏, 刷新页面数据
  Future screenResumed() async{
    LogUtil().logE(tag: TAG, msg: 'screenResumed');
    getBloodLipidData();
  }

  @override
  void onReady() async {
    super.onReady();
    //获取患者信息
    state.patient = await DBUtil().getSinglePatient();

    List<BindDeviceData> deviceList = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_ANALYZER);
    if(deviceList.isNotEmpty) {
      state.device = deviceList[0];
      state.isBluetoothDevice = state.device?.communicationMethod == 2;
      if(state.isBluetoothDevice) { //蓝牙设备
        if(state.device?.status == '1') { //设备未解绑，扫描蓝牙设备
          state.mDeviceName = state.device?.deviceName ?? '';
          state.mDeviceSn = state.device?.deviceSN ?? '';
          state.mDeviceMac = state.device?.deviceMac ?? '';
          //设置蓝牙监听
          initBluetoothEventBus();
          //保存蓝牙测量数据
          if(state.bleDataMap.isNotEmpty) {
            showBleData();
          }
        }
      } else { //4G设备
        getBloodLipidData();
        //开启定时任务,30秒一次获取血脂数据
        _bloodLipidTimer = Timer.periodic(Duration(seconds: 30), (timer) {
          getBloodLipidData();
        });
      }
    }
    setIdle();
  }

  initBluetoothEventBus() {
    //蓝牙设备连接状态通知
    EventBus().on(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE, _deviceStateChange);
    EventBus().on(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE_OFF, _refreshDeviceState);
  }

  unInitBluetoothEventBus() {
    EventBus().off(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE, _deviceStateChange);
    EventBus().off(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE_OFF, _refreshDeviceState);
  }

  //患者信息变更
  Future _getLoginInfo(arg) async {
    LogUtil().logE(tag: TAG, msg: '患者信息变更，刷新患者信息');
    state.patient = await DBUtil().getSinglePatient();

    resetData();
  }

  //登录状态变更, 重置页面
  Future resetData() async {
    if(state.patient?.patientId == -1) {
      state.lipidRecordData = null;
      state.uricAcidRecordData = null;
      state.ketoneData = null;
      state.ketoneData = null;
      state.tcValue = '';
      state.tcColor = COLOR_333333;
      state.tgValue = '';
      state.tgColor = COLOR_333333;
      state.hdlValue = '';
      state.hdlColor = COLOR_333333;
      state.ldlValue = '';
      state.ldlColor = COLOR_333333;
      state.tcHdlValue = '';
      state.tcHdlColor = COLOR_333333;
      state.uricAcidValue = '';
      state.uricAcidColor = COLOR_333333;
      state.ketoneValue = '';
      state.ketoneColor = COLOR_333333;
      update();
    }
  }

  Future<void> _onAddLipidRefreshPage(lipidData) async {
    state.lipidRecordData = lipidData;
    parseBloodLipidValue();
  }

  Future<void> _onAddKetoneRefreshPage(ketoneData) async {
    state.ketoneData = ketoneData;
    parseKetoneValue();
  }

  Future<void> _onAddUricAcidRefreshPage(uricAcidData) async {
    state.uricAcidRecordData = uricAcidData;
    parseUricAcid();
  }

  //蓝牙连接状态发生变化
  Future<void> _deviceStateChange(device) async {
    BluetoothDeviceEntity? bluetoothDevice = device;
    if (bluetoothDevice?.state == 2) {
      update();
    } else if (bluetoothDevice?.state == 0) {
      update();
    }
  }

  //刷新界面
  Future<void> _refreshDeviceState(arg) async {
    update();
  }

  //下拉血脂数据
  Future<void> getBloodLipidData() async {
    //APP的启动时间
    String launcherTime = await LocalStorage.get(LocalStorageKey.LAUNCH_APP_TIME) ?? '';
    if(await  NetUtils.isNetWorkConnected()) {
      int before2HourTime = MyDateUtil.getMillisecondsTime(launcherTime) - (2*60*60*1000);
      launcherTime = MyDateUtil.formatMillSecondsToMdHms(before2HourTime);
      int patientId = state.patient?.patientId ?? -1;
      Map<String,dynamic> params = {};
      params['type'] = 0; // 0:全部 1:血脂 2:血酮 3:尿酸
      if(patientId != -1) {
        params['patientId'] = state.patient?.patientId;
        params['afterTime'] = launcherTime;
      } else {
        params['equipmentSn'] = state.device?.deviceSN;
        params['startTime'] = state.device?.bindTime;
        params['afterTime'] = launcherTime;
      }

      ResultBean ret = await HttpManager().post(CommonNetUrl.analyzerDataLatest, params: params);
      if (ret.isSuccess()) {
        List<BiochemicalHistoryRows> biochemicalDataList = JsonConvert.fromJsonAsT<List<BiochemicalHistoryRows>>(ret.content) ?? [];
        if(biochemicalDataList.isNotEmpty) {
          for (var data in biochemicalDataList) {
            if(data.type == 1) { //血脂
              BloodLipidRecordData lipidData = BloodLipidRecordData(
                  measureTime: data.measureTime ?? '',
                  mTc: data.tc,
                  mTg: data.tg,
                  mHdlC: data.hdlC,
                  mLdlC: data.ldlC,
                  mTcHdlC: data.tcHdlC,
                  patientId: state.patient?.patientId ?? -1,
                  isQc: false,
                  dataSource: 0,
                  needUpload: false,
              );
              state.lipidRecordData = lipidData;
              parseBloodLipidValue();
            } else if(data.type == 2) { //血酮
              KetoneRecordData ketoneRecordData = KetoneRecordData(
                  measureTime: data.measureTime ?? '',
                  value: data.measureValue,
                  patientId: state.patient?.patientId ?? -1,
                  dataSource: 0,
                  needUpload: true,
              );
              state.ketoneData = ketoneRecordData;
              parseKetoneValue();
            } else if(data.type == 3) { //尿酸
              UricAcidRecordData uricAcidRecordData = UricAcidRecordData(
                  measureTime: data.measureTime ?? '',
                  value: data.measureValue,
                  patientId: state.patient?.patientId ?? -1,
                  dataSource: 0,
                  isQc: false,
                  needUpload: true,
              );
              state.uricAcidRecordData = uricAcidRecordData;
              parseUricAcid();
            }
          }
        }
      }
    }
  }

  void showBleData() {
    state.bleDataMap.forEach((key, value) {
      _showMeasureData(value);
    });
    dataState.bleDataMap.clear();
  }

  Future _notifyMeasureData(data) async {
    BleDataEntity bleData = data;
    if(state.bleDataMap.containsKey(bleData.measureTime)) {
      LogUtil().logE(tag: TAG, msg: 'bleData already save');
      return;
    }
    _showMeasureData(bleData);
  }

  Future _showMeasureData(BleDataEntity bleData) async {
    if(bleData.type == 2) { //血脂
      if(!(bleData.isQC ?? false)) {
        BloodLipidRecordData lipidRecordData = BloodLipidRecordData(
          isQc: bleData.isQC ?? false,
          index: bleData.index,
          measureTime: bleData.measureTime ?? MyDateUtil.formatyDateMdHmss(DateTime.now()),
          deviceSN: state.mDeviceSn,
          patientId: state.patient?.patientId ?? -1,
          mTc: bleData.tc,
          mTg: bleData.tg,
          mHdlC: bleData.hdlc,
          mLdlC: bleData.ldlc,
          mTcHdlC: bleData.tcHdlc, dataSource: 2,
          needUpload: true,
        );
        state.lipidRecordData = lipidRecordData;
        parseBloodLipidValue();
      }
    } else if(bleData.type == 3) { //尿酸
      if(!(bleData.isQC ?? false)) {
        UricAcidRecordData uricAcidRecordData = UricAcidRecordData(
          isQc: bleData.isQC ?? false,
          index: bleData.index,
          measureTime: bleData.measureTime ?? MyDateUtil.formatyDateMdHmss(DateTime.now()),
          deviceSN: state.mDeviceSn,
          patientId: state.patient?.patientId ?? -1,
          value: bleData.value, dataSource: 2,
          needUpload: true,
        );
        state.uricAcidRecordData = uricAcidRecordData;
        parseUricAcid();
      }
    } else if(bleData.type == 4) { //血酮
      KetoneRecordData ketoneData = KetoneRecordData(
        index: bleData.index,
        measureTime: bleData.measureTime ?? MyDateUtil.formatyDateMdHmss(DateTime.now()),
        deviceSN: state.mDeviceSn,
        value: bleData.value,
        patientId: state.patient?.patientId ?? -1,
        dataSource: 2,
        needUpload: true,
      );
      state.ketoneData = ketoneData;
      parseKetoneValue();
    }
  }

  //血脂测量值与颜色
  void parseBloodLipidValue() {
    var formatter = NumberFormat('0.00');
    //总胆固醇
    double? tcValue = state.lipidRecordData?.mTc;
    if(tcValue == AnalyzerValue.MEASURE_LO) {
      state.tcColor = COLOR_E93C3C;
      state.tcValue = AnalyzerValue.TC_LO;
    } else if(tcValue == AnalyzerValue.MEASURE_HI) {
      state.tcColor = COLOR_E93C3C;
      state.tcValue = AnalyzerValue.TC_HI;
    } else {
      state.tcValue = formatter.format(tcValue);
      int result = HesiMathUtils.bloodLipidTCResultJudgment(tcValue ?? 0);
      if (result == 1) {
        //偏低
        state.tcColor = COLOR_E93C3C;
      } else if (result == 2) {
        //偏高
        state.tcColor = COLOR_E93C3C;
      } else {
        //正常
        state.tcColor = COLOR_333333;
      }
    }

    //甘油三酯
    double? tgValue = state.lipidRecordData?.mTg;
    if(tgValue == AnalyzerValue.MEASURE_LO) {
      state.tgColor = COLOR_E93C3C;
      state.tgValue = AnalyzerValue.TG_LO;
    } else if(tgValue == AnalyzerValue.MEASURE_HI) {
      state.tgColor = COLOR_E93C3C;
      state.tgValue = AnalyzerValue.TG_HI;
    } else {
      state.tgValue = formatter.format(tgValue);

      int result = HesiMathUtils.bloodLipidTGResultJudgment(tgValue ?? 0);
      if (result == 1) {
        //偏低
        state.tgColor = COLOR_E93C3C;
      } else if (result == 2) {
        //偏高
        state.tgColor = COLOR_E93C3C;
      } else {
        //正常
        state.tgColor = COLOR_333333;
      }
    }

    //高密度胆固醇
    double? hdlValue = state.lipidRecordData?.mHdlC;
    if(hdlValue == AnalyzerValue.MEASURE_LO) {
      state.hdlColor = COLOR_E93C3C;
      state.hdlValue = AnalyzerValue.HDL_LO;
    } else if(hdlValue == AnalyzerValue.MEASURE_HI) {
      state.hdlColor = COLOR_E93C3C;
      state.hdlValue = AnalyzerValue.HDL_HI;
    } else {
      state.hdlValue = formatter.format(hdlValue);

      int result = HesiMathUtils.bloodLipidHDLCResultJudgment(hdlValue ?? 0 );
      if (result == 1) {
        //偏低
        state.hdlColor = COLOR_E93C3C;
      } else if (result == 2) {
        //偏高
        state.hdlColor = COLOR_E93C3C;
      } else {
        //正常
        state.hdlColor = COLOR_333333;
      }
    }

    //低密度胆固醇
    double? ldlValue = state.lipidRecordData?.mLdlC;
    if(ldlValue == AnalyzerValue.MEASURE_OR) {
      state.ldlColor = COLOR_E93C3C;
      state.ldlValue = AnalyzerValue.OR;
    } else {
      state.ldlValue = formatter.format(ldlValue);

      int result = HesiMathUtils.bloodLipidLDLCResultJudgment(ldlValue ?? 0);
      if (result == 1) {
        //偏低
        state.ldlColor = COLOR_E93C3C;
      } else if (result == 2) {
        //偏高
        state.ldlColor = COLOR_E93C3C;
      } else {
        //正常
        state.ldlColor = COLOR_333333;
      }
    }

    //TC/HDL
    double? tcHdlValue = state.lipidRecordData?.mTcHdlC;
    if(tcHdlValue == AnalyzerValue.MEASURE_OR) {
      state.tcHdlColor = COLOR_E93C3C;
      state.tcHdlValue = AnalyzerValue.OR;
    } else {
      state.tcHdlColor = COLOR_333333;
      state.tcHdlValue = formatter.format(tcHdlValue);
    }
    update();
  }

  //尿酸测量值与颜色
  void parseUricAcid() async {
    var formatter = NumberFormat('0');
    int? uricAcidValue = state.uricAcidRecordData?.value?.toInt();
    if(uricAcidValue == AnalyzerValue.MEASURE_LO) {
      state.uricAcidColor = COLOR_E93C3C;
      state.uricAcidValue = AnalyzerValue.LO;
    } else if(uricAcidValue == AnalyzerValue.MEASURE_HI) {
      state.uricAcidColor = COLOR_E93C3C;
      state.uricAcidValue = AnalyzerValue.HI;
    } else {
      state.uricAcidValue = formatter.format(uricAcidValue);

      //性别
      int gender = int.parse(state.patient?.sex ?? '2');
      //女:正常范围155-357  男:正常范围208-428  μmol/l
      int result = HesiMathUtils.uricAcidResultJudgment(gender, uricAcidValue ?? 0);
      if (result == 1) {
        //偏低
        state.uricAcidColor = COLOR_E93C3C;
      } else if (result == 2) {
        //偏高
        state.uricAcidColor = COLOR_E93C3C;
      } else {
        //正常
        state.uricAcidColor = COLOR_333333;
      }
    }
    String launcherTime = await LocalStorage.get(LocalStorageKey.LAUNCH_APP_TIME) ?? '';
    if((state.uricAcidRecordData?.measureTime ?? '').isNotEmpty && launcherTime.isNotEmpty
        && MyDateUtil.getMillisecondsTime(state.uricAcidRecordData?.measureTime ?? '') > MyDateUtil.getMillisecondsTime(launcherTime)) {
      showSetSexDialog();
    }
    update();
  }

  //血酮测量值与颜色
  void parseKetoneValue() {
    var formatter = NumberFormat('0.0');
    double? ketoneValue = state.ketoneData?.value;
    if(ketoneValue == AnalyzerValue.GLUCOSE_KETONE_MEASURE_LO) {
      state.ketoneColor = COLOR_E93C3C;
      state.ketoneValue = AnalyzerValue.LO;
    } else if(ketoneValue == AnalyzerValue.GLUCOSE_KETONE_MEASURE_HI) {
      state.ketoneColor = COLOR_E93C3C;
      state.ketoneValue = AnalyzerValue.HI;
    } else {

      int result = HesiMathUtils.ketoneResultJudgment(ketoneValue ?? 0);
      if (result == 1) {
        //偏低
        state.ketoneColor = COLOR_E93C3C;
      } else if (result == 2) {
        //偏高
        state.ketoneColor = COLOR_E93C3C;
      } else {
        //正常
        state.ketoneColor = COLOR_333333;
      }

      state.ketoneValue = formatter.format(ketoneValue);
    }
    update();
  }

  //性别选择弹窗
  Future<void> showSetSexDialog() async {
    String? isShowSexDialog = await LocalStorage.get(LocalStorageKey.SAVE_SEX);
    if((isShowSexDialog ?? '').isEmpty) {
      await LocalStorage.save(LocalStorageKey.SAVE_SEX, '1');
      if(state.patient != null && state.patient?.patientId != -1) {
        SexChooseDialog().showSexChooseDialog((sex) async {
          String patientId = '${state.patient?.patientId ?? ''}';
          Map<String,dynamic> params = {};
          params['patientName'] = state.patient?.patientName;
          params['patientId'] = patientId;
          params['sex'] = sex;
          ResultBean ret = await HttpManager().post(CommonNetUrl.modifyPatientInfo,params: params);
          if(ret.isSuccess()) {
            HSPatientModelCompanion? companion = state.patient?.copyWith(
              sex: Value(state.patient?.sex ?? '2'),).toCompanion(false);
            if (companion != null) {
              await DBUtil().insertPatientData(companion);
              state.patient = await DBUtil().getSinglePatient();
            }
          }
        }, state.patient);
      }
    }
  }
}
