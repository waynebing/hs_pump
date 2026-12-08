import 'dart:convert';

import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/config_info_entity.dart';
import 'package:ecare_health_flutter/entity/device_entity.dart';
import 'package:ecare_health_flutter/entity/upload_bgm_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../common_plugin/net/net_util.dart';
import 'add_glucose_state.dart';

class AddGlucoseLogic extends BaseGetxController {
  final String TAG = 'AddGlucoseLogic';
  final AddGlucoseState state = AddGlucoseState();

  late TextEditingController glucoseController;
  late FocusNode glucoseFocusNode;

  @override
  void onInit() {
    super.onInit();
    glucoseController = TextEditingController(text: '');
    glucoseFocusNode = FocusNode();
  }

  @override
  void onClose() {
    glucoseController.dispose();
    glucoseFocusNode.dispose();
    super.onClose();
  }

  @override
  void onReady() {
    super.onReady();
    state.measureTime = MyDateUtil.formatyDateMdHmss(DateTime.now());
    _loadPatientInfo();
    _getBindDevice();
    getMeasurePeriod();
    _getAPPConfig();
  }

  //获取APP配置
  Future _getAPPConfig() async{
    if(await NetUtils.isNetWorkConnected()) {
      PackageInfo packageInfo = await PackageInfo.fromPlatform();
      ResultBean ret = await HttpManager().post(CommonNetUrl.getConfig,params: {'appVersion':packageInfo.version});
      if(ret.isSuccess()) {
        ConfigInfoEntity configInfoEntity = JsonConvert.fromJsonAsT<ConfigInfoEntity>(ret.content) ?? ConfigInfoEntity();
        await LocalStorage.save(LocalStorageKey.REPORT_INTERVAL_KEY, '${configInfoEntity.cGMReportIntervalHours ?? 0}');
        List<DeviceCompanion> companionList = [];
        if(configInfoEntity.deviceList != null) {
          configInfoEntity.deviceList?.forEach((device){
            if (device.categoryType == DeviceCategoryType.DEVICE_PUMP) {
              companionList.add(
                UtouchPumpHelper.defaultCatalogDevice(
                  categoryName: device.categoryName,
                ).toCompanion(false),
              );
              return;
            }
            List<DeviceCategoryDeviceList> categoryDeviceList = device.categoryDeviceList ?? [];
            if(categoryDeviceList.isNotEmpty) {
              for (var categoryDevice in categoryDeviceList) {
                DeviceData deviceData = DeviceData(
                    categoryType: device.categoryType ?? '',
                    categoryName: device.categoryName ?? '',
                    equipmentType: categoryDevice.equipmentType ?? '',
                    equipmentName: categoryDevice.equipmentName ?? '',
                    manufacturer: categoryDevice.manufacturer ?? '',
                    communicationMethod:  '${categoryDevice.communicationMethod}');
                DeviceCompanion deviceCompanion = deviceData.toCompanion(false);
                companionList.add(deviceCompanion);
              }
            } else {
              DeviceData deviceData = DeviceData(
                  categoryType: device.categoryType ?? '',
                  categoryName: device.categoryName ?? '',
                  equipmentType: '',
                  equipmentName: '',
                  manufacturer: '',
                  communicationMethod: '0');
              DeviceCompanion deviceCompanion = deviceData.toCompanion(false);
              companionList.add(deviceCompanion);
            }
          });
        }
        if(companionList.isNotEmpty) {
          await DBUtil().clearDeviceList();
          await DBUtil().insertDeviceList(companionList);
        } else {
          LogUtil().logE(tag: TAG, msg: 'DeviceList == null');
        }

        List<MeasurePeriodModelCompanion> periodCompanionList = [];
        if(configInfoEntity.glucoseMeasurePeriod != null) {
          configInfoEntity.glucoseMeasurePeriod?.forEach((period){
            MeasurePeriodModelData periodModelData = MeasurePeriodModelData(
                measurePeriod: period.measurePeriod ?? '',
                displayName: period.displayName ?? '',
                startTime: period.startTime ?? '',
                endTime: period.endTime ?? '',
                maxValue: period.maxValue ?? 0,
                minValue: period.minValue ?? 0,
                highColor: period.highColor ?? '',
                lowColor: period.lowColor ?? '');
            MeasurePeriodModelCompanion companion = periodModelData.toCompanion(false);
            periodCompanionList.add(companion);
          });
        }
        if(periodCompanionList.isNotEmpty) {
          await DBUtil().deleteMeasurePeriod();
          await DBUtil().insertMeasurePeriod(periodCompanionList);
        } else {
          await DBUtil().deleteMeasurePeriod();
          LogUtil().logE(tag: TAG, msg: 'glucoseMeasurePeriod == null');
        }
        getMeasurePeriod();
        EventBus().emit(EventBusName.MEASURE_PERIOD_CHANGED);
      }
    }
  }

