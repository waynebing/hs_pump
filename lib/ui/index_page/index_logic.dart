import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/channels/notification_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/bind_analyzer_entity.dart';
import 'package:ecare_health_flutter/entity/config_info_entity.dart';
import 'package:ecare_health_flutter/entity/device_entity.dart';
import 'package:ecare_health_flutter/entity/upload_bgm_entity.dart';
import 'package:ecare_health_flutter/entity/upload_ketone_entity.dart';
import 'package:ecare_health_flutter/entity/upload_lipid_entity.dart';
import 'package:ecare_health_flutter/entity/upload_uric_acid_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/jpush/jpush_manager.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/ai_assistant_logic.dart';
import 'package:ecare_health_flutter/ui/data_page/data_logic.dart';
import 'package:ecare_health_flutter/ui/mine/mine_logic.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/utouch_insulin_pump_logic.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/utouch_insulin_pump_view.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_sn_bind_coordinator.dart';
import 'package:ecare_health_flutter/utils/eaglenos_bluetooth_handler.dart';
import 'package:ecare_health_flutter/utils/ai_login_coordinator.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:ecare_health_flutter/utils/login_prompt_utils.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';
import 'package:ecare_health_flutter/utils/permission_utils.dart';
import 'package:ecare_health_flutter/pump/patch/application/patch_pump_connection_coordinator.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_connection_coordinator.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import 'index_state.dart';

class IndexLogic extends GetxController {
  static const String TAG = 'IndexLogic';
  final IndexState state = IndexState();

  int mServiceCreateTime = 0;
  //网络监听
  late Connectivity _connectivity;
  late StreamSubscription<List<ConnectivityResult>> _connectivitySubscription;
  bool _pendingEnableNotificationAfterSettings = false;
  /// 从 AI 页「请您登录」跳转后，登录成功需切回 AI Tab。
  bool _returnToAiAfterLogin = false;
  late BuildContext context;
  void setContext(BuildContext context) {
    this.context = context;
  }

  @override
  void onInit() async{
    super.onInit();
    state.firstLaunch = '${Get.arguments ?? ''}';
    //注册网络监听
    _initNetConnect();
    BluetoothHandler();
  }

  @override
  void onReady() {
    super.onReady();
    if (Get.isRegistered<AiAssistantLogic>()) {
      Get.find<AiAssistantLogic>().state.healthTabSelected = state.selectedIndex == 1;
    }
    JPushManager().onIndexPageReady();
    Future.delayed(Duration(milliseconds: 500),() {
      if(Platform.isAndroid) {
        requestNotificationPermission();
      } else {
        JPushManager().applyPushAuthority();
      }
    });
    LocalStorage.save(LocalStorageKey.FIRST_LAUNCH_APP,'1');
    LocalStorage.save(LocalStorageKey.LAUNCH_APP_TIME, MyDateUtil.formatyDateMdHmss(DateTime.now()));
    if(state.firstLaunch == '1') { //不是第一次打开APP
      _getAPPConfig();
    }
    EventBus().on(EventBusName.JUMP_TO_MINE_PAGE, _jumpToMinePage);
    EventBus().on(EventBusName.AI_TAB_SOP_BREATHING, _onAiTabSopBreathing);
    EventBus().on(EventBusName.REFRESH_LOGIN_INFO, _onLoginInfoChanged);
    unawaited(_bootstrapAiLoginIfNeeded());
  }

  /// 主账号已登录时后台补登 AI（冷启动或 AI 登录尚未完成时）。
  Future<void> _bootstrapAiLoginIfNeeded() async {
    if (await LoginUtils.isLogin()) {
      unawaited(AiLoginCoordinator.instance.ensureAiLoggedIn());
    }
  }

  @override
  void dispose() {
    //取消网络监听
    _connectivitySubscription.cancel();
    EventBus().off(EventBusName.JUMP_TO_MINE_PAGE, _jumpToMinePage);
    EventBus().off(EventBusName.AI_TAB_SOP_BREATHING, _onAiTabSopBreathing);
    EventBus().off(EventBusName.REFRESH_LOGIN_INFO, _onLoginInfoChanged);
    super.dispose();
  }

  void _onAiTabSopBreathing(dynamic _) {
    if (state.selectedIndex == 1) {
      return;
    }
    state.showAiTabBreathingHint = true;
    update();
  }

  /// 进入 AI 健康 Tab 或已在该 Tab 时取消底栏水波纹提示。
  void clearAiTabBreathingHint() {
    if (!state.showAiTabBreathingHint) {
      return;
    }
    state.showAiTabBreathingHint = false;
    update();
  }