  Future<void> _getBindDevice() async {
    List<BindDeviceData> deviceList = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_ANALYZER);
    if(deviceList.isNotEmpty) {
      state.device = deviceList[0];
    }
  }

  Future<void> _loadPatientInfo() async {
    state.patient = await DBUtil().getSinglePatient();
  }

  Future<void> getMeasurePeriod({String? measureTime}) async {
    state.periodList = await DBUtil().getMeasurePeriod();
    MeasurePeriodModelData? matchPeriod;
    DateTime now;
    if(measureTime != null) {
      try {
        now = DateTime.parse(measureTime);
      } catch(e) {
        LogUtil().logE(tag: TAG, msg: 'parse measureTime ex = ${e.toString()}');
        now = DateTime.now();
      }
    } else {
      now = DateTime.now();
    }
    for (var index = 0; index < state.periodList.length; index++) {
      MeasurePeriodModelData period = state.periodList[index];
      try {
        List<String> startParts = period.startTime.split(':');
        List<String> endParts = period.endTime.split(':');
        DateTime startDate = DateTime(now.year, now.month, now.day,
            int.parse(startParts[0]), int.parse(startParts[1]));
        DateTime endDate = DateTime(now.year, now.month, now.day,
            int.parse(endParts[0]), int.parse(endParts[1]));
        // 处理跨天情况
        if (endDate.isBefore(startDate)) {
          DateTime nextDayEndDate = endDate.add(const Duration(days: 1));
          if((now.isAfter(startDate) && now.isBefore(nextDayEndDate)) ||
              (now.isBefore(endDate))) {
            matchPeriod = period;
            state.selectedPeriodIndex = index;
            break;
          }
        } else {
          if(now.isAfter(startDate) && now.isBefore(endDate)) {
            matchPeriod = period;
            state.selectedPeriodIndex = index;
            break;
          }
        }
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: '_getMeasurePeriod ex = ${e.toString()}');
      }
    }

    if(matchPeriod == null) {
      state.glucosePeriod = 'SJ';
      for (var index = 0; index < state.periodList.length; index++) {
        MeasurePeriodModelData period = state.periodList[index];
        if(state.glucosePeriod == period.measurePeriod) {
          state.glucosePeriodName = period.displayName;
          state.periodMin = period.minValue;
          state.periodMax = period.maxValue;
          state.selectedPeriodIndex = index;
          break;
        }
      }
    } else {
      state.glucosePeriod = matchPeriod.measurePeriod;
      state.glucosePeriodName = matchPeriod.displayName;
      state.periodMin = matchPeriod.minValue;
      state.periodMax = matchPeriod.maxValue;
    }
    update();
  }

  //保存血糖数据
  Future<void> saveGlucose() async {
    String glucoseValue = glucoseController.text.trim().toString();
    if (glucoseValue.isEmpty) {
      ToastUtil.showToast('请输入血糖值');
      return;
    }

    if (state.measureTime.isEmpty) {
      ToastUtil.showToast('请选择测量时间');
      return;
    }

    //判断输入的内容是否正确
    bool correct = false;
    String trimmedInput = glucoseValue.trim().toLowerCase();

    try {
      double value = double.parse(trimmedInput);
      if(value >= 0.6 && value <= 33.3) {
        correct = true;
      }
    } catch (e) {
      correct = false;
    }

    if (trimmedInput == 'lo' || trimmedInput == 'hi') {
      correct = true;
    }

    if(!correct) {
      ToastUtil.showToast('血糖值超出范围,请重新输入!');
      return;
    }

    double glucoseDoubleValue;
    if(trimmedInput == 'lo') {
      glucoseDoubleValue = AnalyzerValue.GLUCOSE_KETONE_MEASURE_LO;
    } else if(trimmedInput == 'hi') {
      glucoseDoubleValue = AnalyzerValue.GLUCOSE_KETONE_MEASURE_HI;
    } else {
      glucoseDoubleValue = double.parse(glucoseValue);
    }

    BloodGlucoseRecordData glucoseRecordData = BloodGlucoseRecordData(
        patientId: state.patient?.patientId ?? -1,
        measureTime: state.measureTime,
        isQc: false,
        dataSource: 1,
        value: glucoseDoubleValue,
        measurePeriod: state.glucosePeriod,
        deviceSN: state.device?.deviceSN,
        equipmentType: state.device?.equipmentType,
        needUpload: true,
    );
    await DBUtil().insertBloodGlucoseRecord(glucoseRecordData.toCompanion(false));
    ToastUtil.showToast('保存成功');
    EventBus().emit(EventBusName.ADD_BGM_REFRESH_PAGE,glucoseRecordData);

    //上传血糖数据
    if(await NetUtils.isNetWorkConnected()) {
      List<UploadBgmEntity> uploadList = [];
      UploadBgmEntity bgmEntity = UploadBgmEntity();
      bgmEntity.patientId = (state.patient?.patientId ?? -1) == -1 ? null : '${state.patient?.patientId}';
      bgmEntity.measureTime = glucoseRecordData.measureTime;
      bgmEntity.measurePeriod = glucoseRecordData.measurePeriod;
      bgmEntity.measureValue = glucoseRecordData.value;
      bgmEntity.equipmentSn = glucoseRecordData.deviceSN;
      bgmEntity.equipmentType = glucoseRecordData.equipmentType;
      bgmEntity.dataSource = glucoseRecordData.dataSource;
      bgmEntity.remark = '';
      uploadList.add(bgmEntity);
      HttpManager().post(CommonNetUrl.uploadBgmGlucose, params: json.encode(uploadList));
    }
    Get.back();
  }

  void selectPeriod(int index) {
    state.selectedPeriodIndex = index;
    state.glucosePeriod = state.periodList[index].measurePeriod;
    state.glucosePeriodName = state.periodList[index].displayName;
    state.periodMin = state.periodList[index].minValue;
    state.periodMax = state.periodList[index].maxValue;
    update();
  }
}