  bool get isOnAiHealthTab => state.selectedIndex == 1;

  //注册网络监听
  void _initNetConnect() {
    mServiceCreateTime = DateTime.now().millisecondsSinceEpoch;
    _connectivity = Connectivity();
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(_handleConnectivityChanged);
  }

  //网络断开后恢复,10s后同步数据
  Future _handleConnectivityChanged(List<ConnectivityResult> result) async{
    if (result.contains(ConnectivityResult.none)) {
      LogUtil().logE(tag: TAG, msg: '网络断开');
    } else {
      int lastTime = DateTime.now().millisecondsSinceEpoch - mServiceCreateTime;
      if (lastTime < 10000) {
        if(state.firstLaunch != '1') { //第一次打开APP,网络连接后获取配置信息
          _synData();
        } else {
          LogUtil().logE(tag: TAG, msg: "rcv net connect(index_logic init), no need sync data  lastTime = $lastTime");
        }
      } else {
        LogUtil().logE(tag: TAG, msg: 'network connect');
        Future.delayed(Duration(seconds: 10),() {
          _synData();
        });
      }
    }
  }

  //同步数据
  Future _synData() async{
    LogUtil().logE(tag: TAG, msg: 'isSyncCgmData = ${state.isSyncCgmData}');
    if(state.isSyncCgmData)
    {
      LogUtil().logE(tag: TAG, msg: '正在同步数据');
      return;
    }
    state.isSyncCgmData = true;
    await _getAPPConfig(); //获取配置信息
    await _uploadBindDevice(); //上传绑定设备记录
    await uploadBGMData(); //上传BGM血糖记录
    await uploadBloodLipidData(); //上传血脂记录
    await uploadUricAcidData(); //上传尿酸记录
    await uploadKetoneData(); //上传血酮记录
    await _uploadUnBindDevice(); //上传设备解绑记录
    state.isSyncCgmData = false;
  }

  Future _getAPPConfig() async {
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
      EventBus().emit(EventBusName.MEASURE_PERIOD_CHANGED);
    }
  }

  //跳转到'我的'界面
  Future _jumpToMinePage(arg) async {
    if (_shouldReturnToAiAfterLogin(arg)) {
      _returnToAiAfterLogin = true;
    }
    onItemTaped(2);
    if (!_shouldAutoLoginOnMineJump(arg)) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_triggerMineLoginIfNeeded());
    });
  }

  bool _shouldAutoLoginOnMineJump(dynamic arg) {
    if (arg is! Map) {
      return false;
    }
    return arg[LoginPromptUtils.jumpToMineAutoLoginArg] == true;
  }

  bool _shouldReturnToAiAfterLogin(dynamic arg) {
    if (arg is! Map) {
      return false;
    }
    return arg[LoginPromptUtils.jumpToMineReturnToAiArg] == true;
  }

  Future<void> _onLoginInfoChanged(dynamic arg) async {
    if (!_returnToAiAfterLogin) {
      return;
    }
    if (!await LoginUtils.isLogin()) {
      return;
    }
    _returnToAiAfterLogin = false;
    if (state.selectedIndex != 1) {
      switchToTab(1, triggerAiEntryOverview: true);
    }
  }

  Future<void> _triggerMineLoginIfNeeded() async {
    if (await LoginUtils.isLogin()) {
      return;
    }
    if (!Get.isRegistered<MineLogic>()) {
      LogUtil().logW(
        tag: TAG,
        msg: 'auto login skipped: MineLogic not registered',
      );
      return;
    }
    await Get.find<MineLogic>().getLoginToken();
  }

  void onItemTaped(int index) {
    switchToTab(index, triggerAiEntryOverview: true);
  }

  /// 切换底栏 Tab。[triggerAiEntryOverview] 为 false 时进入 AI Tab 不触发常规进 Tab 概览（NFC 扫描分析走独立逻辑）。
  void switchToTab(int index, {bool triggerAiEntryOverview = true}) {
    final int previousIndex = state.selectedIndex;
    // 从「去登录」进我的后，若用户未登录就切走其它 Tab，取消回 AI。
    if (_returnToAiAfterLogin &&
        previousIndex == 2 &&
        index != 1 &&
        index != 2) {
      _returnToAiAfterLogin = false;
    }
    state.selectedIndex = index;
    if (index == 1) {
      clearAiTabBreathingHint();
    }
    update();
    if (index == 0 && previousIndex != 0) {
      // 回到数据 Tab：若当前子页是泵页，启动 SN 占位搜连 / 重连。
      _maybeNotifyUtouchPumpPageVisible();
    }
    if (previousIndex == 0 && index != 0) {
      // 离开数据 Tab：若当前在泵页，停止 SN 搜连。
      _maybePauseUtouchPumpSnScan();
    }
    if (!Get.isRegistered<AiAssistantLogic>()) {
      return;
    }
    final AiAssistantLogic assistantLogic = Get.find<AiAssistantLogic>();
    if (previousIndex == 1 && index != 1) {
      assistantLogic.closeBottomExpandPanels();
    }
    assistantLogic.state.healthTabSelected = index == 1;
    assistantLogic.state.questionFocusNode.unfocus();
    if (index == 1) {
      assistantLogic.maybeSyncSopSessionOnHealthEntry();
      if (triggerAiEntryOverview) {
        unawaited(assistantLogic.maybeFetchGlucoseOverviewOnHealthEntry());
      }
    }
  }

  void _maybeNotifyUtouchPumpPageVisible() {
    if (!Get.isRegistered<DataLogic>() ||
        !Get.isRegistered<UtouchInsulinPumpLogic>()) {
      return;
    }
    final DataLogic dataLogic = Get.find<DataLogic>();
    final int i = dataLogic.state.currentIndex;
    if (i >= 0 &&
        i < dataLogic.state.pages.length &&
        dataLogic.state.pages[i] is UtouchInsulinPumpPage) {
      unawaited(Get.find<UtouchInsulinPumpLogic>().onPageVisible());
    }
  }

  void _maybePauseUtouchPumpSnScan() {
    if (!Get.isRegistered<DataLogic>()) {
      unawaited(UtouchPumpSnBindCoordinator.instance.pauseOnPageHidden());
      return;
    }
    final DataLogic dataLogic = Get.find<DataLogic>();
    final int i = dataLogic.state.currentIndex;
    if (i >= 0 &&
        i < dataLogic.state.pages.length &&
        dataLogic.state.pages[i] is UtouchInsulinPumpPage) {
      if (Get.isRegistered<UtouchInsulinPumpLogic>()) {
        unawaited(Get.find<UtouchInsulinPumpLogic>().onPageHidden());
      } else {
        unawaited(UtouchPumpSnBindCoordinator.instance.pauseOnPageHidden());
      }
    }
  }

  //上传血糖数据
  Future uploadBGMData() async {
    if(await NetUtils.isNetWorkConnected()) {
      state.patient = await DBUtil().getSinglePatient();
      List<BloodGlucoseRecordData> bgmList = await DBUtil().getGlucoseRecord(state.patient?.patientId ?? -1, needUpload: true);
      List<UploadBgmEntity> uploadList = [];
      List<BloodGlucoseRecordCompanion> companionList = [];
      for (var glucoseRecordData in bgmList) {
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
        companionList.add(glucoseRecordData.copyWith(needUpload: false).toCompanion(false));
      }
      if(uploadList.isEmpty) {
        LogUtil().logE(tag: TAG, msg: 'no bgm data upload');
        return;
      }
      ResultBean ret = await HttpManager().post(CommonNetUrl.uploadBgmGlucose, params: json.encode(uploadList));
      if(ret.isSuccess()) {
        await DBUtil().insertBGMDataList(companionList, state.patient?.patientId ?? -1);
      }
    }
  }

  //上传血脂数据
  Future uploadBloodLipidData() async {
    if(await NetUtils.isNetWorkConnected()) {
      state.patient = await DBUtil().getSinglePatient();
      List<BloodLipidRecordData> lipidList = await DBUtil().getBloodLipidRecord(state.patient?.patientId ?? -1, needUpload: true);
      List<UploadLipidEntity> uploadList = [];
      List<BloodLipidRecordCompanion> companionList = [];
      for (var lipidRecordData in lipidList) {
        UploadLipidEntity uploadEntity = UploadLipidEntity();
        uploadEntity.patientId = (state.patient?.patientId ?? -1) == -1 ? null : '${state.patient?.patientId}';
        uploadEntity.measureTime = lipidRecordData.measureTime;
        uploadEntity.tc = lipidRecordData.mTc;
        uploadEntity.tg = lipidRecordData.mTg;
        uploadEntity.hdlC = lipidRecordData.mHdlC;
        uploadEntity.ldlC = lipidRecordData.mLdlC;
        uploadEntity.tcHdlC = lipidRecordData.mTcHdlC;
        uploadEntity.equipmentSn = lipidRecordData.deviceSN;
        uploadEntity.equipmentType = lipidRecordData.equipmentType;
        uploadEntity.dataSource = lipidRecordData.dataSource;
        uploadEntity.remark = '';
        uploadList.add(uploadEntity);
        companionList.add(lipidRecordData.copyWith(needUpload: false).toCompanion(false));
      }
      if(uploadList.isEmpty) {
        LogUtil().logE(tag: TAG, msg: 'no bloodLipid data upload');
        return;
      }
      ResultBean ret = await HttpManager().post(CommonNetUrl.uploadBloodLipid, params: json.encode(uploadList));
      if(ret.isSuccess()) {
        await DBUtil().insertBloodLipidDataList(companionList, state.patient?.patientId ?? -1);
      }
    }
  }

  //上传尿酸数据
  Future uploadUricAcidData() async {
    if(await NetUtils.isNetWorkConnected()) {
      state.patient = await DBUtil().getSinglePatient();
      List<UricAcidRecordData> uricAcidList = await DBUtil().getUricAcidRecord(state.patient?.patientId ?? -1, needUpload: true);
      List<UploadUricAcidEntity> uploadList = [];
      List<UricAcidRecordCompanion> companionList = [];
      for (var uricAcidRecordData in uricAcidList) {
        UploadUricAcidEntity uploadEntity = UploadUricAcidEntity();
        uploadEntity.patientId = (state.patient?.patientId ?? -1) == -1 ? null : '${state.patient?.patientId}';
        uploadEntity.measureTime = uricAcidRecordData.measureTime;
        uploadEntity.measureValue = (uricAcidRecordData.value ?? 0).toInt();
        uploadEntity.equipmentSn = uricAcidRecordData.deviceSN;
        uploadEntity.equipmentType = uricAcidRecordData.equipmentType;
        uploadEntity.dataSource = uricAcidRecordData.dataSource;
        uploadEntity.remark = '';
        uploadList.add(uploadEntity);
        companionList.add(uricAcidRecordData.copyWith(needUpload: false).toCompanion(false));
      }
      if(uploadList.isEmpty) {
        LogUtil().logE(tag: TAG, msg: 'no uricAcid data upload');
        return;
      }
      ResultBean ret = await HttpManager().post(CommonNetUrl.uploadUricAcid, params: json.encode(uploadList));
      if(ret.isSuccess()) {
        await DBUtil().insertUricAcidDataList(companionList, state.patient?.patientId ?? -1);
      }
    }
  }

  //上传血酮数据
  Future uploadKetoneData() async {
    if(await NetUtils.isNetWorkConnected()) {
      state.patient = await DBUtil().getSinglePatient();
      List<KetoneRecordData> ketoneList = await DBUtil().getKetoneRecord(state.patient?.patientId ?? -1, needUpload: true);
      List<UploadKetoneEntity> uploadList = [];
      List<KetoneRecordCompanion> companionList = [];
      for (var ketoneRecordData in ketoneList) {
        UploadKetoneEntity uploadEntity = UploadKetoneEntity();
        uploadEntity.patientId = (state.patient?.patientId ?? -1) == -1 ? null : '${state.patient?.patientId}';
        uploadEntity.measureTime = ketoneRecordData.measureTime;
        uploadEntity.measureValue = '${ketoneRecordData.value}';
        uploadEntity.equipmentSn = ketoneRecordData.deviceSN;
        uploadEntity.equipmentType = ketoneRecordData.equipmentType;
        uploadEntity.dataSource = ketoneRecordData.dataSource;
        uploadEntity.remark = '';
        uploadList.add(uploadEntity);
        companionList.add(ketoneRecordData.copyWith(needUpload: false).toCompanion(false));
      }
      if(uploadList.isEmpty) {
        LogUtil().logE(tag: TAG, msg: 'no ketone data upload');
        return;
      }
      ResultBean ret = await HttpManager().post(CommonNetUrl.uploadBloodKetone, params: json.encode(uploadList));
      if(ret.isSuccess()) {
        await DBUtil().insertKetoneDataList(companionList, state.patient?.patientId ?? -1);
      }
    }
  }

  //上传绑定设备
  Future _uploadBindDevice() async {
    if(await NetUtils.isNetWorkConnected()) {
      state.patient = await DBUtil().getSinglePatient();
      List<BindDeviceData> deviceList = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_ANALYZER);
      if(deviceList.isNotEmpty) {
        BindDeviceData bindDevice = deviceList[0];
        if (bindDevice.communicationMethod == 2 && bindDevice.needUpload) { //蓝牙设备
          List<BindAnalyzerEntity> analyzerList = [];
          BindAnalyzerEntity bindAnalyzer = BindAnalyzerEntity();
          bindAnalyzer.analyzerSn = bindDevice.deviceSN;
          bindAnalyzer.bindTime = bindDevice.bindTime;
          bindAnalyzer.equipmentType = bindDevice.equipmentType;
          int patientIdInt;
          try {
            patientIdInt = state.patient?.patientId ?? -1;
          } catch (e) {
            patientIdInt = -1;
          }
          if(patientIdInt != -1) {
            bindAnalyzer.patientId = patientIdInt;
          }
          bindAnalyzer.operatType = 1; //1:绑定 0：解绑
          if(Platform.isAndroid) {
            bindAnalyzer.analyzerMac = bindDevice.deviceMac;
          } else if(Platform.isIOS) {
            bindAnalyzer.btUniqueCode = bindDevice.deviceMac;
          }
          analyzerList.add(bindAnalyzer);
          ResultBean ret = await HttpManager().post(CommonNetUrl.bindAnalyzer, params: analyzerList);
          if(ret.isSuccess()) {
            if((bindDevice.unBindTime ?? '').isEmpty) {  //没有解绑
              await DBUtil().insertBindDevice(bindDevice.copyWith(needUpload: false).toCompanion(false));
            }
          }
        }
      }
    }
  }

  //解绑设备
  Future _uploadUnBindDevice() async {
    if(await NetUtils.isNetWorkConnected()) {
      state.patient = await DBUtil().getSinglePatient();
      List<BindDeviceData> deviceList = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_ANALYZER);
      if(deviceList.isNotEmpty) {
        BindDeviceData bindDevice = deviceList[0];
        if (bindDevice.communicationMethod == 2 && bindDevice.needUpload) { //蓝牙设备
          List<BindAnalyzerEntity> unBindDeviceList = [];
          BindAnalyzerEntity unBindDevice = BindAnalyzerEntity();
          unBindDevice.analyzerSn = bindDevice.deviceSN;
          unBindDevice.bindTime = bindDevice.bindTime;
          unBindDevice.equipmentType = bindDevice.equipmentType;
          if(state.patient?.patientId != -1) {
            unBindDevice.patientId = state.patient?.patientId;
          }
          unBindDevice.operatType = 0;//1:绑定 0：解绑
          if(Platform.isAndroid) {
            unBindDevice.analyzerMac = bindDevice.deviceMac;
          } else if(Platform.isIOS) {
            unBindDevice.btUniqueCode = bindDevice.deviceMac;
          }
          unBindDeviceList.add(unBindDevice);
          ResultBean ret = await HttpManager().post(CommonNetUrl.bindAnalyzer, params: unBindDeviceList);
          if(ret.isSuccess()) {
            await DBUtil().insertBindDevice(bindDevice.copyWith(needUpload: false).toCompanion(false));
          }
        }
      }
    }
  }

  Future<void> requestNotificationPermission() async {
    final result = await PermissionUtils.requestNotificationPermissions();
    if (result == PermissionRequestResult.cancelled) {
      return;
    }
    if (result == PermissionRequestResult.denied) {
      _pendingEnableNotificationAfterSettings = true;
      await PermissionUtils.promptSettingsIfDenied(
        result: result,
        settingsKey: 'notification',
        title: '通知权限',
        content: '为了更好地为您提供服务，需要您打开允许通知开关',
      );
      return;
    }
    NotificationChannel().enableNotification();
  }

  Future screenResumed() async {
    await UtouchPumpConnectionCoordinator.instance.onAppResumed();
    await PatchPumpConnectionCoordinator.instance.onAppResumed();

    // 从系统设置返回后：如果用户已开启通知权限，则自动启用前台通知服务
    if (_pendingEnableNotificationAfterSettings) {
      final status = await Permission.notification.status;
      if (status.isGranted) {
        _pendingEnableNotificationAfterSettings = false;
        NotificationChannel().enableNotification();
      }
    }

    // 厂商通道后台常无法感知推送到达：回前台统一轻量合并拉对话历史（不强制贴底）。
    if (Get.isRegistered<AiAssistantLogic>()) {
      await Get.find<AiAssistantLogic>().trySoftRefreshHistoryForResumeSop();
    }
  }
}
