import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/channels/ble_channel.dart';
import 'package:ecare_health_flutter/channels/nfc_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/common_widget/loading_dialog.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/eaglenos/cgm/device_status.dart';
import 'package:ecare_health_flutter/eaglenos/cgm/measurement_data.dart';
import 'package:ecare_health_flutter/eaglenos/eaglenos_cgm_operator.dart';
import 'package:ecare_health_flutter/entity/algorithm_results_entity.dart';
import 'package:ecare_health_flutter/entity/bluetooth_device_entity.dart';
import 'package:ecare_health_flutter/entity/cgm_active_entity.dart';
import 'package:ecare_health_flutter/entity/cgm_data_entity.dart';
import 'package:ecare_health_flutter/entity/cgm_entity.dart';
import 'package:ecare_health_flutter/entity/cgm_info_entity.dart';
import 'package:ecare_health_flutter/entity/libre2_long_key_mac_entity.dart';
import 'package:ecare_health_flutter/entity/upload_cgm_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/ui/data_page/data_logic.dart';
import 'package:ecare_health_flutter/ui/data_page/data_state.dart';
import 'package:ecare_health_flutter/ui/glucose_measure/glucose_view.dart';
import 'package:ecare_health_flutter/ui/index_page/index_logic.dart';
import 'package:ecare_health_flutter/ui/index_page/index_state.dart';
import 'package:ecare_health_flutter/utils/ble_permission_manager.dart';
import 'package:ecare_health_flutter/utils/eaglenos_bluetooth_handler.dart';
import 'package:ecare_health_flutter/utils/linechart_utils.dart';
import 'package:ecare_health_flutter/utils/login_prompt_utils.dart';
import 'package:ecare_health_flutter/utils/math_utils.dart';
import 'package:ecare_health_flutter/utils/libre2_bluetooth_glucose_corrector.dart';
import 'package:ecare_health_flutter/utils/libre2_mqtt_service.dart';
import 'package:ecare_health_flutter/utils/libre2_reconnect_scheduler.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';
import 'package:ecare_health_flutter/utils/app_system_ui.dart';
import 'package:ecare_health_flutter/utils/timer_utils.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:get/get.dart' as Getx;
import 'package:drift/drift.dart' as drift;

import 'glucose_state.dart';

class GlucoseMeasureLogic extends BaseGetxController {
  static const String TAG = 'GlucoseMeasureLogic';
  final GlucoseMeasureState state = GlucoseMeasureState();
  final DataState dataState = Getx.Get.find<DataLogic>().state;
  final IndexState indexState = Getx.Get.find<IndexLogic>().state;

  final audioPlayer = AudioPlayer();
  Future<void> _soundQueue = Future<void>.value();
  late BuildContext context;
  int mServiceCreateTime = 0;
  //网络监听
  late Connectivity _connectivity;
  late StreamSubscription<List<ConnectivityResult>> _connectivitySubscription;
  //请求超时倒计时
  Timer? _timer;
  int countDownTime = 0;
  //超时后取消当前网络请求
  CancelToken? uploadCGMCancelToken;
  CancelToken? downloadCGMCancelToken;
  CancelToken? getImgUrlCancelToken;
  int _abnormalRealtimeGlucoseCount = 0;
  DateTime? _lastAbnormalRealtimeGlucoseTime;
  /// NFC 绑定流程进行中；此期间避免 _loadCGMData 等异步回调覆盖 sensorType。
  bool _nfcBindingInProgress = false;
  /// LibreH/Libre2 本次 NFC 扫描后需走「跳转 AI → 上传成功 → 扫描概览」链路。
  bool _pendingNfcAiAnalyze = false;
  final Libre2ReconnectScheduler _libre2ReconnectScheduler =
      Libre2ReconnectScheduler(tag: TAG);

  bool _isLibre2SensorType(int sensorType) =>
      sensorType == SensorType.LIBRE2_TYPE;

  bool _isLibreHSensorType(int sensorType) =>
      sensorType == SensorType.LIBREH_TYPE;

  bool _isLibreNfcSensorType(int sensorType) =>
      _isLibre2SensorType(sensorType) || _isLibreHSensorType(sensorType);

  void _applySensorTypeFromNfc(int? sensorType) {
    if (sensorType != null && sensorType > 0) {
      state.sensorType = sensorType;
    }
  }

  void _syncSensorTypeFromPatient({bool force = false}) {
    final int patientSensorType = state.patient?.sensorType ?? 0;
    if (force || !_nfcBindingInProgress || patientSensorType > 0) {
      state.sensorType = patientSensorType;
    }
  }

  @override
  void onInit() {
    super.onInit();
    BluetoothHandler().unInit();
    //注册EventBus
    _registerEventBus();
    //注册网络监听
    _initNetConnect();
  }

  @override
  void dispose() {
    //取消网络监听
    _connectivitySubscription.cancel();
    //停止初始化倒计时
    GlobalTimer().stopTimer();
    //释放声音播放器
    audioPlayer.dispose();
    //取消注册EventBus
    _unRegisterEventBus();
    unInitBluetoothEventBus();
    unInitEaglenosEventBus();
    //释放定时器
    _stopTimer();
    super.dispose();
  }

  @override
  void onReady() async {
    super.onReady();

    state.bluetoothDevice = BluetoothHandler().mBluetoothDevice;
    state.patient = await DBUtil().getSinglePatient();
    state.cgmSN = state.patient?.cgmSn;
    state.sensorType = state.patient?.sensorType ?? 0;
    await _loadCGMData();
    await _registerCgmBleListeners();

    bool isCurrentPage = currentPageIsGlucoseMeasure();
    if(state.patient != null) {
      if(isCurrentPage) {
        AppSystemUi.applyLightContent();
      }
      //同步CGM数据
      await _synCgmData();
    }

  }

  Future<void> _registerCgmBleListeners() async {
    String libre2BluetoothName = await LocalStorage.get(LocalStorageKey.LIBRE2_BLE_NAME) ?? '';
    String libre2MacAddress = await LocalStorage.get(LocalStorageKey.LIBRE2_MAC_ADDRESS) ?? '';

    String eaglenosBluetoothName = await LocalStorage.get(LocalStorageKey.EAGLENOS_BLE_NAME) ?? '';
    String eaglenosAddress = await LocalStorage.get(LocalStorageKey.EAGLENOS_MAC_ADDRESS) ?? '';

    if(libre2BluetoothName.isNotEmpty && libre2MacAddress.isNotEmpty) {
      //蓝牙监听
      initBluetoothEventBus();
    } else if(eaglenosBluetoothName.isNotEmpty && eaglenosAddress.isNotEmpty) {
      //蓝牙监听
      initEaglenosEventBus();
    }

  }

  //当前页面是主页面,并且是CGM血糖测量界面
  bool currentPageIsGlucoseMeasure () {
    int bgmPageIndex = dataState.pages.indexWhere((page) => page is GlucoseMeasurePage);
    return Getx.Get.currentRoute == Routes.INDEX_PAGE
        && dataState.currentIndex == bgmPageIndex;
  }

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
      //APP启动时也会收到网络连接的回调，此时不需要重复调用获取CGM数据接口
      int lastTime = DateTime.now().millisecondsSinceEpoch - mServiceCreateTime;
      if (lastTime < 15000) {
        LogUtil().logE(tag: TAG, msg: "rcv net connect(glucose_logic init), no need sync data  lastTime = $lastTime");
      } else {
        LogUtil().logE(tag: TAG, msg: 'network connect');
        Future.delayed(Duration(seconds: 10),() {
          _synCgmData();
        });
      }
    }
  }

  //监听亮屏, 15分钟同步数据
  Future screenResumed() async{
    String lastSyncTime = await LocalStorage.get(LocalStorageKey.TIME_SYNC_CGM_DATA) ?? '';
    int lastFrom = MyDateUtil.getMinutesFromCurrent(lastSyncTime);
    LogUtil().logE(tag: TAG, msg: 'screenResumed, 距上次同步时间：$lastFrom分钟');
    if(lastSyncTime.isEmpty || lastFrom == -1 || lastFrom >= 15)
    {
      await _synCgmData();
    }
  }

  //注册EventBus
  void _registerEventBus() {
    EventBus().on(EventBusName.SENSOR_STATUS, _handleSensorStatusEvent);
    EventBus().on(EventBusName.GET_REPORT_IMAGE, _getReportImage);
    EventBus().on(EventBusName.REFRESH_GLU_LOGININFO, _getLoginInfo);
    EventBus().on(EventBusName.REFRESH_GLU_CGMINFO, _refreshCGMInfo);
    EventBus().on(EventBusName.REFRESH_DATA_PAGE, _refreshPageSpacing);
    EventBus().on(EventBusName.BLE_GLUCOSE_RESULT, _bleGlucoseResult);

    //绑定晶捷CGM设备
    EventBus().on(EventBusName.EAGLENOS_BIND_EAGLENOS_DEVICE, _eaglenosCGMBind);
    EventBus().on(EventBusName.EAGLENOS_BIND_PATIENT, _eaglenosCGMBindPatient);
    //绑定服务端返回的设备
    EventBus().on(EventBusName.BIND_SERVICE_DEVICE_CONNECT, _serviceDeviceBind);
  }

  //取消注册EventBus
  void _unRegisterEventBus() {
    EventBus().off(EventBusName.SENSOR_STATUS, _handleSensorStatusEvent);
    EventBus().off(EventBusName.GET_REPORT_IMAGE, _getReportImage);
    EventBus().off(EventBusName.REFRESH_GLU_LOGININFO, _getLoginInfo);
    EventBus().off(EventBusName.REFRESH_GLU_CGMINFO, _refreshCGMInfo);
    EventBus().off(EventBusName.REFRESH_DATA_PAGE, _refreshPageSpacing);
    EventBus().off(EventBusName.BLE_GLUCOSE_RESULT, _bleGlucoseResult);

    EventBus().off(EventBusName.EAGLENOS_BIND_EAGLENOS_DEVICE, _eaglenosCGMBind);
    EventBus().off(EventBusName.EAGLENOS_BIND_PATIENT, _eaglenosCGMBindPatient);
    EventBus().off(EventBusName.BIND_SERVICE_DEVICE_CONNECT, _serviceDeviceBind);
  }

  //有胰岛素Tab时刷新界面，底部空白部分适当
  Future _refreshPageSpacing(arg) async {
    LogUtil().logE(tag: TAG, msg: 'bind or unbind insulin, refresh spacing');
    update();
  }

  //解绑CGM设备
  Future _refreshCGMInfo(arg) async {
    LogUtil().logE(tag: TAG, msg: '解绑CGM设备，刷新界面');
    final String oldCgmSn = state.cgmSN ?? '';
    if (oldCgmSn.isNotEmpty) {
      await _clearRealtimeGlucoseAbnormalHistory(oldCgmSn);
    }
    if(state.sensorType == SensorType.LIBRE2_TYPE) {
      //取消蓝牙监听
      unInitBluetoothEventBus();
    } else if(state.sensorType == SensorType.EAGLENOS_TYPE) {
      //取消蓝牙监听
      unInitEaglenosEventBus();
    }
    _loadCGMData();
  }

  //患者信息变更
  Future _getLoginInfo(arg) async {
    LogUtil().logE(tag: TAG, msg: '患者信息变更，刷新患者信息');
    state.patient = await DBUtil().getSinglePatient();
    state.cgmSN = state.patient?.cgmSn;
    _syncSensorTypeFromPatient();
    refreshView();
    // 登录后患者已有 CGM SN 时立即拉历史，避免仅顶栏有佩戴天数、本地无血糖
    if ((state.cgmSN ?? '').isNotEmpty) {
      unawaited(_synCgmData());
    }
  }

  //同步CGM数据
  Future _synCgmData() async{
    LogUtil().logE(tag: TAG, msg: 'isSyncCgmData = ${state.isSyncCgmData}');
    if(state.isSyncCgmData)
    {
      LogUtil().logE(tag: TAG, msg: '正在同步血糖数据');
      if (_pendingNfcAiAnalyze) {
        // 当前已有同步：结束后再跑一轮，确保 NFC uploadDone 能发出。
        unawaited(_synCgmDataWhenIdleForNfcAnalyze());
      }
      return;
    }
    state.isSyncCgmData = true;
    final bool forNfcAiAnalyze = _pendingNfcAiAnalyze;
    bool aiUploadSuccess = true;
    try {
    List<CgmDataData> uploadData = await DBUtil().getPatientUploadData(state.patient?.cgmSn ?? '');
    if (uploadData.isEmpty)
    {
      await _downloadCgmData();
      //缓存报告地址
      state.isGetReportUrl = true;
      await _getReportImageUrl();
    } else {
      await _uploadCgmData(uploadData);

      // List<CgmDataData> aiUploadData = [];
      // for (var data in uploadData) {
      //   DateTime measureTime = DateTime.parse(data.measureTime);
      //   DateTime newMeasureTime = measureTime.add(Duration(days: 365 + 7));
      //   aiUploadData.add(data.copyWith(measureTime: MyDateUtil.formatyDateMdHmss(newMeasureTime)));
      // }
      List<CgmDataData> aiUploadData = uploadData;
      aiUploadData = aiUploadData.where((data) => data.dataType < 3).toList(); //过滤补充的数据
      if(state.sensorType == SensorType.EAGLENOS_TYPE) { //晶捷CGM过滤初始化过程中的值
        aiUploadData = aiUploadData.where((data) => data.index > 20).toList();
      }
      aiUploadSuccess = await HttpRequestManager().batchUploadCgmData(
          aiUploadData, state.cgmSN, state.sensorType);
    }
    } finally {
      if (forNfcAiAnalyze) {
        _pendingNfcAiAnalyze = false;
        EventBus().emit(EventBusName.NFC_SCAN_AI_ANALYZE, {
          'phase': 'uploadDone',
          'success': aiUploadSuccess,
        });
      }
      await LocalStorage.save(LocalStorageKey.TIME_SYNC_CGM_DATA, MyDateUtil.formatyDateMdHmss(DateTime.now()));
      state.isSyncCgmData = false;
      setIdle();
    }
  }

  Future<void> _synCgmDataWhenIdleForNfcAnalyze() async {
    while (state.isSyncCgmData) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    if (!_pendingNfcAiAnalyze) {
      return;
    }
    await _synCgmData();
  }

  /// LibreH / Libre2 NFC 扫描成功：切到 AI Tab，并展示「正在分析…」直至数据上传 AI 完成。
  void _beginNfcScanAiAnalyzeFlow() {
    _pendingNfcAiAnalyze = true;
    if (Getx.Get.isRegistered<IndexLogic>()) {
      Getx.Get.find<IndexLogic>().switchToTab(1, triggerAiEntryOverview: false);
    }
    EventBus().emit(EventBusName.NFC_SCAN_AI_ANALYZE, {'phase': 'start'});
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
        _dismissProgress();
        state.isSyncCgmData = false;
        state.isGetReportUrl = false;
        uploadCGMCancelToken?.cancel();
        downloadCGMCancelToken?.cancel();
        getImgUrlCancelToken?.cancel();
        //加载报告超时，status = -1
        EventBus().emit(EventBusName.REFRESH_REPORT_IMAGE, ['-1']);
      }
    });
  }

  void _stopTimer() {
    countDownTime = 0;
    _timer?.cancel();
    _timer = null;
  }

  //获取历史CGM数据（v2 分页接口）
  Future _downloadCgmData() async {
    if(await NetUtils.isNetWorkConnected())
    {
      if(state.patient != null && (state.cgmSN ?? '').isNotEmpty){
        //网络请求超时倒计时
        _startTimeOutTimer();
        downloadCGMCancelToken = CancelToken();
        Map<String,dynamic> params = {};
        params['cgmSN'] = state.cgmSN;
        if(state.patient != null && state.patient?.patientId != -1) {
          params['patientId'] = state.patient?.patientId;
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
                  patientId: state.patient?.patientId ?? -1, index: int.parse(cgmData.index ?? '0'),
                  value: cgmData.value ?? 0, originalValue: cgmData.originalValue,measureTime: cgmData.measureTime ?? '',
                  dataType: cgmData.dataType ?? 2, cgmSN: cgmData.cgmSN ?? '',
                  manufactor: cgmData.manufactor ?? '', needUpload: false);
              CgmDataCompanion companion = cgmDataData.toCompanion(false);
              companionList.add(companion);
            }
            if(state.sensorType == SensorType.LIBRE2_TYPE) {
              await DBUtil().insertLibre2CgmDataList(companionList, state.cgmSN ?? '');
            } else {
              await DBUtil().insertCgmDataList(companionList, state.cgmSN ?? '');
            }
          }
          if(state.sensorType == SensorType.EAGLENOS_TYPE) {
            state.mCgmDataList = await DBUtil().getEaglenosCgmDataList(state.cgmSN ?? '');
          } else {
            state.mCgmDataList = await DBUtil().getCgmDataList(state.cgmSN ?? '', HesiConstants.COMPLEMENT_CGM);
          }
          state.mCgmDataList.sort((cgmData1,cgmData2){
            return cgmData2.measureTime.compareTo(cgmData1.measureTime);
          });
          refreshView();
        } else {
          _loadCGMData();
        }
        _dismissProgress();
      } else {
        _loadCGMData();
      }
    } else {
      _loadCGMData();
    }
  }

  //批量上传CGM数据
  Future _uploadCgmData(List<CgmDataData> uploadData) async {
    if(await NetUtils.isNetWorkConnected())
    {
      if(state.patient != null){
          //只有一条实时值时,不上传
          if (uploadData.length == 1 &&
              uploadData[0].index == HesiConstants.LIBRE2_REALTIME_CGM_INDEX) {
            return;
          }
          List<UploadCgmEntity> cgmDataList = [];
          UploadCgmEntity? realData;
          for (var cgmData in uploadData)
          {
            UploadCgmEntity uploadCgm = UploadCgmEntity();
            uploadCgm.patientId = state.patient?.patientId;
            uploadCgm.cgmSN = cgmData.cgmSN;
            uploadCgm.manufactor = cgmData.manufactor;
            uploadCgm.measureTime = cgmData.measureTime;
            uploadCgm.value = cgmData.value;
            uploadCgm.dataType = cgmData.dataType;
            uploadCgm.index = cgmData.index;
            uploadCgm.originalValue = cgmData.originalValue;
            if(cgmData.dataType == 5 && cgmData.index == HesiConstants.LIBRE2_REALTIME_CGM_INDEX) {
              realData = uploadCgm;
            } else {
              cgmDataList.add(uploadCgm);
            }
          }
          if(realData != null) {
            cgmDataList.add(realData);
          }
          LogUtil().logE(tag: TAG, msg: 'upload cgmDataList size = ${cgmDataList.length}');
          //网络请求超时倒计时
          _startTimeOutTimer();
          uploadCGMCancelToken = CancelToken();
          ResultBean result = await HttpManager().post(CommonNetUrl.uploadCgmData,params: json.encode(cgmDataList),cancelToken: uploadCGMCancelToken);
          _stopTimer();
          if (result.isSuccess())
          {
            //上传成功,修改本地数据上传状态
            _dataUploaded(uploadData);
            await Future.delayed(const Duration(milliseconds: 3000));
            await _downloadCgmData();
            state.isGetReportUrl = true;
            //缓存报告地址
            await _getReportImageUrl();
          } else {
            _loadCGMData();
          }
      } else {
        _loadCGMData();
      }
    } else {
      _loadCGMData();
    }
  }

  Future<void> _dataUploaded(List<CgmDataData> uploadList) async {
    List<CgmDataCompanion> companionList = [];
    for (var data in uploadList) {
      CgmDataCompanion companion = data.copyWith(needUpload: false).toCompanion(false);
      companionList.add(companion);
    }
    if(state.sensorType == SensorType.LIBRE2_TYPE) {
      await DBUtil().insertLibre2CgmDataList(companionList, state.cgmSN ?? '');
    } else {
      await DBUtil().insertCgmDataList(companionList, state.cgmSN ?? '');
    }
  }

  //CMG报告界面的通知,获取报告URL
  Future _getReportImage(arg) async {
    LogUtil().logE(tag: TAG, msg: 'isGetReportUrl = ${state.isGetReportUrl}');
    if(!state.isGetReportUrl) {
      await _getReportImageUrl();
    }
  }
  //同步完数据以后获取报告地址
  Future _getReportImageUrl() async{
    //上一次获取报告时,CGM数据条数
    String? cgmDataCount = await LocalStorage.get(LocalStorageKey.CGM_DATA_COUNT_KEY);
    //上一次获取报告的时间
    String? saveTime = await LocalStorage.get(LocalStorageKey.CGM_REPORT_TIME_KEY);
    String? cgmSN = await LocalStorage.get(LocalStorageKey.CGM_SN_KEY);
    //获取报告的时间间隔,单位小时
    String? reportInterval = await LocalStorage.get(LocalStorageKey.REPORT_INTERVAL_KEY);
    String mStartTime = state.patient?.cgmStartTime ?? '';
    bool deviceIsInit = false;
    if(mStartTime.isNotEmpty) {
      int second = MyDateUtil.calculateTimeDiffSecond(DateTime.parse(mStartTime), DateTime.now());
      if(second < state.initTime) {
        deviceIsInit = true;
      }
    }
    if(state.sensorType == SensorType.LIBRE2_TYPE) {
      //没有缓存或者缓存过期，从网络获取报告
      if(((saveTime??'').isEmpty || DateTime.now().millisecondsSinceEpoch - int.parse(saveTime??'0') > (30*60*1000)  //缓存超时(30分钟)
          || (cgmDataCount??'').isEmpty || ((state.patient?.cgmSn ?? '').isNotEmpty && state.patient?.cgmSn != cgmSN))  //不是同一个CGM设备
          && !deviceIsInit) // 不是初始化期间
      {
        await _getServerReportImageUrl();
      } else {
        state.imageUrl = await LocalStorage.get(LocalStorageKey.REPORT_IMAGE_KEY);
        EventBus().emit(EventBusName.REFRESH_REPORT_IMAGE, [state.imageUrl]);
        state.isGetReportUrl = false;
      }
    } else if(state.sensorType == SensorType.EAGLENOS_TYPE) {
      double countLimit = int.parse(reportInterval ?? '0') * HesiConstants.EAGLENOS_REPORT_COUNT_LIMIT;
      if(countLimit == 0) {
        countLimit = HesiConstants.EAGLENOS_REPORT_COUNT_LIMIT;
      }
      //没有缓存或者缓存过期，从网络获取报告
      if(((saveTime??'').isEmpty || DateTime.now().millisecondsSinceEpoch - int.parse(saveTime??'0') > (int.parse(reportInterval ?? '0')*60*60*1000)  //缓存超时
          || (cgmDataCount??'').isEmpty || state.mCgmDataList.length - int.parse(cgmDataCount??'0') > countLimit  //扫描到的数据条数大于1小时产生的数据
          || ((state.patient?.cgmSn ?? '').isNotEmpty && state.patient?.cgmSn != cgmSN))  //不是同一个CGM设备
          && !deviceIsInit) // 非初始化期间
          {
        await _getServerReportImageUrl();
      } else {
        state.imageUrl = await LocalStorage.get(LocalStorageKey.REPORT_IMAGE_KEY);
        EventBus().emit(EventBusName.REFRESH_REPORT_IMAGE, [state.imageUrl]);
        state.isGetReportUrl = false;
      }
    } else {
      //每小时产生4条数据, 时间间隔*4
      double countLimit = int.parse(reportInterval ?? '0') * HesiConstants.REPORT_COUNT_LIMIT;
      if(countLimit == 0) {
        countLimit = HesiConstants.REPORT_COUNT_LIMIT;
      }
      //没有缓存或者缓存过期，从网络获取报告
      if(((saveTime??'').isEmpty || DateTime.now().millisecondsSinceEpoch - int.parse(saveTime??'0') > (int.parse(reportInterval ?? '0')*60*60*1000)  //缓存超时
          || (cgmDataCount??'').isEmpty || state.mCgmDataList.length - int.parse(cgmDataCount??'0') > countLimit  //扫描到的数据条数大于1小时产生的数据
          || ((state.patient?.cgmSn ?? '').isNotEmpty && state.patient?.cgmSn != cgmSN))  //不是同一个CGM设备
              && !deviceIsInit) //非初始化
          {
        await _getServerReportImageUrl();
      } else {
        state.imageUrl = await LocalStorage.get(LocalStorageKey.REPORT_IMAGE_KEY);
        EventBus().emit(EventBusName.REFRESH_REPORT_IMAGE, [state.imageUrl]);
        state.isGetReportUrl = false;
      }
    }
  }

  Future _getServerReportImageUrl() async{
    if(await NetUtils.isNetWorkConnected() && (state.patient?.cgmSn ?? '').isNotEmpty) {
      _startTimeOutTimer();
      getImgUrlCancelToken = CancelToken();
      ResultBean ret = await HttpManager().get(CommonNetUrl.getCgmImage,params: {'cgmSN':state.patient?.cgmSn},cancelToken: getImgUrlCancelToken);
      _stopTimer();
      if (ret.isSuccess())
      {
        if (ret.content == null)
        {
          LogUtil().logE(tag: TAG, msg: 'get report from server success but null');
        }
        else
        {
          String imageUrl = ret.content;
          LogUtil().logE(tag: TAG, msg: 'get report from server success: $imageUrl');
          if(imageUrl.isNotEmpty)
          {
            state.imageUrl = imageUrl;
            await LocalStorage.save(LocalStorageKey.REPORT_IMAGE_KEY, imageUrl);
            await LocalStorage.save(LocalStorageKey.CGM_SN_KEY, state.patient?.cgmSn);
            await LocalStorage.save(LocalStorageKey.CGM_DATA_COUNT_KEY, '${state.mCgmDataList.length}');
            await LocalStorage.save(LocalStorageKey.CGM_REPORT_TIME_KEY, '${DateTime.now().millisecondsSinceEpoch}');
          }
        }
      }
      EventBus().emit(EventBusName.REFRESH_REPORT_IMAGE, [state.imageUrl]);
      state.isGetReportUrl = false;
    } else{
      String? cgmSN = await LocalStorage.get(LocalStorageKey.CGM_SN_KEY);
      if(state.patient?.cgmSn == cgmSN)
      {
        state.imageUrl = await LocalStorage.get(LocalStorageKey.REPORT_IMAGE_KEY);
      }
      EventBus().emit(EventBusName.REFRESH_REPORT_IMAGE, [state.imageUrl]);
      state.isGetReportUrl = false;
    }
  }

  _loadCGMData() async{
    _dismissProgress();
    LogUtil().logE(tag: TAG, msg: '加载本地数据');
    state.patient = await DBUtil().getSinglePatient();
    _syncSensorTypeFromPatient();
    if(state.sensorType == SensorType.EAGLENOS_TYPE) {
      state.mCgmDataList = await DBUtil().getEaglenosCgmDataList(state.cgmSN ?? '');
    } else {
      state.mCgmDataList = await DBUtil().getCgmDataList(state.cgmSN ?? '', HesiConstants.COMPLEMENT_CGM);
    }
    state.mCgmDataList.sort((cgmData1,cgmData2){
      return cgmData2.measureTime.compareTo(cgmData1.measureTime);
    });
    await refreshView();
  }

  Future refreshView() async{
    //显示实时值
    await _calculateRealGlucose();
    //显示探头状态
    await _showSensorState();
    //计算TIR
    await _calculateInRange();
    //计算平均值
    await _calculateAverage();
    update();
    setIdle();
    EventBus().emit(EventBusName.REFRESH_CGM_LOCAL_DATA);
  }

  //显示探头状态
  _showSensorState() async {
    if (state.patient == null) {
      state.sensorState = '';
      GlobalTimer().stopTimer();
      return;
    }

    if (state.patient?.cgmStudyStatus == 1) {
      final dayDifference = MyDateUtil.getDaysFromCurrent(state.patient?.cgmStartTime ?? '');
      LogUtil().logE(tag: TAG, msg: 'cgmStartTime = ${state.patient?.cgmStartTime ?? ''}, dayDifference = $dayDifference');
      if(state.sensorType == SensorType.EAGLENOS_TYPE) {
        final eaglenosBluetoothName = await LocalStorage.get(LocalStorageKey.EAGLENOS_BLE_NAME) ?? '';
        final eaglenosAddress = await LocalStorage.get(LocalStorageKey.EAGLENOS_MAC_ADDRESS) ?? '';

        final diffSecond = MyDateUtil.calculateTimeDiffSecond(DateTime.parse(state.patient?.cgmStartTime ?? ''), DateTime.now());
        if(diffSecond < EaglenosCgmConstant.TREATMENT_PERIOD) {
          if (eaglenosBluetoothName.isEmpty && eaglenosAddress.isEmpty) {
            state.sensorState = '探头已失效';
          } else {
            state.sensorState = dayDifference == 0 ? '佩戴1天' : '佩戴${(dayDifference > 15 ? 15 : dayDifference).ceil()}天';
          }
        } else {
          state.sensorState = '佩戴结束';
          _disConnectEaglenos();
        }
      } else {
        if(dayDifference >= 0 && dayDifference < 14) {
          if(dayDifference == 0) {
            state.sensorState = '佩戴1天';
          } else {
            state.sensorState = '佩戴${dayDifference.ceil()}天';
          }
        } else {
          state.sensorState = '佩戴结束';
          if(state.sensorType == SensorType.LIBRE2_TYPE) {
            _disConnectLibre2();
          }
        }
      }

      if((state.patient?.cgmStartTime??'').isEmpty) {
        state.measureTime = '初始化中，请等待初始化完成';
        state.measureColor = COLOR_FCBF2C;
        update();
      } else {
        final dateCurrent = DateTime.now();
        final time = dateCurrent.millisecondsSinceEpoch - MyDateUtil.getMillisecondsTime(state.patient?.cgmStartTime ?? '');
        const totalTime = 60 * 60 * 1000;
        if (time > 0 && time <= totalTime) {
          await LocalStorage.save(LocalStorageKey.TIMER_FINISH_SCAN, 'not_scan');
          final remainingSeconds = ((totalTime - time) / 1000).ceil();
          final minuteStart = (remainingSeconds / 60).toInt();
          final noticeStr = state.sensorType == SensorType.EAGLENOS_TYPE ? '可查看数据' : '可扫描数据';

          state.measureTime = minuteStart == 0 ? '初始化中，$remainingSeconds秒后$noticeStr' : '初始化中，$minuteStart分钟后$noticeStr';
          state.measureColor = COLOR_FCBF2C;
          update();
          GlobalTimer().startTimer(totalSeconds: remainingSeconds, action: (lastSeconds) {
                state.iconClockVisible = true;
                state.iconClockImage = ImageConfig.icon_clock;
                final minute = (lastSeconds / 60).toInt();
                state.measureTime = minute == 0 ? '初始化中，$lastSeconds秒后$noticeStr' : '初始化中，$minute分钟后$noticeStr';
                state.measureColor = COLOR_FCBF2C;
                update();
              },
              onFinish: () async {
                state.iconClockVisible = true;
                state.iconClockImage = ImageConfig.icon_timer_finish;
                if (state.sensorType == SensorType.EAGLENOS_TYPE) {
                  final eaglenosBluetoothName = await LocalStorage.get(LocalStorageKey.EAGLENOS_BLE_NAME) ?? '';
                  final eaglenosAddress = await LocalStorage.get(LocalStorageKey.EAGLENOS_MAC_ADDRESS) ?? '';
                  state.measureTime = (eaglenosBluetoothName.isEmpty && eaglenosAddress.isEmpty) ? '' : '初始化完成，等待接收数据';
                } else {
                  state.measureTime = '初始化完成，贴近CGM探头获取数据';
                }
                state.measureColor = COLOR_666666;
                update();
              });
        } else {
          GlobalTimer().stopTimer();
        }
      }
    } else if (state.patient?.cgmStudyStatus == 2) {
      state.sensorState = '佩戴结束';
      GlobalTimer().stopTimer();
      if(state.sensorType == SensorType.LIBRE2_TYPE) {
        _disConnectLibre2();
      } else if(state.sensorType == SensorType.EAGLENOS_TYPE) {
        _disConnectEaglenos();
      }
    } else {
      state.sensorState = '';
      GlobalTimer().stopTimer();
    }
  }

  //计算TIR
  _calculateInRange() async{
    // List<CgmDataData> tirCgmDataList = await  DBUtil().getTirCgmDataList(state.cgmSN ?? '', HesiConstants.COMPLEMENT_CGM);
    if (state.mCgmDataList.isNotEmpty) {
      int lowNum = 0;
      int highNum = 0;
      int totalNum = 0;
      for (var data in state.mCgmDataList) {
        if (data.value < 2.2 || data.value > 27.8) {
          continue;
        }

        if (data.value < HesiConstants.GLUCOSE_VALUE_MIN) {
          lowNum++;
        } else if (data.value > HesiConstants.GLUCOSE_VALUE_MAX) {
          highNum++;
        }
        totalNum++;
      }
      int normalNum = totalNum - lowNum - highNum;
      List<int> arr = [lowNum, highNum, normalNum];
      double lowPercent = HesiMathUtils.percentValue(arr, 0, 1);
      double highPercent = HesiMathUtils.percentValue(arr, 1, 1);
      double normalPercent = HesiMathUtils.percentValue(arr, 2, 1);
      LogUtil().logE(tag: TAG, msg: 'totalNum = $totalNum, normalNum = $normalNum, lowNum = $lowNum, highNum = $highNum，lowPercent = $lowPercent, highPercent = $highPercent, normalPercent = $normalPercent');
      state.inRange = '$normalPercent';
    } else {
      state.inRange = '--';
    }
  }

  //计算平均值
  _calculateAverage() {
    if (state.mCgmDataList.isNotEmpty) {
      double sum = 0;
      for (var cgmData in state.mCgmDataList) {
        sum += cgmData.value;
      }
      double average = double.parse((sum / state.mCgmDataList.length).toStringAsFixed(1));

      double min;
      double max;
      if(state.sensorType == SensorType.EAGLENOS_TYPE) {
        min = EaglenosCgmConstant.GLU_VALUE_LOWER_LIMIT;
        max = EaglenosCgmConstant.GLU_VALUE_UPPER_LIMIT;
      } else {
        min = LibreHConstant.LO_VALUE;
        max = LibreHConstant.HI_VALUE;
      }

      if(average < min) {
        state.glucoseAverage = LibreHConstant.LO;
      } else if(average > max) {
        state.glucoseAverage = LibreHConstant.HI;
      } else {
        state.glucoseAverage = (sum / state.mCgmDataList.length).toStringAsFixed(1);
      }
    } else {
      state.glucoseAverage = '--';
    }
  }

  //显示实时值
  _calculateRealGlucose() async {
    if (state.patient != null) {
      if(state.patient?.cgmStudyStatus == 1) {
        if(state.sensorType == SensorType.EAGLENOS_TYPE) {
          if(state.mCgmDataList.isNotEmpty) {
            state.mRealTimeData = state.mCgmDataList.first;
          } else {
            state.mRealTimeData = null;
          }
        } else {
          state.mRealTimeData = await DBUtil().getRealtimeData(state.patient?.cgmSn ?? '');
        }
        if (state.mRealTimeData != null) {
          //实时血糖测量时间在24小时内，显示实时血糖值
          if (MyDateUtil.isMeasureTimeWithin24Hours(state.mRealTimeData!.measureTime)) {
            state.iconClockVisible = false;
            if(state.mRealTimeData!.value < LibreHConstant.LO_VALUE) {
              state.realGlucose = LibreHConstant.LO;
            } else if(state.mRealTimeData!.value > LibreHConstant.HI_VALUE) {
              state.realGlucose = LibreHConstant.HI;
            } else {
              state.realGlucose = state.mRealTimeData!.value.toStringAsFixed(1);
            }
            state.measureTime = MyDateUtil.formatyMdHm(state.mRealTimeData!.measureTime);
            state.measureColor = COLOR_666666;
          } else {
            LogUtil().logE(tag: TAG, msg: '实时值超过24小时, measureTime: ${state.mRealTimeData!.measureTime}');
            //显示历史数据第一条
            _realShowHistoryGlucose();
          }
        } else {
          LogUtil().logE(tag: TAG, msg: 'realCgmData = null');
          //显示历史数据第一条
          _realShowHistoryGlucose();
        }
      } else if(state.patient?.cgmStudyStatus == 2) {
        LogUtil().logE(tag: TAG, msg: 'realCgmData cgmStudyStatus = ${state.patient?.cgmStudyStatus}');
        _realShowHistoryGlucose();
      } else {
        state.cgmSN = '';
        state.realGlucose = '--';
        state.measureTime = '';
        state.measureColor = COLOR_666666;
        state.iconClockVisible = false;
        state.inRange = '--';
        state.glucoseAverage = '--';
      }
    }
  }

  //显示历史数据第一条
  _realShowHistoryGlucose() async{
    if (state.mCgmDataList.isEmpty) {
      state.realGlucose = '--';
      state.measureColor = COLOR_666666;
      if(state.sensorType == SensorType.EAGLENOS_TYPE) {
        final dateCurrent = DateTime.now();
        final time = dateCurrent.millisecondsSinceEpoch - MyDateUtil.getMillisecondsTime(state.patient?.cgmStartTime ?? '');
        const totalTime = 60 * 60 * 1000;
        if (time <= 0 || time > totalTime) {
          state.iconClockVisible = false;
          state.measureTime = '';
        }
      } else {
        // Libre2 / LibreH：无历史数据时的提示
        if(state.patient?.cgmStudyStatus == 1) {
          final dayDifference = MyDateUtil.getDaysFromCurrent(state.patient?.cgmStartTime ?? '');
          // 佩戴超过一天后不再显示「初始化完成」和时钟图标
          if (dayDifference > 1) {
            state.iconClockVisible = false;
            state.measureTime = '暂无数据，贴近CGM探头获取数据';
          } else {
            state.iconClockVisible = true;
            //初始化完成后，是否扫描
            String? timerFinishScan = await LocalStorage.get(LocalStorageKey.TIMER_FINISH_SCAN);
            if(timerFinishScan == 'scan') {
              state.measureTime = '初始化完成，暂无血糖数据';
            } else {
              state.measureTime = '初始化完成，贴近CGM探头获取数据';
            }
          }
        } else {
          state.iconClockVisible = false;
          state.measureTime = '';
        }
      }
    } else {
      state.iconClockVisible = false;
      if(state.mCgmDataList[0].value < LibreHConstant.LO_VALUE) {
        state.realGlucose = LibreHConstant.LO;
      } else if(state.mCgmDataList[0].value > LibreHConstant.HI_VALUE) {
        state.realGlucose = LibreHConstant.HI;
      } else {
        state.realGlucose = state.mCgmDataList[0].value.toStringAsFixed(1);
      }
      state.mRealTimeData = state.mCgmDataList[0];
      state.measureTime = MyDateUtil.formatyMdHm(state.mCgmDataList[0].measureTime);
      state.measureColor = COLOR_666666;
    }
  }

  /// SENSOR_STATUS 事件入口：
  /// - Android + Libre2/LibreH、iOS + LibreH：保持原逻辑，直接走 _nFcStatus
  /// - 仅 iOS + Libre2 + status==0：走 _onSensorStatus 做状态解析兼容
  Future<void> _handleSensorStatusEvent(sensorInfo) async {
    AlgorithmResultsData? info;
    Map<String, dynamic>? rawNfcData;
    if (sensorInfo is Map) {
      final dynamic result = sensorInfo['result'];
      if (result is AlgorithmResultsData) {
        info = result;
      }
      final dynamic raw = sensorInfo['rawNfcData'];
      if (raw is Map) {
        rawNfcData = Map<String, dynamic>.from(raw);
      }
    } else if (sensorInfo is AlgorithmResultsData) {
      info = sensorInfo;
    }

    if (info == null) {
      _handleFailure('获取数据异常');
      closeSensor();
      return;
    }

    final int sensorType = info.sensorType ?? 0;
    if (_isNfcLibreSensor(sensorType) && !await LoginUtils.isLogin()) {
      LoginPromptUtils.showNfcBindLoginRequired();
      closeSensor();
      return;
    }

    // 仅兼容 LibreH / Libre2 的 NFC 探头，其他类型直接提示不兼容并结束本次扫描。
    // 注意：sensorType=0 代表未知/异常场景，仍按原有“获取数据异常”链路处理。
    if (sensorType == -1) {
      _handleFailure('传感器不兼容, 此传感器不能与本版本应用程序一起使用');
      closeSensor();
      return;
    }

    if (Platform.isIOS && info.sensorType == SensorType.LIBRE2_TYPE && info.status == 0) {
      await _onSensorStatus(info, rawNfcData);
      return;
    }
    await _nFcStatus(info);
  }

  /// 仅 iOS Libre2 入口：拦截 status==0（加密数据无法确定状态），通过多轮 MQTT 解密拿到
  /// 真实状态码（1-6），然后统一走 _nFcStatus 路由。
  Future<void> _onSensorStatus(AlgorithmResultsData info, Map<String, dynamic>? rawNfcData) async {
    if (!await NetUtils.isNetWorkConnected()) {
      _handleFailure('网络未连接，请检查网络后重试');
      closeSensor(isError: true, errorMessage: '网络未连接，请检查网络后重试');
      return;
    }
    if (rawNfcData == null) {
      _handleFailure('获取数据异常');
      closeSensor();
      return;
    }
    _vibration();
    final resolvedInfo = await _resolveLibre2IosState(rawNfcData, info);
    if (resolvedInfo == null) return;
    await _nFcStatus(resolvedInfo);
  }

  Future _nFcStatus(sensorInfo) async {
    AlgorithmResultsData? info = sensorInfo;
    if(Platform.isAndroid){
      _showProgress('正在获取数据...');
    }
    //当前绑定设备是Libre2,并且SN与扫描的SN不同, 需要先断开Libre2连接, 清除设备信息
    if(state.sensorType == SensorType.LIBRE2_TYPE && state.cgmSN != info?.serialNumber) {
      if(Platform.isAndroid) {
        await _disConnectLibre2();
      }
    }

    _nfcBindingInProgress = true;
    _applySensorTypeFromNfc(info?.sensorType);
    LogUtil().logE(tag: TAG, msg: 'nfc 状态码 : ${info?.status}, info=====$info');
    if (info?.status == 1) //未启动，去执行激活
    {
      await activeSensor(info?.serialNumber);
    } else if (info?.status == 2 || info?.status == 3) //启动中或运行中
    {
      LogUtil().logE(
        tag: TAG,
        msg: (info?.sensorType == SensorType.LIBRE2_TYPE && _libre2IsWarmupPeriod(info))
            ? '初始化中: $info'
            : (info?.status == 2 ? '初始化中: $info' : '运行中: $info'),
      );
      final String startTime = _libre2StartTimeString(info);
      if(info?.sensorType == SensorType.LIBRE2_TYPE) {
        // status=2 或运行分钟<=60（预热期）均走初始化绑定；预热期可能尚无血糖值
        if (_libre2IsWarmupPeriod(info)) {
          state.cgmSN = info?.serialNumber;
          // 预热期探头蓝牙模块不会启动，无需 enableStreaming / 权限 / connect
          await _completeLibre2WarmupScan(info);
          closeSensor();
        } else {
          final preloaded = _libre2HasGlucoseData(info) ? info : null;
          await _readGlucose(info, preloadedGlucose: preloaded);
        }
      } else {
        if ((info?.sensorTime ?? 0) <= 60) {
          _playSound(2);
          _dismissProgress();
          CgmInfoEntity cgmInfo = CgmInfoEntity();
          cgmInfo.mSensorSN = info?.serialNumber;
          cgmInfo.mState = info?.status;
          cgmInfo.mStartTime = startTime;
          cgmInfo.mSensorRunTime = info?.sensorTime;
          //匹配患者
          await queryBindPatient(cgmInfo, 0);
          //绑定CGM设备
          await _bindCGMDevice(state.cgmSN ?? '',startTime);
          closeSensor();
        } else {
          await _readGlucose(info);
        }
      }
    } else if (info?.status == 5) {  //已结束
      LogUtil().logE(tag: TAG, msg: '已结束: $info');
      if(info?.sensorType == SensorType.LIBRE2_TYPE) {
        if(Platform.isAndroid) {
          _dismissProgress();
        }
        if(state.cgmSN == info?.serialNumber) { // 扫描设备与当前已绑定SN号相同
          HSPatientModelData? patient = await DBUtil().getSinglePatient();
          if (patient != null) {
            HSPatientModelCompanion companion = patient.copyWith(cgmStudyStatus: 2).toCompanion(false);
            await DBUtil().insertPatientData(companion);
            state.patient = await DBUtil().getPatient(state.cgmSN ?? '');
            await LocalStorage.save(LocalStorageKey.TIMER_FINISH_SCAN, 'scan');
          }
        }
        _handleFailure('探头已失效，请更换');
        closeSensor(isError: true, errorMessage: '探头已失效，请更换');
      } else {
        await _readGlucose(info);
      }
    } else if (info?.status == 4) {  //探头已失效
      _handleFailure('探头已失效，请更换');
      closeSensor(isError: true, errorMessage: '探头已失效，请更换');
    } else if (info?.status == 6) {  //探头异常
      _handleFailure('探头异常，获取数据失败');
      closeSensor();
    } else if (info?.status == SensorType.APP_ERROR_CURRENT_INVALID) {
      if (info?.sensorType == SensorType.LIBRE2_TYPE && _libre2IsWarmupPeriod(info)) {
        await _completeLibre2WarmupScan(info);
        closeSensor();
      } else {
        _handleFailure('探头异常，请稍后重试');
        closeSensor();
      }
    } else if(info?.status ==7 || info?.status == 8) {
      _handleFailure('手机与探头接触时间太短，请保持足够接触时间');
    } else {
      _handleFailure('获取数据异常');
    }
    refreshView();
  }

  //激活传感器
  /// {"status":"Success","message":"激活成功","data":{"activeResult":1}}
  Future activeSensor(String? serialNumber) async {
    String result = await NfcChannel().activateSensor(state.sensorType);
    Map responseData = json.decode(result);
    if(responseData['status'] == 'Success') {
      Map data = json.decode(responseData['data']);

      // iOS Libre2: 需要远程激活（后端生成指令 → 回传 iOS 执行）
      if (Platform.isIOS && data['needRemoteActivation'] == true) {
        await _activateLibre2ViaRemote(data, serialNumber);
        return;
      }

      int active = data['activeResult'];
      if (active > 0) {
        LogUtil().logE(tag: TAG, msg: '启动成功: $data');
        if(state.sensorType == SensorType.LIBRE2_TYPE) { //Libre2激活成功, 保存激活信息
          _processLibre2Active(serialNumber);
        } else {
          _processLibreHActive();
        }
      } else {
        _handleFailure('启动探头失败，请重试');
      }
    } else {
      _handleFailure('启动探头失败，请重试');
    }
  }

  /// iOS Libre2 多轮激活（MQTT + NFC 交互路径）
  ///
  /// 对齐 Android `Gen2.inactivate(nfc, uid)`：
  ///   0. MQTT abbottinit → 确保 so_pre_dev 上的 .so 算法库已初始化
  ///      （Android 本地激活未显式调用，因 System.loadLibrary 已在同进程加载 .so；
  ///       但 so_pre_dev 作为独立服务进程，需显式确保初始化）
  ///   1. iOS NFC scanner1 {02,A1,uid[6],22} + scanner2 {02,A1,uid[6],20}
  ///      → 对应 Gen2.scanner(nfc, uid, 27, outAr) 内 scanner1+scanner2
  ///   2. MQTT v1v2addCommand(activate, 27, numb, uid, payload)
  ///      → 对应 Gen2.v1v2addCommand(27, numb, uid, payload, outAr)
  ///      → 返回 sessionId + outAr（NFC 认证指令）
  ///   3. iOS NFC 发送 outAr → 对应 AlgNfcV.nfcTransTimes(nfc, outarv2)
  ///      → 返回 responseData（iOS 无 flag 字节 = Android resp1[1:]）
  ///   4. MQTT v2v1streaming(22321, sessionId, [0,5], responseData)
  ///      → 对应 Gen2.v2v1streaming(resv1, 0, resp1[1:], new byte[5])
  ///   5. MQTT V1 errorP1 → 对应 Gen2.errorP1(resv1)，释放 .so 会话
  Future<void> _activateLibre2ViaRemote(Map data, String? serialNumber) async {
    final mqtt = Libre2MqttService();
    int sessionId = -1;
    final cgmSn = serialNumber ?? state.cgmSN ?? '';

    try {
      final rawNfcData = data['rawNfcData'] as Map?;
      if (rawNfcData == null) {
        _handleFailure('Libre2 激活数据缺失');
        return;
      }
      final uid = rawNfcData['uid']?.toString() ?? '';
      if (uid.isEmpty) {
        _handleFailure('Libre2 uid 缺失');
        return;
      }
      LogUtil().logI(tag: TAG, msg: 'Libre2 多轮激活开始, cgmSn=$cgmSn, uid=$uid');

      // Step 0: abbottinit — 确保 so_pre_dev .so 算法库已初始化
      // Android 本地激活依赖 System.loadLibrary("g") 自动完成；
      // so_pre_dev 作为独立进程，需显式调用以确保 Natives.V1/V2 可用
      final initResult = await mqtt.sendNfcMethod(
        cgmSn: cgmSn, methodName: 'abbottinit', data: [],
      );
      if (initResult == null || initResult.isEmpty || initResult[0] != 'true') {
        // 对应 sendExceptionResult: MQTT 基础设施异常
        LogUtil().logE(tag: TAG, msg: 'abbottinit 失败: $initResult');
        closeSensor();
        _handleFailure('获取数据异常，请稍后重试');
        return;
      }

      // Step 1: iOS NFC scanner1 + scanner2 — 对应 Gen2.scanner(nfc, uid, 27, outAr)
      final scannerStr = await NfcChannel().nfcScannerPhase();
      final scannerResp = json.decode(scannerStr) as Map;
      if (scannerResp['status'] != 'Success') {
        // 对应 sendCGMError: NFC 通信失败（iOS dealWithErrorMsg 已关闭 NFC 会话）
        LogUtil().logE(tag: TAG, msg: 'NFC scanner 失败: ${scannerResp['message']}');
        _handleFailure('扫描数据失败，请稍后重试');
        return;
      }
      final scannerData = json.decode(scannerResp['data']) as Map;
      final numb = scannerData['numb'] as int;
      final payload = scannerData['payload'] as String;

      // Step 2: MQTT v1v2addCommand — 对应 Gen2.v1v2addCommand(27, numb, uid, payload, outAr)
      final v1v2Result = await mqtt.sendNfcMethod(
        cgmSn: cgmSn,
        methodName: 'v1v2addCommand',
        data: ['activate', '27', '$numb', uid, payload],
      );
      if (v1v2Result == null || v1v2Result.length < 3) {
        // 对应 sendExceptionResult: MQTT 通信或 so_pre_dev 处理失败
        LogUtil().logE(tag: TAG, msg: 'v1v2addCommand 失败: $v1v2Result');
        closeSensor();
        _handleFailure('获取激活指令失败，请重试');
        return;
      }
      sessionId = int.tryParse(v1v2Result[1]) ?? -1;
      final outArHex = v1v2Result[2];
      if (sessionId < 0) {
        LogUtil().logE(tag: TAG, msg: 'v1v2addCommand 返回 sessionId < 0');
        closeSensor();
        _handleFailure('启动探头失败，请重试');
        return;
      }

      // Step 3: iOS NFC 发送 outAr — 对应 AlgNfcV.nfcTransTimes(nfc, outarv2)
      final authStr = await NfcChannel().nfcAuthCommand(outArHex);
      final authResp = json.decode(authStr) as Map;
      if (authResp['status'] != 'Success') {
        // 对应 sendCGMError: NFC 认证通信失败
        LogUtil().logE(tag: TAG, msg: 'NFC auth 失败: ${authResp['message']}');
        mqtt.v1EndSession(cgmSn: cgmSn, sessionId: sessionId);
        _handleFailure('NFC认证失败，请重试');
        return;
      }
      final authData = json.decode(authResp['data']) as Map;
      final responseDataHex = authData['responseData'] as String;

      // Step 4: MQTT v2v1streaming — 对应 Gen2.v2v1streaming(resv1, 0, resp1[1:], new byte[5])
      // p3 = [i2=0, bArr2.length=5]; responseData = iOS 返回 (无 flag 字节 = Android resp1[1:])
      final p3Hex = _bytesToHex([0, 5]);
      final streamResult = await mqtt.sendNfcMethod(
        cgmSn: cgmSn,
        methodName: 'v2v1streaming',
        data: ['22321', '$sessionId', p3Hex, responseDataHex],
        timeout: const Duration(seconds: 8),
      );

      // Step 5: 结束会话 — 对应 Gen2.errorP1(resv1)
      mqtt.v1EndSession(cgmSn: cgmSn, sessionId: sessionId);

      if (streamResult != null && streamResult.isNotEmpty) {
        final resultLen = int.tryParse(streamResult[0]) ?? -1;
        if (resultLen > 0) {
          LogUtil().logI(tag: TAG, msg: 'Libre2 激活成功');
          await _processLibre2Active(serialNumber);
          return;
        }
      }

      // 对应 resultCGMError: v2v1streaming 返回无效结果
      LogUtil().logE(tag: TAG, msg: 'v2v1streaming 结果无效: $streamResult');
      closeSensor();
      _handleFailure('启动探头失败，请重试');
    } catch (e) {
      // 对应 sendExceptionResult: 未预期的 Dart 异常
      LogUtil().logE(tag: TAG, msg: 'Libre2 激活异常: $e');
      if (sessionId > 0) {
        mqtt.v1EndSession(cgmSn: cgmSn, sessionId: sessionId);
      }
      closeSensor();
      _handleFailure('启动探头失败，请重试');
    }
  }

  //处理Libre2激活结果
  Future<void> _processLibre2Active(String? serialNumber) async {
    DateTime dateTime = DateTime.now();
    AlgorithmResultsData? info = await readSensorInfo();
    // 激活期探头蓝牙模块不会启动，无需 enableStreaming / 权限 / connect
    _playSound(2);
    _dismissProgress();
    // 仅 Android 使用校准扩展字段
    if (Platform.isAndroid) {
      await LocalStorage.save(LocalStorageKey.NFC_CALIBRATION, json.encode(info?.calibration));
    }
    CgmInfoEntity cgmInfo = CgmInfoEntity();
    cgmInfo.mSensorSN = serialNumber;
    cgmInfo.mState = info?.status;
    cgmInfo.mStartTime = MyDateUtil.formatyDateMdHmss(dateTime);
    cgmInfo.mSensorRunTime = 0;
    state.cgmSN = serialNumber;
    //匹配患者
    await queryBindPatient(cgmInfo, 0);
    //绑定CGM设备
    if (Platform.isAndroid) {
      final String calibration = await LocalStorage.get(LocalStorageKey.NFC_CALIBRATION) ?? '';
      await _bindCGMDevice(
        state.cgmSN ?? '',
        MyDateUtil.formatyDateMdHmss(dateTime),
        calibration: calibration,
      );
    } else {
      await _bindCGMDevice(state.cgmSN ?? '', MyDateUtil.formatyDateMdHmss(dateTime));
    }
    closeSensor(showSuccess: Platform.isIOS && state.sensorType == SensorType.LIBRE2_TYPE);
    refreshView();
  }

  //处理LibreH激活结果
  Future<void> _processLibreHActive() async {
    //激活成功后再次读取一次信息获取启动时间
    AlgorithmResultsData? info = await readSensorInfo();
    if (info?.status == SensorType.APP_ERROR_CURRENT_INVALID) {
      _handleFailure('探头异常，请稍后重试');
      return;
    }
    if ((info?.status ?? 0) >= 7) {
      _handleFailure('手机与探头接触时间太短，请保持足够接触时间');
      return;
    }

    if((info?.status?? 0) == 2 || (info?.status ?? 0) == 3) {
      //播放提示音
      _playSound(2);
      _dismissProgress();
      LogUtil().logE(tag: TAG, msg: '启动成功: $info');
      CgmInfoEntity cgmInfo = CgmInfoEntity();
      cgmInfo.mSensorSN = info?.serialNumber;
      cgmInfo.mState = info?.status;
      DateTime dateTime = DateTime.fromMillisecondsSinceEpoch((info?.startTime ?? 0) * 1000);
      cgmInfo.mStartTime = MyDateUtil.formatyDateMdHmss(dateTime);
      cgmInfo.mSensorRunTime = info?.sensorTime;
      state.cgmSN = info?.serialNumber;
      //匹配患者
      await queryBindPatient(cgmInfo, 0);
      //绑定CGM设备
      await _bindCGMDevice(state.cgmSN ?? '',MyDateUtil.formatyDateMdHmss(dateTime));
      closeSensor();
    } else {
      _handleFailure('启动探头失败，请重试');
    }
  }

  //显示激活失败弹窗
  void _handleFailure(String message) {
    _nfcBindingInProgress = false;
    _syncSensorTypeFromPatient(force: true);
    _dismissProgress();
    _playSound(3);
    _showResult(message);
  }

  //读取血糖数据
  Future _readGlucose(AlgorithmResultsData? info, {AlgorithmResultsData? preloadedGlucose}) async {
    final int nfcSensorType = info?.sensorType ?? state.sensorType;
    _applySensorTypeFromNfc(nfcSensorType);

    if (Platform.isIOS && nfcSensorType == SensorType.LIBRE2_TYPE) {
      if (!await NetUtils.isNetWorkConnected()) {
        _handleFailure('网络未连接，请检查网络后重试');
        closeSensor(isError: true, errorMessage: '网络未连接，请检查网络后重试');
        return;
      }
    }

    HSPatientModelData? matchedPatient = await DBUtil().getPatient(info?.serialNumber ?? '');
    int offset;
    if (matchedPatient == null) {
      offset = 60;
    } else {
      LogUtil().logE(tag: TAG, msg: '${info?.serialNumber} already bind ${matchedPatient.cgmSn}');

      int lastDataOffset = await DBUtil().getLastCgmDataTimeOffset(info?.serialNumber ?? '');
      offset = min(lastDataOffset, matchedPatient.cgmDataOffset);
      offset = max(offset - 120, 60);
    }

    LogUtil().logE(tag: TAG, msg: '读取血糖数据：offsetTime = $offset');

    AlgorithmResultsData? glucoseInfo = preloadedGlucose;
    if (glucoseInfo == null) {
      glucoseInfo = await readSensorGlucose(offset, 0);
    } else {
      LogUtil().logI(tag: TAG, msg: 'Libre2 WORKING 单流程已含血糖，跳过二次鉴权');
    }

    LogUtil().logE(tag: TAG, msg: '血糖数据：historicGlucose length = ${glucoseInfo?.historicGlucose?.length}, realGlucose = ${glucoseInfo?.realTimeGlucose}');
    if (glucoseInfo?.status == SensorType.APP_ERROR_CURRENT_INVALID) {
      if (_libre2IsWarmupPeriod(glucoseInfo) || _libre2IsWarmupPeriod(info)) {
        LogUtil().logI(
          tag: TAG,
          msg: 'Libre2 预热期 APP_ERROR_CURRENT_INVALID 纠正为初始化绑定, '
              'sensorTime=${glucoseInfo?.sensorTime ?? info?.sensorTime}',
        );
        await _completeLibre2WarmupScan(glucoseInfo ?? info);
        closeSensor();
        return;
      }
      _handleFailure('探头异常，请稍后重试');
      closeSensor();
      return;
    } else if ((glucoseInfo?.status ?? 0) >= 7) {
      _handleFailure('手机与探头接触时间太短，请保持足够接触时间');
      closeSensor();
      return;
    } else if ((glucoseInfo?.status ?? 0) == 4) {  //探头已失效
      _handleFailure('探头已失效，请更换');
      closeSensor(isError: true, errorMessage: '探头已失效，请更换');
      return;
    }
    final bool isLibreNfcSensor = _isLibreNfcSensorType(nfcSensorType);
    final String cgmSn = glucoseInfo?.serialNumber ?? info?.serialNumber ?? '';
    if (isLibreNfcSensor && cgmSn.isNotEmpty) {
      await _loadRealtimeGlucoseAbnormalState(cgmSn);
    }
    final realTimeGlucose = glucoseInfo?.realTimeGlucose;
    final double realtimeGlucoseValue = realTimeGlucose?.value ?? 0;
    if (isLibreNfcSensor && realtimeGlucoseValue <= 0 &&
        (glucoseInfo?.status == 3 ||
            glucoseInfo?.status == SensorType.APP_ERROR_CURRENT_INVALID)) {
      if (nfcSensorType == SensorType.LIBRE2_TYPE) {
        if (_libre2IsWarmupPeriod(glucoseInfo) || _libre2IsWarmupPeriod(info)) {
          LogUtil().logI(
            tag: TAG,
            msg: 'Libre2 预热期暂无血糖值, sensorTime=${glucoseInfo?.sensorTime ?? info?.sensorTime}, 走初始化绑定',
          );
          await _completeLibre2WarmupScan(glucoseInfo ?? info);
          closeSensor();
          return;
        }
        _handleFailure('探头异常，请稍后重试');
        closeSensor();
        return;
      }
      await _handleRealtimeGlucoseAbnormal(cgmSn);
      return;
    }
    if (isLibreNfcSensor && realtimeGlucoseValue > 0 && cgmSn.isNotEmpty) {
      await _resetRealtimeGlucoseAbnormalState(cgmSn);
    }
    state.cgmSN = glucoseInfo?.serialNumber;

    String startTime;
    if (nfcSensorType == SensorType.LIBRE2_TYPE) {
      if ((state.patient?.cgmStartTime ?? '').isNotEmpty) {
        if (state.patient?.cgmSn == state.cgmSN) {
          startTime = state.patient?.cgmStartTime ?? '';
        } else {
          startTime = _formatLibre2GlucoseStartTime(glucoseInfo?.sensorTime ?? 0);
        }
      } else {
        startTime = _formatLibre2GlucoseStartTime(glucoseInfo?.sensorTime ?? 0);
      }
      glucoseInfo?.startTime = MyDateUtil.getMillisecondsTime(startTime) ~/1000;
    } else {
      startTime = _formatGlucoseStartTime(glucoseInfo?.startTime ?? 0);
    }

    if(Platform.isAndroid && glucoseInfo?.calibration != null) {
      //保存校准信息
      await LocalStorage.save(LocalStorageKey.NFC_CALIBRATION, json.encode(glucoseInfo?.calibration));
    }

    List<CgmDataCompanion> cgmDataList = [];
    List<AlgorithmResultsDataHistoricGlucose>? values = await _getValidData(glucoseInfo?.historicGlucose);
    final int libre2WritePatientId = nfcSensorType == SensorType.LIBRE2_TYPE
        ? await _resolveWritePatientId()
        : -1;
    if (values != null && values.isNotEmpty) {

      LogUtil().logE(tag: TAG, msg: '有效的血糖数据 length = ${values.length}');

      for (int i = 0; i < values.length; i++) {
        if (values.length == 1 && values[i].id == offset) {
          continue;
        }

        //不是正常佩戴完整情况下结束的，最后一条数据值失真，丢弃
        if (i == values.length - 1 &&
            glucoseInfo?.realTimeGlucose != null &&
            glucoseInfo?.realTimeGlucose?.id == 20160 &&
            glucoseInfo?.realTimeGlucose?.value == 0) {
          break;
        }

        if((values[i].id ?? 0) <= 60) {
          continue;
        }

        //LibreH 数据id从75开始, 需要减去15
        int deviation = 15;
        if (nfcSensorType == SensorType.LIBRE2_TYPE) {
          deviation = 0;
        }

        int dataType = 1;
        //数据序号
        int index = (((values[i].id ?? 0) - deviation) / 5 - 1).toInt();
        //对于测量值为0的特殊处理
        if (values[i].value == 0) {
          //如果不是当次读取的最后一条，则根据前后一条的值产生一个随机数作为当前值，否则直接取
          double prevNotZero = await _getPrevNotZero(values, i) ?? 0;
          double nextNotZero = await _getNextNotZero(values, i) ?? 0;
          values[i].value = randomIntValue(prevNotZero,nextNotZero);
          dataType = 2;
        }
        double valueInt = double.parse((values[i].value ?? 0).toStringAsFixed(1));

        DateTime measureDateTime;
        String measureTime;
        String equipmentType;
        if (nfcSensorType == SensorType.LIBRE2_TYPE) {
          measureDateTime = DateTime.fromMillisecondsSinceEpoch(((glucoseInfo?.startTime ?? 0) + ((values[i].id ?? 0) - deviation) * 60) * 1000);
          //测量时间使用NFC返回的测量时间, 不再计算
          measureTime = MyDateUtil.normalizeMeasureTimeToMinute(
            values[i].measureTime ??
                MyDateUtil.measureTimeToMinute(measureDateTime),
          );
          equipmentType = EquipmentType.EQUIPMENT_LIBRE2;
          LogUtil().logE(tag: TAG, msg: 'NFC收到的数据 ${values[i]}');
        } else {
          measureDateTime = DateTime.fromMillisecondsSinceEpoch(((glucoseInfo?.startTime ?? 0) + ((values[i].id ?? 0) - deviation) * 60) * 1000);
          measureTime = MyDateUtil.formatyDateMdHmss(measureDateTime);
          equipmentType = EquipmentType.EQUIPMENT_LIBREH;
        }
        CgmDataCompanion dataCompanion = CgmDataCompanion.insert(
            patientId: nfcSensorType == SensorType.LIBRE2_TYPE
                ? libre2WritePatientId
                : -1,
            index: index,
            value: valueInt,
            measureTime: measureTime,
            startTime: drift.Value(startTime),
            dataType: dataType,
            cgmSN: glucoseInfo?.serialNumber ?? '',
            manufactor: equipmentType,
            needUpload: drift.Value(true));
        cgmDataList.add(dataCompanion);
      }
      //补全CGM测量值
      await _complementCgmData(
        cgmDataList,
        startTime,
        patientId: libre2WritePatientId,
        sensorType: nfcSensorType,
      );
    }

    int lastDataOffset = offset;
    if (cgmDataList.isNotEmpty) {
      lastDataOffset =
          (cgmDataList[cgmDataList.length - 1].index.value + 1) * 5;
    }

    //运行中，实时值加入列表中
    if (glucoseInfo?.status == 3 &&
        glucoseInfo?.realTimeGlucose != null &&
        glucoseInfo?.realTimeGlucose?.value != 0) {
      double valueInt = double.parse((glucoseInfo?.realTimeGlucose?.value ?? 0).toStringAsFixed(1));
      String measureTime = MyDateUtil.measureTimeToMinute(DateTime.now());

      LogUtil().logE(tag: TAG, msg: 'realTimeGlu = ${glucoseInfo?.realTimeGlucose}');

      state.mRealTimeData = await DBUtil().getRealtimeData(state.cgmSN ?? '');
      CgmDataCompanion realCgmDataCompanion;
      String equipmentType;
      if (nfcSensorType == SensorType.LIBRE2_TYPE) {
        equipmentType = EquipmentType.EQUIPMENT_LIBRE2;
      } else {
        equipmentType = EquipmentType.EQUIPMENT_LIBREH;
      }
      if (state.mRealTimeData == null) {
        realCgmDataCompanion = CgmDataCompanion.insert(
            patientId: nfcSensorType == SensorType.LIBRE2_TYPE
                ? libre2WritePatientId
                : -1,
            index: HesiConstants.LIBRE2_REALTIME_CGM_INDEX,
            value: valueInt,
            measureTime: measureTime,
            startTime: drift.Value(startTime),
            dataType: 5,
            cgmSN: glucoseInfo?.serialNumber ?? '',
            manufactor: equipmentType,
            needUpload: drift.Value(true));
      } else {
        realCgmDataCompanion = state.mRealTimeData
            !.copyWith(
                index: HesiConstants.LIBRE2_REALTIME_CGM_INDEX,
                measureTime: measureTime,
                startTime: drift.Value(startTime),
                dataType: 5,
                value: valueInt,
                cgmSN: glucoseInfo?.serialNumber ?? '',
                manufactor: equipmentType,
                needUpload: true,
                patientId: nfcSensorType == SensorType.LIBRE2_TYPE
                    ? libre2WritePatientId
                    : state.mRealTimeData!.patientId)
            .toCompanion(false);
      }
      cgmDataList.add(realCgmDataCompanion);
    }
    CgmInfoEntity cgmInfo = CgmInfoEntity();
    cgmInfo.mSensorSN = info?.serialNumber;
    cgmInfo.mState = info?.status;
    cgmInfo.mStartTime = startTime;
    cgmInfo.mSensorRunTime = info?.sensorTime;
    _applySensorTypeFromNfc(nfcSensorType);

    // Libre2 运行期：NFC 启流 → 提示音 → 申请权限 → connect
    Map<String, String>? pendingBleDevice;
    if (Platform.isAndroid && nfcSensorType == SensorType.LIBRE2_TYPE) {
      pendingBleDevice = await _prepareLibre2BleAfterNfcRead(
        serialNumber: glucoseInfo?.serialNumber ?? info?.serialNumber,
      );
    }

    _playSound(2);
    _dismissProgress();
    if (pendingBleDevice != null) {
      unawaited(_checkPermission(pendingBleDevice));
    }
    await queryBindPatient(cgmInfo, lastDataOffset);
    //保存血糖信息
    if (nfcSensorType == SensorType.LIBRE2_TYPE) {
      await DBUtil().insertLibre2CgmDataList(cgmDataList, state.cgmSN ?? '');
    } else {
      await DBUtil().insertCgmDataList(cgmDataList, state.cgmSN ?? '');
    }
    if (nfcSensorType == SensorType.EAGLENOS_TYPE) {
      state.mCgmDataList = await DBUtil().getEaglenosCgmDataList(state.cgmSN ?? '');
    } else {
      state.mCgmDataList = await DBUtil().getCgmDataList(state.cgmSN ?? '', HesiConstants.COMPLEMENT_CGM);
    }
    state.mCgmDataList.sort((cgmData1,cgmData2){
      return cgmData2.measureTime.compareTo(cgmData1.measureTime);
    });
    closeSensor(endNfcBinding: false);
    // 本地绑定完成后先刷新界面；网络同步放到后台，完成后再刷一次
    if (nfcSensorType == SensorType.LIBRE2_TYPE) {
      // 须在触发 _synCgmData 之前置位，否则 uploadDone 事件可能丢。
      _beginNfcScanAiAnalyzeFlow();
      if (Platform.isAndroid) {
        final String macAddress = await LocalStorage.get(LocalStorageKey.LIBRE2_MAC_ADDRESS) ?? '';
        final String nfcLongKey = await LocalStorage.get(LocalStorageKey.LIBRE2_AUTH_KEY) ?? '';
        final String nfcTagId = await LocalStorage.get(LocalStorageKey.NFC_TAG_ID) ?? '';
        final String calibration = await LocalStorage.get(LocalStorageKey.NFC_CALIBRATION) ?? '';
        await _bindCGMDeviceAndSyncData(state.cgmSN ?? '', startTime, cgmMac: macAddress,
            nfcLongKey: nfcLongKey, nfcTagId: nfcTagId, calibration: calibration);
      } else {
        await _bindCGMDeviceAndSyncData(state.cgmSN ?? '', startTime);
      }
      // Libre2 内部已后台触发 _synCgmData，下载成功时会 refreshView
      _nfcBindingInProgress = false;
      await refreshView();
    } else if (nfcSensorType == SensorType.LIBREH_TYPE) {
      _beginNfcScanAiAnalyzeFlow();
      await _bindCGMDevice(state.cgmSN ?? '', startTime);
      _nfcBindingInProgress = false;
      await refreshView();
      unawaited(_syncCgmDataThenRefresh());
    } else {
      await _bindCGMDevice(state.cgmSN ?? '', startTime);
      _nfcBindingInProgress = false;
      await refreshView();
      unawaited(_syncCgmDataThenRefresh());
    }
  }

  /// 后台同步 CGM 网络数据，结束后再刷新一次界面。
  Future<void> _syncCgmDataThenRefresh() async {
    try {
      await _synCgmData();
    } finally {
      await refreshView();
    }
  }

  //实时血糖值异常处理：15分钟内重复扫描仅计一次，累计3次提示更换探头
  Future<void> _handleRealtimeGlucoseAbnormal(String cgmSN) async {
    final DateTime now = DateTime.now();
    bool shouldCount = true;
    if (_lastAbnormalRealtimeGlucoseTime != null) {
      final int diffMinutes = now.difference(_lastAbnormalRealtimeGlucoseTime!).inMinutes;
      shouldCount = diffMinutes >= 15;
    }
    if (shouldCount) {
      _abnormalRealtimeGlucoseCount += 1;
      _lastAbnormalRealtimeGlucoseTime = now;
      await _saveRealtimeGlucoseAbnormalState(cgmSN);
    }
    if (_abnormalRealtimeGlucoseCount >= 3) {
      _handleFailure('探头异常，请更换');
      return;
    }
    _handleFailure('血糖值异常，请间隔15分钟后再次扫描');
  }

  String _abnormalCountKey(String cgmSN) {
    return '${LocalStorageKey.NFC_REALTIME_GLUCOSE_ABNORMAL_COUNT}_$cgmSN';
  }

  String _abnormalTimeKey(String cgmSN) {
    return '${LocalStorageKey.NFC_REALTIME_GLUCOSE_ABNORMAL_TIME}_$cgmSN';
  }

  Future<void> _loadRealtimeGlucoseAbnormalState(String cgmSN) async {
    final String countStr = await LocalStorage.get(_abnormalCountKey(cgmSN)) ?? '0';
    final String timeStr = await LocalStorage.get(_abnormalTimeKey(cgmSN)) ?? '';
    _abnormalRealtimeGlucoseCount = int.tryParse(countStr) ?? 0;
    final int? timeMillis = int.tryParse(timeStr);
    _lastAbnormalRealtimeGlucoseTime = timeMillis == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(timeMillis);
  }

  Future<void> _saveRealtimeGlucoseAbnormalState(String cgmSN) async {
    await LocalStorage.save(_abnormalCountKey(cgmSN),
        _abnormalRealtimeGlucoseCount.toString());
    await LocalStorage.save(_abnormalTimeKey(cgmSN),
        (_lastAbnormalRealtimeGlucoseTime?.millisecondsSinceEpoch ?? 0).toString());
  }

  Future<void> _resetRealtimeGlucoseAbnormalState(String cgmSN) async {
    _abnormalRealtimeGlucoseCount = 0;
    _lastAbnormalRealtimeGlucoseTime = null;
    await _clearRealtimeGlucoseAbnormalHistory(cgmSN);
  }

  Future<void> _clearRealtimeGlucoseAbnormalHistory(String cgmSN) async {
    await LocalStorage.remove(_abnormalCountKey(cgmSN));
    await LocalStorage.remove(_abnormalTimeKey(cgmSN));
  }

  //计算开始时间
  String _formatGlucoseStartTime(int startTimeSeconds) {
    if (startTimeSeconds <= 0) {
      return '';
    }

    final dateTime = DateTime.fromMillisecondsSinceEpoch(startTimeSeconds * 1000);
    return MyDateUtil.formatyDateMdHmss(dateTime);
  }

  /// Libre2 开始时间：对齐 cgm_dev LibreOperator
  /// `startTimeMin = nowMin - runTimeMin`，精度到分，秒恒为 00。
  String _formatLibre2GlucoseStartTime(int runtimeMinutes) {
    if (runtimeMinutes <= 0) {
      return '';
    }
    final int startTimeMin = DateTime.now().millisecondsSinceEpoch ~/ (1000 * 60) - runtimeMinutes;
    final dateTime = DateTime.fromMillisecondsSinceEpoch(startTimeMin * 60 * 1000);
    return MyDateUtil.formatyDateMdHmss(dateTime);
  }

  double randomIntValue(double val1, double val2, {int decimalPlaces = 1}) {
    if (val1 == val2) {
      return val1;
    }
    Random random = Random();
    double min = val1 < val2 ? val1 : val2;
    double max = val1 > val2 ? val1 : val2;
    // 生成随机小数
    double randomValue = random.nextDouble() * (max - min) + min;
    // 保留指定小数位数
    return double.parse(randomValue.toStringAsFixed(decimalPlaces));
  }

  //绑定CGM设备
  Future _bindCGMDevice(String cgmSN,String startTime,{String? deviceName,
    String? cgmMac, String? nfcLongKey, String? nfcTagId, String? calibration}) async {
    HSPatientModelData? patient = await DBUtil().getSinglePatient();
    int patientId = patient?.patientId ?? -1;
    //获取设备信息
    DeviceData? deviceData = await _getDeviceData();
    //获取本地已绑定的CGM设备
    state.mBindDeviceList = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_CGM);
    BindDeviceCompanion companion;
    //已有绑定的设备
    if(state.mBindDeviceList.isNotEmpty) {
      BindDeviceData bindDevice = state.mBindDeviceList[0]; //上一个绑定的设备
      //本地已经绑定了设备,且SN号本次扫描的设备SN不同, 调同步CGM状态接口
      if(bindDevice.deviceSN != cgmSN) {
        if (bindDevice.deviceSN.isNotEmpty) {
          await _clearRealtimeGlucoseAbnormalHistory(bindDevice.deviceSN);
        }
        //清除缓存数据
        await LocalStorage.save(LocalStorageKey.REPORT_IMAGE_KEY, '');
        await LocalStorage.save(LocalStorageKey.CGM_SN_KEY, '');
        await LocalStorage.save(LocalStorageKey.CGM_DATA_COUNT_KEY, '0');
        await LocalStorage.save(LocalStorageKey.CGM_REPORT_TIME_KEY, '');
        //删除设备
        await DBUtil().deleteBindDevice(bindDevice.deviceSN, bindDevice.categoryType);
        if(bindDevice.equipmentType == EquipmentType.EQUIPMENT_EAGLENOS) { //上一个绑定的是晶捷设备, 现在需要释放蓝牙资源
          unInitEaglenosEventBus();
          //释放晶捷CGM
          String eaglenosBluetoothName = await LocalStorage.get(LocalStorageKey.EAGLENOS_BLE_NAME) ?? '';
          String eaglenosAddress = await LocalStorage.get(LocalStorageKey.EAGLENOS_MAC_ADDRESS) ?? '';

          final Map<String, String> deviceMap = {};
          deviceMap['bluetoothName'] = eaglenosBluetoothName;
          deviceMap['macAddress'] = eaglenosAddress;
          BleChannel().clearCgmCache();
          BleChannel().releaseCgmBle(deviceMap);
          await LocalStorage.save(LocalStorageKey.EAGLENOS_BLE_NAME, '');
          await LocalStorage.save(LocalStorageKey.EAGLENOS_MAC_ADDRESS, '');
          EaglenosCgmOperator.instance.readHistoricalGlucoseFinish([]);
        }
        //CGM状态同步
        _cgmActiveToService(patientId, state.cgmSN ?? '', deviceData?.equipmentType ?? '',
          startTime, cgmMac: cgmMac, nfcLongKey: nfcLongKey,nfcTagId: nfcTagId, calibration: calibration);
      }
      companion = bindDevice.copyWith(patientId: patientId, deviceSN: state.cgmSN ?? '',bindTime: startTime,
          categoryName: deviceData?.categoryName ?? '', categoryType: deviceData?.categoryType ?? '',
          equipmentName: deviceData?.equipmentName ?? '', manufacturer: deviceData?.equipmentType ?? '',
          equipmentType: deviceData?.equipmentType ?? '',deviceMac: drift.Value(cgmMac ?? ''),
          deviceName: drift.Value(deviceName ?? ''),
          communicationMethod: int.parse((deviceData?.communicationMethod ?? '0')),
          status: '1',unBindTime: drift.Value('')).toCompanion(false);
    } else { //未绑定设备
      companion = BindDeviceCompanion.insert(patientId: patientId, deviceSN: state.cgmSN ?? '',bindTime: startTime,
          categoryName: deviceData?.categoryName ?? '', categoryType: deviceData?.categoryType ?? '',
          equipmentName: deviceData?.equipmentName ?? '', manufacturer: deviceData?.equipmentType ?? '',
          equipmentType: deviceData?.equipmentType ?? '',deviceMac: drift.Value(cgmMac ?? ''),
          deviceName: drift.Value(deviceName ?? ''),
          communicationMethod: int.parse((deviceData?.communicationMethod ?? '0')),
          status: drift.Value('1'),unBindTime: drift.Value(''));
      //未绑定设备,调用CGM状态同步接口
      _cgmActiveToService(patientId, state.cgmSN ?? '', deviceData?.equipmentType ?? '',
          startTime, cgmMac: cgmMac, nfcLongKey: nfcLongKey,nfcTagId: nfcTagId,calibration: calibration);
    }
    await DBUtil().insertBindDevice(companion);
    //通知我的设备列表刷新
    EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
  }

  //同步CGM状态
  Future _cgmActiveToService(int patientId, String cgmSN, String manufacturer,
      String activeTime,{String? cgmMac,String? nfcLongKey, String? nfcTagId,String? calibration}) async {
    if (activeTime.isNotEmpty) {
      List<CGMActiveEntity> activeList = [];
      CGMActiveEntity cgmActive = CGMActiveEntity();
      cgmActive.patientId = patientId;
      cgmActive.cgmSN = cgmSN;
      cgmActive.translatorSN = '';
      cgmActive.manufactor = manufacturer;
      cgmActive.activeTime = activeTime;
      if((cgmMac ?? '').isNotEmpty) {
        if(Platform.isAndroid) {
          cgmActive.cgmMac = cgmMac;
        } else if(Platform.isIOS) {
          cgmActive.btUniqueCode = cgmMac;
        }
      }
      if((nfcLongKey ?? '').isNotEmpty) {
        cgmActive.nfcLongKey = nfcLongKey;
      }
      if((nfcTagId ?? '').isNotEmpty) {
        cgmActive.nfcTagId = nfcTagId;
      }
      if((calibration ?? '').isNotEmpty) {
        cgmActive.calibration = calibration;
      }
      activeList.add(cgmActive);
      ResultBean ret = await HttpManager().post(CommonNetUrl.uploadCgmState, params: activeList);
      if (ret.isSuccess()) {
        LogUtil().logE(tag: TAG, msg: '_cgmActiveToService == Success');
        HttpRequestManager().bindCGMDeviceToAI(cgmSN, state.patient?.patientName, state.patient?.mobile, state.patient?.aiUserId,
            deviceBoundTime: activeTime);
      } else {
        LogUtil().logE(
            tag: TAG,
            msg: '_cgmActiveToService == ${ret.message ?? '设备绑定失败'}');
      }
    } else {
      LogUtil().logE(tag: TAG, msg: '_cgmActiveToService activeTime = null ');
    }
  }

  //获取设备信息
  Future<DeviceData?> _getDeviceData() async {
    final int sensorType = await _resolveBindSensorType();
    List<DeviceData> deviceDataList = await DBUtil().getDeviceList(categoryType: DeviceCategoryType.DEVICE_CGM);
    DeviceData? deviceData;
    if(deviceDataList.isNotEmpty) {
      for (var device in deviceDataList) {
        if(sensorType == SensorType.EAGLENOS_TYPE) {
          if(device.equipmentType == EquipmentType.EQUIPMENT_EAGLENOS) {
            deviceData = device;
            break;
          }
        }  else if(sensorType == SensorType.LIBRE2_TYPE) {
          if(device.equipmentType == EquipmentType.EQUIPMENT_LIBRE2) {
            deviceData = device;
            break;
          }
        } else {
          if(device.equipmentType == EquipmentType.EQUIPMENT_LIBREH) {
            deviceData = device;
            break;
          }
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
      if(sensorType == SensorType.EAGLENOS_TYPE) {
        equipmentType = EquipmentType.EQUIPMENT_EAGLENOS;
        equipmentName = CGMEquipmentName.EQUIPMENT_EAGLENOS;
        manufacturer = EquipmentType.EQUIPMENT_EAGLENOS;
        communicationMethod = '2'; //蓝牙
      } else if(sensorType == SensorType.LIBRE2_TYPE) {
        equipmentType = EquipmentType.EQUIPMENT_LIBRE2;
        equipmentName = CGMEquipmentName.EQUIPMENT_FREESTYLE2;
        manufacturer = EquipmentType.EQUIPMENT_LIBRE2;
        communicationMethod = '3'; //NFC
      } else {
        equipmentType = EquipmentType.EQUIPMENT_LIBREH;
        equipmentName = CGMEquipmentName.EQUIPMENT_FREESTYLEH;
        manufacturer = EquipmentType.EQUIPMENT_LIBREH;
        communicationMethod = '3'; //NFC
      }
      deviceData ??= DeviceData(categoryType: categoryType, categoryName: categoryName,
          equipmentType: equipmentType, equipmentName: equipmentName, manufacturer: manufacturer,
          communicationMethod: communicationMethod);
    }
    return deviceData;
  }

  Future<int> _resolveBindSensorType() async {
    if (state.sensorType > 0) {
      return state.sensorType;
    }
    if (_nfcBindingInProgress && Platform.isAndroid) {
      final String macAddress =
          await LocalStorage.get(LocalStorageKey.LIBRE2_MAC_ADDRESS) ?? '';
      if (macAddress.isNotEmpty) {
        return SensorType.LIBRE2_TYPE;
      }
    }
    return state.sensorType;
  }

  //绑定Libre2 CGM设备
  Future _bindCGMDeviceAndSyncData(String cgmSN,String startTime,
      {String? deviceName, String? cgmMac, String? nfcLongKey, String? nfcTagId, String? calibration}) async {
    int patientId = state.patient?.patientId ?? -1;
    //获取设备信息
    DeviceData? deviceData = await _getDeviceData();
    //获取本地已绑定的CGM设备
    state.mBindDeviceList = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_CGM);
    BindDeviceCompanion companion;
    //已有绑定的设备
    if(state.mBindDeviceList.isNotEmpty) {
      BindDeviceData bindDevice = state.mBindDeviceList[0];
      if(bindDevice.equipmentType == EquipmentType.EQUIPMENT_EAGLENOS) {
        unInitEaglenosEventBus();
        //释放晶捷CGM,清除缓存数据
        await LocalStorage.save(LocalStorageKey.REPORT_IMAGE_KEY, '');
        await LocalStorage.save(LocalStorageKey.CGM_SN_KEY, '');
        await LocalStorage.save(LocalStorageKey.CGM_DATA_COUNT_KEY, '0');
        await LocalStorage.save(LocalStorageKey.CGM_REPORT_TIME_KEY, '');

        String eaglenosBluetoothName = await LocalStorage.get(LocalStorageKey.EAGLENOS_BLE_NAME) ?? '';
        String eaglenosAddress = await LocalStorage.get(LocalStorageKey.EAGLENOS_MAC_ADDRESS) ?? '';

        final Map<String, String> deviceMap = {};
        deviceMap['bluetoothName'] = eaglenosBluetoothName;
        deviceMap['macAddress'] = eaglenosAddress;
        BleChannel().clearCgmCache();
        BleChannel().releaseCgmBle(deviceMap);
        await LocalStorage.save(LocalStorageKey.EAGLENOS_BLE_NAME, '');
        await LocalStorage.save(LocalStorageKey.EAGLENOS_MAC_ADDRESS, '');
        EaglenosCgmOperator.instance.readHistoricalGlucoseFinish([]);
      }
      companion = state.mBindDeviceList[0].copyWith(patientId: patientId,
          deviceSN: cgmSN, bindTime: startTime, categoryName: deviceData?.categoryName,
          categoryType: deviceData?.categoryType, equipmentName: deviceData?.equipmentName,
          manufacturer: deviceData?.manufacturer, equipmentType: deviceData?.equipmentType,
          deviceMac: drift.Value(cgmMac ?? ''), deviceName: drift.Value(deviceName ?? ''),
          communicationMethod: int.parse((deviceData?.communicationMethod ?? '0'))).toCompanion(false);
      //本地已经绑定了设备,且SN号本次扫描的设备SN不同, 调同步CGM状态接口
      if(state.mBindDeviceList[0].deviceSN != cgmSN) {
        //CGM状态同步
        _cgmActiveToServiceAndSync(patientId, cgmSN, deviceData?.equipmentType ?? '', startTime, cgmMac, nfcLongKey, nfcTagId, calibration);
      } else {
        LogUtil().logE(tag: TAG, msg: 'libre2 cgm already bind, synCgmData');
        // 激活/预热未启流时本地与服务端都可能无 MAC；运行期首次拿到后补报（保留原 bindTime）
        final BindDeviceData existing = state.mBindDeviceList[0];
        final String prevMac = existing.deviceMac ?? '';
        if ((cgmMac ?? '').isNotEmpty && prevMac.isEmpty) {
          final String activeTime =
              existing.bindTime.isNotEmpty ? existing.bindTime : startTime;
          _cgmActiveToService(
            patientId,
            cgmSN,
            deviceData?.equipmentType ?? '',
            activeTime,
            cgmMac: cgmMac,
            nfcLongKey: nfcLongKey,
            nfcTagId: nfcTagId,
            calibration: calibration,
          );
        }
        _synCgmData();
      }
    } else { //未绑定设备
      companion = BindDeviceCompanion.insert(patientId: patientId, deviceSN: cgmSN,bindTime: startTime,
          categoryName: deviceData?.categoryName ?? '', categoryType: deviceData?.categoryType ?? '',
          equipmentName: deviceData?.equipmentName ?? '', manufacturer: deviceData?.manufacturer ?? '',
          equipmentType: deviceData?.equipmentType ?? '',deviceMac: drift.Value(cgmMac ?? ''),
          deviceName: drift.Value(deviceName ?? ''),
          communicationMethod: int.parse((deviceData?.communicationMethod ?? '0')),
          status: drift.Value('1'),unBindTime: drift.Value(''));
      //未绑定设备,调用CGM状态同步接口
      _cgmActiveToServiceAndSync(patientId, cgmSN, deviceData?.equipmentType ?? '', startTime, cgmMac, nfcLongKey,nfcTagId,calibration);
    }
    await DBUtil().insertBindDevice(companion);
    //通知我的设备列表刷新
    EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
  }

  //同步CGM状态
  Future _cgmActiveToServiceAndSync(int patientId, String cgmSN, String manufacturer,
      String activeTime,String? cgmMac,String? nfcLongKey,String? tagId, String? calibration) async {
    if (activeTime.isNotEmpty) {
      List<CGMActiveEntity> activeList = [];
      CGMActiveEntity cgmActive = CGMActiveEntity();
      cgmActive.patientId = patientId;
      cgmActive.cgmSN = cgmSN;
      cgmActive.translatorSN = '';
      cgmActive.manufactor = manufacturer;
      cgmActive.activeTime = activeTime;
      if((cgmMac ?? '').isNotEmpty) {
        if(Platform.isAndroid) {
          cgmActive.cgmMac = cgmMac;
        } else if(Platform.isIOS) {
          cgmActive.btUniqueCode = cgmMac;
        }
      }
      if((nfcLongKey ?? '').isNotEmpty) {
        cgmActive.nfcLongKey = nfcLongKey;
      }
      if((tagId ?? '').isNotEmpty) {
        cgmActive.nfcTagId = tagId;
      }
      if((calibration ?? '').isNotEmpty) {
        cgmActive.calibration = calibration;
      }
      activeList.add(cgmActive);
      ResultBean ret = await HttpManager().post(CommonNetUrl.uploadCgmState, params: activeList);
      if (ret.isSuccess()) {
        LogUtil().logE(tag: TAG, msg: '_cgmActiveToService == Success');
        HttpRequestManager().bindCGMDeviceToAI(cgmSN, state.patient?.patientName, state.patient?.mobile, state.patient?.aiUserId,
            deviceBoundTime: activeTime);
        _synCgmData();
      } else {
        LogUtil().logE(
            tag: TAG,
            msg: '_cgmActiveToService == ${ret.message ?? '设备绑定失败'}');
        _failPendingNfcAiAnalyzeIfNeeded();
      }
    } else {
      LogUtil().logE(tag: TAG, msg: '_cgmActiveToService patient = null ');
      _failPendingNfcAiAnalyzeIfNeeded();
    }
  }

  void _failPendingNfcAiAnalyzeIfNeeded() {
    if (!_pendingNfcAiAnalyze) {
      return;
    }
    _pendingNfcAiAnalyze = false;
    EventBus().emit(EventBusName.NFC_SCAN_AI_ANALYZE, {
      'phase': 'uploadDone',
      'success': false,
    });
  }



  Future<double?> _getPrevNotZero(List<AlgorithmResultsDataHistoricGlucose> values, int start) async {
    for (int i = start - 1; i > 0; i--) {
      if (values[i].value != 0) {
        return values[i].value;
      }
    }
    return 0;
  }

  Future<double?> _getNextNotZero(List<AlgorithmResultsDataHistoricGlucose> values, int start) async {
    for (int i = start + 1; i < values.length; i++) {
      if (values[i].value != 0) {
        return values[i].value;
      }
    }
    return 0;
  }

  //补全CGM测量值
  Future _complementCgmData(
    List<CgmDataCompanion> dataList,
    String startTime, {
    int patientId = -1,
    int? sensorType,
  }) async {
    if (dataList.length < 2) {
      return;
    }

    LogUtil().logE(tag: TAG, msg: 'complement cgm data');
    List<CgmDataCompanion> listTemp = [];
    final int resolvedSensorType = sensorType ?? state.sensorType;
    final int writePatientId =
        resolvedSensorType == SensorType.LIBRE2_TYPE ? patientId : -1;
    //取i=1,Libre的第1条是60分钟时的数据，不需要补前面的数据；NFC读取全部时第1条数据60分钟时的数据，续读时第1条是已有数据，所以不需要补其前面的数据
    for (int i = 1; i < dataList.length; i++) {
      if (dataList[i].index.value <= 11) {
        continue;
      }
      String equipmentType;
      if (resolvedSensorType == SensorType.LIBRE2_TYPE) {
        equipmentType = EquipmentType.EQUIPMENT_LIBRE2;
      } else {
        equipmentType = EquipmentType.EQUIPMENT_LIBREH;
      }
      double valueTempPre = await _randomDouble(
          dataList[i - 1].value.value, dataList[i].value.value);
      String measureTimePre = MyDateUtil.normalizeMeasureTimeToMinute(
        MyDateUtil.timeAdd(dataList[i].measureTime.value, -10 * 60 * 1000),
      );
      CgmDataCompanion dataCompanionPre = CgmDataCompanion.insert(
          patientId: writePatientId,
          index: dataList[i].index.value - 2,
          value: valueTempPre,
          measureTime: measureTimePre,
          startTime: drift.Value(startTime),
          dataType: 3,
          cgmSN: state.cgmSN ?? '',
          manufactor: equipmentType,
          needUpload: drift.Value(true));
      listTemp.add(dataCompanionPre);

      double valueTempNext = await _randomDouble(
          dataList[i - 1].value.value, dataList[i].value.value);
      String measureTimeNext = MyDateUtil.normalizeMeasureTimeToMinute(
        MyDateUtil.timeAdd(dataList[i].measureTime.value, -5 * 60 * 1000),
      );
      CgmDataCompanion dataCompanionNext = CgmDataCompanion.insert(
          patientId: writePatientId,
          index: dataList[i].index.value - 1,
          value: valueTempNext,
          measureTime: measureTimeNext,
          startTime: drift.Value(startTime),
          dataType: 3,
          cgmSN: state.cgmSN ?? '',
          manufactor: equipmentType,
          needUpload: drift.Value(true));
      listTemp.add(dataCompanionNext);
    }
    dataList.addAll(listTemp);
  }

  Future<int> _resolveWritePatientId() async {
    final fromState = state.patient?.patientId;
    if (fromState != null && fromState != -1) {
      return fromState;
    }
    final patient = await DBUtil().getSinglePatient();
    final fromDb = patient?.patientId;
    if (fromDb != null && fromDb != -1) {
      return fromDb;
    }
    return -1;
  }

  Future<double> _randomDouble(double val1, double val2) async {
    if (val1 == val2) {
      return val1;
    }
    Random random = Random();
    double minNum = min(val1, val2);
    double maxNum = max(val1, val2);
    double value = random.nextDouble() * (maxNum - minNum) + minNum;
    double result = double.parse(value.toStringAsFixed(1));
    return result;
  }

  Future<List<AlgorithmResultsDataHistoricGlucose>?> _getValidData(List<AlgorithmResultsDataHistoricGlucose>? values) async {
    if (values == null || values.isEmpty) {
      return values;
    }

    int end = values.length - 1;
    for (int i = values.length - 1; i >= 0; i--) {
      if (values[i].value == 0) {
        if (i == 0) {
          end = -1;
          break;
        }
        continue;
      }
      end = i;
      break;
    }
    LogUtil().logE(tag: TAG, msg: 'getValidData end = $end');

    if (end == -1) {
      return null;
    }
    return values.sublist(0, end + 1);
  }

  //震动提示
  Future _vibration() async{
    await HapticFeedback.selectionClick();
  }

  //播放声音
  Future<void> _playSound(int sourceIndex) {
    _soundQueue = _soundQueue.then((_) => _doPlaySound(sourceIndex));
    return _soundQueue;
  }

  Future<void> _doPlaySound(int sourceIndex) async {
    try {
      // 先停止上一次播放，避免并发触发时互相打断
      await audioPlayer.stop();
      if (sourceIndex == 1) {
        await audioPlayer.setAsset('assets/scan_start.ogg'); // 开始扫描
        await audioPlayer.play();
      } else if (sourceIndex == 2) {
        await audioPlayer.setAsset('assets/nfc_success.mp3'); // 读取数据成功
        await audioPlayer.play();
      } else if (sourceIndex == 3 && Platform.isAndroid) {
        await audioPlayer.setAsset('assets/scan_failed.ogg');
        await audioPlayer.play();
      }
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '_playSound error: $e');
    }
  }

  _showResult(String content)
  {
    LoadingDialogUtil.instance.showLoading(content,false,onOkTap: (){
      LoadingDialogUtil.instance.hideLoading();
    });
  }

  _showProgress(String content){
    LoadingDialogUtil.instance.showLoading(content,true);
  }

  _dismissProgress(){
    LoadingDialogUtil.instance.hideLoading();
  }

  //读取NFC信息
  Future<AlgorithmResultsData?> readSensorInfo() async {
    String result = await NfcChannel().readSensorInfo();
    Map responseData = json.decode(result);
    String status = responseData['status'];
    LogUtil().logE(tag: TAG, msg: 'readSensorInfo error status = $status');
    if(status == 'Success') {
      AlgorithmResultsData? resultsData = JsonConvert.fromJsonAsT<AlgorithmResultsData>(json.decode(responseData['data']));
      return resultsData;
    } else {
      int code = int.parse(status);
      AlgorithmResultsData resultsData = AlgorithmResultsData();
      resultsData.status = code;
      return resultsData;
    }
  }

  //读取血糖数据
  Future<AlgorithmResultsData?> readSensorGlucose(
      int offsetTime, int num) async {
    String result = await NfcChannel().readSensorGlucose(offsetTime, num);
    Map responseData = json.decode(result);
    String status = responseData['status'];
    LogUtil().logE(tag: TAG, msg: 'readSensorGlucose status = $status');
    if(status == 'Success') {
      Map<String, dynamic> dataMap = json.decode(responseData['data']);
      // iOS Libre2: 需要多轮 NFC+MQTT 认证解密流程
      if (Platform.isIOS && dataMap['sensorType'] == SensorType.LIBRE2_TYPE) {
        final rawNfcData = dataMap['rawNfcData'] as Map<String, dynamic>?;
        if (rawNfcData != null && rawNfcData['needMultiRound'] == true) {
          return await _readLibre2MultiRound(dataMap);
        }
      }
      AlgorithmResultsData? resultsData = JsonConvert.fromJsonAsT<AlgorithmResultsData>(dataMap);
      return resultsData;
    } else {
      int code = int.parse(status);
      AlgorithmResultsData resultsData = AlgorithmResultsData();
      resultsData.status = code;
      return resultsData;
    }
  }

  /// WORKING 单流程已在 _resolveLibre2IosState 内通过 V2 + nfcdata 拿到血糖时返回 true
  bool _libre2HasGlucoseData(AlgorithmResultsData? info) {
    if (info?.sensorType != SensorType.LIBRE2_TYPE) return false;
    if ((info?.historicGlucose?.length ?? 0) > 0) return true;
    return (info?.realTimeGlucose?.value ?? 0) > 0;
  }

  /// 对齐 Android readGluLibre2Nfc：运行分钟 <= 60 视为预热，优先于 byte[4] cgmState。
  int _libre2ResolveDisplayStatus({
    required int cgmState,
    required int runTimeMin,
    int gluNowId = 0,
  }) {
    final int runtime = gluNowId > 0 ? gluNowId : runTimeMin;
    if (runtime > 0 && runtime <= 60) {
      return 2;
    }
    if (cgmState == 2) {
      return 2;
    }
    return cgmState;
  }

  bool _libre2IsWarmupPeriod(AlgorithmResultsData? info) {
    if (info?.sensorType != SensorType.LIBRE2_TYPE) return false;
    final int runTime = info?.sensorTime ?? 0;
    if (runTime > 0 && runTime <= 60) return true;
    // status=2 且尚无运行分钟（极早期预热）仍视为初始化
    if (info?.status == 2 && runTime <= 0) return true;
    return false;
  }

  /// nfcdata / 读糖结果若处于预热期，将误报的「实时无效」纠正为初始化状态。
  AlgorithmResultsData? _libre2NormalizeWarmupResult(AlgorithmResultsData? info) {
    if (info == null || !_libre2IsWarmupPeriod(info)) return info;
    if (info.status == SensorType.APP_ERROR_CURRENT_INVALID ||
        (info.status == 3 && !_libre2HasGlucoseData(info))) {
      info.status = 2;
    }
    return info;
  }

  Future<void> _completeLibre2WarmupScan(AlgorithmResultsData? info) async {
    state.cgmSN = info?.serialNumber;
    _playSound(2);
    _dismissProgress();

    final String startTime = _libre2StartTimeString(info);
    final CgmInfoEntity cgmInfo = CgmInfoEntity();
    cgmInfo.mSensorSN = state.cgmSN;
    cgmInfo.mState = 2;
    final savedStart = state.patient?.cgmSn == state.cgmSN
        ? state.patient?.cgmStartTime
        : null;
    cgmInfo.mStartTime = (savedStart != null && savedStart.isNotEmpty)
        ? savedStart
        : startTime;
    cgmInfo.mSensorRunTime = info?.sensorTime ?? 0;
    await queryBindPatient(cgmInfo, 0);
    final bindStartTime = cgmInfo.mStartTime ?? startTime;
    // 预热期不启蓝牙；绑定不携带尚未获取的 MAC/密钥
    if (Platform.isAndroid) {
      final String calibration =
          await LocalStorage.get(LocalStorageKey.NFC_CALIBRATION) ?? '';
      await _bindCGMDevice(
        state.cgmSN ?? '',
        bindStartTime,
        calibration: calibration,
      );
    } else {
      await _bindCGMDevice(state.cgmSN ?? '', bindStartTime);
    }
  }

  /// iOS Libre2：多轮 MQTT 解密 + 状态判断（对应 Android readLibreInfo）
  ///
  /// 在 _nFcStatus 之前调用，将 iOS 的 status=0（UNKNOWN）解析为真实状态码（1-6），
  /// 使后续流程与 Android 完全一致。
  ///
  /// WORKING 时通过 V2 + nfcdata 一次完成；_readGlucose 不再二次鉴权。
  /// 此方法不调用 closeSensor()，由调用方统一管理 NFC 会话。
  /// 失败时内部处理错误并返回 null。
  Future<AlgorithmResultsData?> _resolveLibre2IosState(
    Map<String, dynamic> rawNfcData,
    AlgorithmResultsData originalInfo,
  ) async {
    final uid = rawNfcData['uid'] as String? ?? '';
    final patchInfo = rawNfcData['patchInfo'] as String? ?? '';
    final cgmSn = originalInfo.serialNumber ?? state.cgmSN ?? '';
    final mqtt = Libre2MqttService();
    int sessionId = -1;

    LogUtil().logI(tag: TAG, msg: 'Libre2 状态解析开始, cgmSn=$cgmSn, uid=$uid');

    try {
      // ── Step 1: genInit（getinfogen + abbottinit）──
      final genInitResult = await mqtt.genInit(cgmSn: cgmSn, patchInfo: patchInfo);
      if (genInitResult == null || genInitResult.length < 2) {
        LogUtil().logE(tag: TAG, msg: 'genInit 失败');
        _handleFailure('获取数据异常');
        closeSensor();
        return null;
      }
      final gen = int.tryParse(genInitResult[0]) ?? -1;
      LogUtil().logI(tag: TAG, msg: 'genInit gen=$gen');
      if (gen != 2) {
        LogUtil().logE(tag: TAG, msg: 'gen != 2, 不是 Libre2 加密传感器');
        _handleFailure('获取数据异常');
        closeSensor();
        return null;
      }
      if (genInitResult[1] != 'true') {
        LogUtil().logE(tag: TAG, msg: 'genInit abbottinit 失败: ${genInitResult[1]}');
        _handleFailure('获取数据异常，请稍后重试');
        closeSensor();
        return null;
      }
      LogUtil().logI(tag: TAG, msg: 'genInit 成功');

      // ── Step 2: iOS NFC scanner1 + scanner2 ──
      final scannerStr = await NfcChannel().nfcScannerPhase();
      final scannerResp = json.decode(scannerStr) as Map;
      if (scannerResp['status'] != 'Success') {
        LogUtil().logE(tag: TAG, msg: 'NFC scanner 失败: ${scannerResp['message']}');
        _handleFailure('手机与探头接触时间太短，请保持足够接触时间');
        return null;
      }
      final scannerData = json.decode(scannerResp['data']) as Map<String, dynamic>;
      final numb = scannerData['numb'] as int;
      final payload = scannerData['payload'] as String;
      LogUtil().logI(tag: TAG, msg: 'NFC scanner 完成, numb=$numb');

      // ── Step 4: MQTT v1v2addCommand ──
      final v1v2Result = await mqtt.sendNfcMethod(
        cgmSn: cgmSn,
        methodName: 'v1v2addCommand',
        data: ['get_patch', '31', '$numb', uid, payload],
      );
      if (v1v2Result == null || v1v2Result.length < 3) {
        LogUtil().logE(tag: TAG, msg: 'v1v2addCommand 失败: $v1v2Result');
        _handleFailure('获取数据异常');
        closeSensor();
        return null;
      }
      sessionId = int.tryParse(v1v2Result[1]) ?? -1;
      final outArHex = v1v2Result[2];
      LogUtil().logI(tag: TAG, msg: 'v1v2addCommand 成功, sessionId=$sessionId');
      if (sessionId < 0) {
        LogUtil().logE(tag: TAG, msg: 'v1v2addCommand 返回 sessionId < 0');
        _handleFailure('获取数据异常');
        closeSensor();
        return null;
      }

      // ── Step 5: iOS NFC 发送认证指令 outAr ──
      final authStr = await NfcChannel().nfcAuthCommand(outArHex);
      final authResp = json.decode(authStr) as Map;
      if (authResp['status'] != 'Success') {
        LogUtil().logE(tag: TAG, msg: 'NFC 认证失败: ${authResp['message']}');
        mqtt.v1EndSession(cgmSn: cgmSn, sessionId: sessionId);
        _handleFailure('手机与探头接触时间太短，请保持足够接触时间');
        return null;
      }
      final authData = json.decode(authResp['data']) as Map<String, dynamic>;
      final notFirstHex = authData['responseData'] as String;
      LogUtil().logI(tag: TAG, msg: 'NFC 认证成功, notFirst.length=${notFirstHex.length}');

      // ── Step 6: MQTT V1 check ──
      final v1Result = await mqtt.sendNfcMethod(
        cgmSn: cgmSn,
        methodName: 'V1',
        data: ['v1Check', '29465', '$sessionId', '00', notFirstHex],
      );
      if (v1Result == null || v1Result.length < 3) {
        LogUtil().logE(tag: TAG, msg: 'V1 check 失败: $v1Result');
        mqtt.v1EndSession(cgmSn: cgmSn, sessionId: sessionId);
        _handleFailure('获取数据异常');
        closeSensor();
        return null;
      }
      final checked = int.tryParse(v1Result[1]) ?? -1;
      final resFromV1 = int.tryParse(v1Result[2]) ?? sessionId;
      LogUtil().logI(tag: TAG, msg: 'V1 check: checked=$checked, res=$resFromV1');

      if (checked < 0) {
        LogUtil().logE(tag: TAG, msg: 'V1 check 返回错误, checked=$checked');
        if (resFromV1 > 0) {
          mqtt.v1EndSession(cgmSn: cgmSn, sessionId: resFromV1);
        }
        _handleFailure('获取数据异常');
        closeSensor();
        return null;
      }

      // ── Step 7: iOS NFC 读取 43 个加密数据块 ──
      final blocksStr = await NfcChannel().nfcReadEncryptedBlocks();
      final blocksResp = json.decode(blocksStr) as Map;
      if (blocksResp['status'] != 'Success') {
        LogUtil().logE(tag: TAG, msg: 'NFC 读取加密块失败: ${blocksResp['message']}');
        mqtt.v1EndSession(cgmSn: cgmSn, sessionId: sessionId);
        _handleFailure('手机与探头接触时间太短，请保持足够接触时间');
        return null;
      }
      final blocksData = json.decode(blocksResp['data']) as Map<String, dynamic>;
      LogUtil().logI(
        tag: TAG,
        msg: 'NFC 读取加密块成功, buf.length=${((blocksData['buf'] as String).length) ~/ 2}',
      );

      final result = await _libre2FinishSessionAfterBlocks(
        mqtt: mqtt,
        cgmSn: cgmSn,
        uid: uid,
        patchInfo: patchInfo,
        sessionId: sessionId,
        blocksData: blocksData,
      );
      if (result == null || result.status == 7) {
        _handleFailure('获取数据异常');
        closeSensor();
        return null;
      }
      return result;
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: 'Libre2 状态解析异常: $e');
      if (sessionId > 0) {
        mqtt.v1EndSession(cgmSn: cgmSn, sessionId: sessionId);
      }
      _handleFailure('获取数据异常');
      closeSensor();
      return null;
    }
  }

  /// iOS Libre2 多轮认证解密流程（读血糖 fallback：未走 WORKING 单流程时）
  ///
  /// 正常 WORKING 扫描在 _resolveLibre2IosState 内 V2 + nfcdata 一次完成，不再进入本方法。
  ///
  /// 对应 Android readGluLibre2Nfc 的第二次读片。
  ///
  /// 注意：此方法内部不调用 closeSensor()，由调用方统一管理 NFC 会话生命周期。
  Future<AlgorithmResultsData?> _readLibre2MultiRound(Map<String, dynamic> dataMap) async {
    final rawNfcData = dataMap['rawNfcData'] as Map<String, dynamic>;
    final uid = rawNfcData['uid'] as String? ?? '';
    final patchInfo = rawNfcData['patchInfo'] as String? ?? '';
    final cgmSn = dataMap['serialNumber'] as String? ?? state.cgmSN ?? '';
    final mqtt = Libre2MqttService();
    int sessionId = -1;

    LogUtil().logI(tag: TAG, msg: 'Libre2 多轮认证开始, cgmSn=$cgmSn, uid=$uid');

    try {
      // ════════════════════════════════════════════════════════════════
      // 阶段一：多轮解密 + 状态判断（对应 Android readLibreInfo）
      // ════════════════════════════════════════════════════════════════

      // ── Step 1: genInit ──
      final genInitResult = await mqtt.genInit(cgmSn: cgmSn, patchInfo: patchInfo);
      if (genInitResult == null || genInitResult.length < 2) {
        LogUtil().logE(tag: TAG, msg: 'genInit 失败');
        return _libre2ErrorResult();
      }
      final gen = int.tryParse(genInitResult[0]) ?? -1;
      LogUtil().logI(tag: TAG, msg: 'genInit gen=$gen');
      if (gen != 2) {
        LogUtil().logE(tag: TAG, msg: 'gen != 2, 不是 Libre2 加密传感器');
        return _libre2ErrorResult();
      }
      if (genInitResult[1] != 'true') {
        LogUtil().logE(tag: TAG, msg: 'genInit abbottinit 失败: ${genInitResult[1]}');
        return _libre2ErrorResult();
      }
      LogUtil().logI(tag: TAG, msg: 'genInit 成功');

      // ── Step 2: iOS NFC scanner1 + scanner2 ──
      final scannerStr = await NfcChannel().nfcScannerPhase();
      final scannerResp = json.decode(scannerStr) as Map;
      if (scannerResp['status'] != 'Success') {
        LogUtil().logE(tag: TAG, msg: 'NFC scanner 失败: ${scannerResp['message']}');
        return _libre2ErrorResult();
      }
      final scannerData = json.decode(scannerResp['data']) as Map<String, dynamic>;
      final numb = scannerData['numb'] as int;
      final payload = scannerData['payload'] as String;
      LogUtil().logI(tag: TAG, msg: 'NFC scanner 完成, numb=$numb');

      // ── Step 4: MQTT v1v2addCommand ──
      final v1v2Result = await mqtt.sendNfcMethod(
        cgmSn: cgmSn,
        methodName: 'v1v2addCommand',
        data: ['get_patch', '31', '$numb', uid, payload],
      );
      if (v1v2Result == null || v1v2Result.length < 3) {
        LogUtil().logE(tag: TAG, msg: 'v1v2addCommand 失败: $v1v2Result');
        return _libre2ErrorResult();
      }
      sessionId = int.tryParse(v1v2Result[1]) ?? -1;
      final outArHex = v1v2Result[2];
      LogUtil().logI(tag: TAG, msg: 'v1v2addCommand 成功, sessionId=$sessionId');
      if (sessionId < 0) {
        LogUtil().logE(tag: TAG, msg: 'v1v2addCommand 返回 sessionId < 0');
        return _libre2ErrorResult();
      }

      // ── Step 5: iOS NFC 发送认证指令 outAr ──
      final authStr = await NfcChannel().nfcAuthCommand(outArHex);
      final authResp = json.decode(authStr) as Map;
      if (authResp['status'] != 'Success') {
        LogUtil().logE(tag: TAG, msg: 'NFC 认证失败: ${authResp['message']}');
        mqtt.v1EndSession(cgmSn: cgmSn, sessionId: sessionId);
        return _libre2ErrorResult();
      }
      final authData = json.decode(authResp['data']) as Map<String, dynamic>;
      final notFirstHex = authData['responseData'] as String;
      LogUtil().logI(tag: TAG, msg: 'NFC 认证成功, notFirst.length=${notFirstHex.length}');

      // ── Step 6: MQTT V1 check ──
      final v1Result = await mqtt.sendNfcMethod(
        cgmSn: cgmSn,
        methodName: 'V1',
        data: ['v1Check', '29465', '$sessionId', '00', notFirstHex],
      );
      if (v1Result == null || v1Result.length < 3) {
        LogUtil().logE(tag: TAG, msg: 'V1 check 失败: $v1Result');
        mqtt.v1EndSession(cgmSn: cgmSn, sessionId: sessionId);
        return _libre2ErrorResult();
      }
      final checked = int.tryParse(v1Result[1]) ?? -1;
      final resFromV1 = int.tryParse(v1Result[2]) ?? sessionId;
      LogUtil().logI(tag: TAG, msg: 'V1 check: checked=$checked, res=$resFromV1');

      if (checked == -15 || checked == -9) {
        LogUtil().logE(tag: TAG, msg: 'V1 认证被拒绝, checked=$checked');
        if (resFromV1 > 0) {
          mqtt.v1EndSession(cgmSn: cgmSn, sessionId: resFromV1);
        }
        return _libre2ErrorResult();
      }
      if (checked < 0) {
        LogUtil().logE(tag: TAG, msg: 'V1 check 返回错误, checked=$checked');
        if (resFromV1 > 0) {
          mqtt.v1EndSession(cgmSn: cgmSn, sessionId: resFromV1);
        }
        return _libre2ErrorResult();
      }

      // ── Step 7: iOS NFC 读取 43 个加密数据块 ──
      final blocksStr = await NfcChannel().nfcReadEncryptedBlocks();
      final blocksResp = json.decode(blocksStr) as Map;
      if (blocksResp['status'] != 'Success') {
        LogUtil().logE(tag: TAG, msg: 'NFC 读取加密块失败: ${blocksResp['message']}');
        mqtt.v1EndSession(cgmSn: cgmSn, sessionId: sessionId);
        return _libre2ErrorResult();
      }
      final blocksData = json.decode(blocksResp['data']) as Map<String, dynamic>;
      LogUtil().logI(
        tag: TAG,
        msg: 'NFC 读取加密块成功, buf.length=${((blocksData['buf'] as String).length) ~/ 2}',
      );

      final result = await _libre2FinishSessionAfterBlocks(
        mqtt: mqtt,
        cgmSn: cgmSn,
        uid: uid,
        patchInfo: patchInfo,
        sessionId: sessionId,
        blocksData: blocksData,
      );
      if (result == null || result.status == 7) {
        return _libre2ErrorResult();
      }
      return result;
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: 'Libre2 多轮流程异常: $e');
      if (sessionId > 0) {
        mqtt.v1EndSession(cgmSn: cgmSn, sessionId: sessionId);
      }
      return _libre2ErrorResult();
    }
  }

  /// V2 解密一次 + nfcdata + endSession。
  ///
  /// Libre2 运行时间：nfcdata 成功时用 GlucoseNow.id/ts；失败时 fallback 到
  /// tagData byte[316-317]（对齐 cgm_dev decodeRunTimeLibre2）。
  Future<AlgorithmResultsData?> _libre2FinishSessionAfterBlocks({
    required Libre2MqttService mqtt,
    required String cgmSn,
    required String uid,
    required String patchInfo,
    required int sessionId,
    required Map<String, dynamic> blocksData,
  }) async {
    final decryptedHex = await mqtt.decryptNfcV2(
      cgmSn: cgmSn,
      sessionId: sessionId,
      startInBlocks: blocksData['startInBlocks'] as int,
      blocks: blocksData['blocks'] as int,
      bufHex: blocksData['buf'] as String,
      startBlock: blocksData['startBlock'] as int,
      totLen: blocksData['totLen'] as int,
    );
    if (decryptedHex == null) {
      LogUtil().logE(tag: TAG, msg: 'V2 解密失败');
      mqtt.v1EndSession(cgmSn: cgmSn, sessionId: sessionId);
      return null;
    }

    final cgmState = Libre2MqttService.decodeCgmStateFromHex(decryptedHex);
    final int? tagRunTimeMin =
        Libre2MqttService.decodeRunTimeLibre2FromHex(decryptedHex);
    LogUtil().logI(
      tag: TAG,
      msg: 'V2 解密成功, plainLen=${decryptedHex.length ~/ 2}, cgmState=$cgmState, '
          'tagRunTimeMin=$tagRunTimeMin',
    );

    final nfcContent = await mqtt.parseNfcData(
      cgmSn: cgmSn,
      uid: uid,
      patchInfo: patchInfo,
      decryptedData: decryptedHex,
    );

    mqtt.v1EndSession(cgmSn: cgmSn, sessionId: sessionId);

    if (nfcContent != null) {
      final parsed = _libre2NormalizeWarmupResult(_convertNfcDataToAlgorithmResults(
        nfcContent,
        serialNumber: cgmSn,
        fallbackRunTimeMin: tagRunTimeMin,
      ));
      if (parsed != null && parsed.status != 7) {
        LogUtil().logI(
          tag: TAG,
          msg: 'Libre2 nfcdata 完成, status=${parsed.status}, '
              'sensorTime=${parsed.sensorTime}, startTime=${parsed.startTime}',
        );
        return parsed;
      }
    }

    if (cgmState != null && cgmState >= 0) {
      final int runTimeMin = tagRunTimeMin ?? 0;
      final int effectiveStatus = _libre2ResolveDisplayStatus(
        cgmState: cgmState,
        runTimeMin: runTimeMin,
      );
      LogUtil().logI(
        tag: TAG,
        msg: 'nfcdata 不可用，按 cgmState=$cgmState 返回, tagRunTimeMin=$runTimeMin, '
            'effectiveStatus=$effectiveStatus',
      );
      return _libre2StatusOnlyResult(
        status: effectiveStatus,
        serialNumber: cgmSn,
        sensorTime: runTimeMin,
      );
    }

    LogUtil().logE(tag: TAG, msg: 'Libre2 nfcdata 失败, cgmState=$cgmState');
    return _libre2ErrorResult();
  }

  String _libre2StartTimeString(AlgorithmResultsData? info) {
    final startSec = info?.startTime ?? 0;
    if (startSec > 0) {
      // 与 cgm_dev 一致：推算/落库精度到分
      final int startTimeMin = startSec ~/ 60;
      return _formatGlucoseStartTime(startTimeMin * 60);
    }
    final runTimeMin = info?.sensorTime ?? 0;
    if (runTimeMin > 0) {
      return _formatLibre2GlucoseStartTime(runTimeMin);
    }
    return '';
  }

  AlgorithmResultsData _libre2ErrorResult() {
    AlgorithmResultsData resultsData = AlgorithmResultsData();
    resultsData.status = 7;
    return resultsData;
  }

  /// 构造仅含 status 的 AlgorithmResultsData（对齐 Android resultCGMInit / resultCGMEnd / resultCGMError）
  AlgorithmResultsData _libre2StatusOnlyResult({
    required int status,
    String? serialNumber,
    int sensorType = 2,
    int sensorTime = 0,
    int startTime = 0,
  }) {
    int runTimeMin = sensorTime;
    int startSec = startTime;
    if (startSec <= 0 && runTimeMin > 0) {
      startSec = DateTime.now().millisecondsSinceEpoch ~/ 1000 - runTimeMin * 60;
    }

    final r = AlgorithmResultsData();
    r.sensorType = sensorType;
    r.status = status;
    r.serialNumber = serialNumber;
    r.sensorTime = runTimeMin;
    r.startTime = startSec;
    r.historicGlucose = [];
    final rt = AlgorithmResultsDataRealTimeGlucose();
    rt.id = 0;
    rt.value = 0;
    r.realTimeGlucose = rt;
    return r;
  }

  String _bytesToHex(List<int> bytes) {
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join();
  }

  /// NFC 历史曲线点按时间排序：主键为传感器运行分钟 [id]，次键为 [ts]。
  /// JNI 一般按时间追加，但 MQTT/JSON 不保证顺序，展示与「取最新一条」都应用此顺序。
  List<Map<String, dynamic>> _nfcHistoryMapsSortedByTime(List<dynamic> historyList) {
    final maps = <Map<String, dynamic>>[];
    for (final raw in historyList) {
      if (raw is Map) {
        maps.add(Map<String, dynamic>.from(raw));
      }
    }
    maps.sort((a, b) {
      final ia = a['id'] as int? ?? 0;
      final ib = b['id'] as int? ?? 0;
      final byId = ia.compareTo(ib);
      if (byId != 0) return byId;
      final ta = (a['ts'] as num?)?.toInt() ?? 0;
      final tb = (b['ts'] as num?)?.toInt() ?? 0;
      return ta.compareTo(tb);
    });
    return maps;
  }

  /// 将服务端 nfcdata 返回的 NfcDataBean 转换为 AlgorithmResultsData
  ///
  /// 服务端响应 data[]: [ret_string, GlucoseHistory_json, GlucoseNow_json]
  /// GlucoseHistory: {"list": [{"id":x, "ts":x, "dataQuality":x, "value":x}, ...]}
  /// GlucoseNow: {"id":x, "ts":x, "dataQuality":x, "value":x, "trendArrow":x, "rateOfChange":x}
  AlgorithmResultsData? _convertNfcDataToAlgorithmResults(
    Map<String, dynamic> content, {
    String? serialNumber,
    int? fallbackRunTimeMin,
  }) {
    try {
      final dataArr = content['data'] as List?;
      if (dataArr == null || dataArr.length < 3) {
        LogUtil().logE(tag: TAG, msg: 'nfcdata 响应 data 数组不完整: $dataArr');
        return null;
      }

      final int ret = int.tryParse(dataArr[0].toString()) ?? -1;

      final historyJson = dataArr[1] is String ? json.decode(dataArr[1]) : dataArr[1];
      final historyListRaw = historyJson['list'] as List? ?? [];

      final nowJson = dataArr[2] is String ? json.decode(dataArr[2]) : dataArr[2];
      final int nowId = nowJson['id'] as int? ?? 0;
      final int nowTs = (nowJson['ts'] as num?)?.toInt() ?? 0;
      final double nowValue = (nowJson['value'] as num?)?.toDouble() ?? 0;

      if (ret != 0) {
        final int warmupStatus = _libre2ResolveDisplayStatus(
          cgmState: 0,
          runTimeMin: fallbackRunTimeMin ?? 0,
          gluNowId: nowId,
        );
        if (warmupStatus == 2) {
          final int runTimeMin = nowId > 0 ? nowId : (fallbackRunTimeMin ?? 0);
          LogUtil().logI(
            tag: TAG,
            msg: 'nfcdata ret=$ret 但处于预热期, nowId=$nowId, runTimeMin=$runTimeMin',
          );
          final startSec = nowTs > 0 && nowId > 0
              ? nowTs - nowId * 60
              : (runTimeMin > 0
                  ? DateTime.now().millisecondsSinceEpoch ~/ 1000 - runTimeMin * 60
                  : 0);
          return _libre2StatusOnlyResult(
            status: 2,
            serialNumber: serialNumber,
            sensorTime: runTimeMin,
            startTime: startSec,
          );
        }
        LogUtil().logE(tag: TAG, msg: 'nfcdata 解析失败, ret=$ret');
        AlgorithmResultsData resultsData = AlgorithmResultsData();
        resultsData.status = 7;
        return resultsData;
      }

      final historyOrdered = _nfcHistoryMapsSortedByTime(historyListRaw);

      // 解析 GlucoseNow（已在 ret 检查前读取）

      // 对齐 Android readGluLibre2Nfc 中的异常场景检查
      if (nowId <= 60) {
        // 对应 resultCGMInit: 传感器预热中 (gluNow.id <= 60)
        final int runTimeMin = nowId > 0
            ? nowId
            : (fallbackRunTimeMin ?? 0);
        LogUtil().logI(
          tag: TAG,
          msg: 'Libre2 传感器预热中, nowId=$nowId, runTimeMin=$runTimeMin',
        );
        final startSec = nowTs > 0 && nowId > 0
            ? nowTs - nowId * 60
            : (runTimeMin > 0
                ? DateTime.now().millisecondsSinceEpoch ~/ 1000 - runTimeMin * 60
                : 0);
        return _libre2StatusOnlyResult(
          status: 2,
          serialNumber: serialNumber,
          sensorTime: runTimeMin,
          startTime: startSec,
        );
      }
      if (nowId > 20160) {
        // 对应 resultCGMEnd: 传感器已过期 (gluNow.id > 20160, 即超过14天)
        LogUtil().logI(tag: TAG, msg: 'Libre2 传感器已过期, nowId=$nowId');
        return _libre2StatusOnlyResult(status: 4, serialNumber: serialNumber);
      }

      // JNI 偶发返回 GlucoseNow 为 0（如 dataQuality 异常），但历史仍有效：取时间上最后一条有效历史作为展示用实时值
      double effectiveNowValue = nowValue;
      int effectiveNowId = nowId;
      if (nowValue <= 0 && historyOrdered.isNotEmpty) {
        for (int i = historyOrdered.length - 1; i >= 0; i--) {
          final item = historyOrdered[i];
          final double v = (item['value'] as num?)?.toDouble() ?? 0;
          if (v > 0) {
            effectiveNowValue = v;
            effectiveNowId = item['id'] as int? ?? nowId;
            LogUtil().logW(
                tag: TAG,
                msg:
                    'Libre2 GlucoseNow 无效(nowValue=$nowValue)，使用时间上最后一条有效历史作为实时展示: id=$effectiveNowId, value=$effectiveNowValue');
            break;
          }
        }
      }
      if (effectiveNowValue <= 0) {
        final int runTimeMin = nowId > 0
            ? nowId
            : (fallbackRunTimeMin ?? 0);
        if (_libre2ResolveDisplayStatus(
              cgmState: 3,
              runTimeMin: runTimeMin,
              gluNowId: nowId,
            ) ==
            2) {
          LogUtil().logI(
            tag: TAG,
            msg: 'Libre2 预热期血糖无效, nowId=$nowId, runTimeMin=$runTimeMin',
          );
          final startSec = nowTs > 0 && nowId > 0
              ? nowTs - nowId * 60
              : (runTimeMin > 0
                  ? DateTime.now().millisecondsSinceEpoch ~/ 1000 - runTimeMin * 60
                  : 0);
          return _libre2StatusOnlyResult(
            status: 2,
            serialNumber: serialNumber,
            sensorTime: runTimeMin,
            startTime: startSec,
          );
        }
        // 对应 resultCGMCurrentInvalid: 实时 value<=0，仍带上 tagData 运行时间（对齐 cgm_dev statusCheck）
        LogUtil().logE(tag: TAG, msg: 'Libre2 血糖值无效, nowValue=$nowValue');
        return _libre2StatusOnlyResult(
          status: SensorType.APP_ERROR_CURRENT_INVALID,
          serialNumber: serialNumber,
          sensorTime: runTimeMin,
        );
      }

      // 转换为 AlgorithmResultsData
      AlgorithmResultsData result = AlgorithmResultsData();
      result.sensorType = 2;
      result.serialNumber = serialNumber;

      // 转换历史血糖（与上面回退逻辑共用同一时间序；ts 来自 so 服务端 GlucoseHistory）
      result.historicGlucose = historyOrdered.map((item) {
        final g = AlgorithmResultsDataHistoricGlucose();
        g.id = item['id'] as int? ?? 0;
        g.originalValue = (item['originalValue'] as num?)?.toInt() ?? 0;
        g.value = (item['value'] as num?)?.toDouble() ?? 0;
        final int ts = (item['ts'] as num?)?.toInt() ?? 0;
        if (ts > 0) {
          g.measureTime = MyDateUtil.formatyDateMdHmss(
            DateTime.fromMillisecondsSinceEpoch(ts * 1000),
          );
        }
        return g;
      }).toList();

      // 转换实时血糖（可能与历史最近点一致，sensorTime 仍用服务端 GlucoseNow.id 表示传感器运行分钟）
      final realTime = AlgorithmResultsDataRealTimeGlucose();
      realTime.id = effectiveNowId;
      realTime.value = effectiveNowValue;
      result.realTimeGlucose = realTime;

      result.sensorTime = nowId > 0 ? nowId : (fallbackRunTimeMin ?? 0);
      result.status = _libre2ResolveDisplayStatus(
        cgmState: 3,
        runTimeMin: result.sensorTime ?? 0,
        gluNowId: nowId,
      );
      // 对齐 Android YaPeiMeasureManager：mActiveTimeSec = gluNow.ts - runTimeMin*60
      if (nowTs > 0 && nowId > 0) {
        result.startTime = nowTs - nowId * 60;
      } else if ((result.sensorTime ?? 0) > 0) {
        result.startTime =
            DateTime.now().millisecondsSinceEpoch ~/ 1000 - (result.sensorTime ?? 0) * 60;
      }

      LogUtil().logI(tag: TAG, msg: 'nfcdata 解析成功, history=${result.historicGlucose?.length}, realTime=${realTime.value}');
      return result;
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '转换 nfcdata 响应异常: $e');
      return null;
    }
  }

  //打开NFC扫描
  Future openSensor() async {
    if (_isNfcLibreSensor(state.sensorType) && !await LoginUtils.isLogin()) {
      LoginPromptUtils.showNfcBindLoginRequired();
      return;
    }
    NfcChannel().openSensor();
  }

  bool _isNfcLibreSensor(int sensorType) {
    return sensorType == SensorType.LIBREH_TYPE ||
        sensorType == SensorType.LIBRE2_TYPE;
  }

  //关闭NFC扫描
  Future closeSensor({
    bool showSuccess = false,
    bool isError = false,
    String errorMessage = '',
    bool endNfcBinding = true,
  }) async {
    if (endNfcBinding) {
      _nfcBindingInProgress = false;
    }
    NfcChannel().closeSensor(
      showSuccess: showSuccess,
      isError: isError,
      errorMessage: errorMessage,
    );
  }

  //保存患者信息
  Future queryBindPatient(CgmInfoEntity cgmInfo, int offset) async {
    HSPatientModelData? patient = await DBUtil().getSinglePatient();
    int patientId = -1;
    String patientName = '';
    String cgmSN = cgmInfo.mSensorSN ?? '';
    String cgmStartTime = cgmInfo.mStartTime ?? '';
    int cgmStudyStatus = (cgmInfo.mSensorRunTime ?? 0) >= (14 * 24 * 60) ? 2 : 1;
    state.cgmState = cgmInfo.mState;

    HSPatientModelCompanion companion;
    if (patient == null) {
      companion = HSPatientModelCompanion.insert(
          patientId: patientId,
          patientName: patientName,
          cgmSn: cgmSN,
          cgmStartTime: cgmStartTime,
          cgmStudyStatus: cgmStudyStatus,
          mobile: drift.Value(''),
          cgmDataOffset: offset, cgmStatus: drift.Value(0),sex: drift.Value('2'), sensorType: drift.Value(state.sensorType));
    } else {
      if (cgmInfo.mSensorSN != patient.cgmSn) {
        await DBUtil().clearCgmDataDB();
        state.mCgmDataList.clear();
        state.imageUrl = '';
      }
      companion = patient
          .copyWith(
              cgmSn: cgmSN,
              cgmStartTime: cgmStartTime,
              cgmStudyStatus: cgmStudyStatus,
              cgmDataOffset: offset, cgmStatus: drift.Value(cgmInfo.mState), sensorType: drift.Value(state.sensorType))
          .toCompanion(false);
    }
    await DBUtil().insertPatientData(companion);
    state.patient = await DBUtil().getSinglePatient();
    await LocalStorage.save(LocalStorageKey.TIMER_FINISH_SCAN, 'scan');
  }

  static const List<int> chartHourOptions = [3, 6, 12, 24];

  void onChartHourSelected(int hours) {
    if (state.chartHours == hours) {
      return;
    }
    state.chartHours = hours;
    update();
  }

  LineChartData getLineChart() {
    if(state.sensorType == SensorType.LIBRE2_TYPE) {
      return libre2GlucoseData();
    } else if(state.sensorType == SensorType.EAGLENOS_TYPE) {
      return eaglenosLineChart();
    } else {
      return glucoseData();
    }
  }
  //LibreH血糖趋势图
  LineChartData glucoseData() {
    final chart = LibreHGlucoseChart();
    chart.setData(state.mCgmDataList, state.patient);
    chart.chartHours = state.chartHours;
    return chart.glucoseData();
  }

  //Libre2血糖趋势图
  LineChartData libre2GlucoseData() {
    final chart = Libre2GlucoseChart();
    chart.setData(state.mCgmDataList, state.patient, state.mRealTimeData);
    chart.chartHours = state.chartHours;
    return chart.libre2GlucoseData();
  }

  //晶捷血糖趋势图
  LineChartData eaglenosLineChart() {
    final chart = EaglenosCGMChart();
    chart.setData(state.mCgmDataList, state.patient);
    chart.chartHours = state.chartHours;
    return chart.eaglenosGluCGMChart();
  }

  void setContext(BuildContext context)
  {
    this.context = context;
  }

  /// 运行期读糖后、仍贴靠 NFC 时：enableStreaming 取 MAC/密钥（不申请权限、不 connect）。
  ///
  /// 返回待 connect 的 deviceMap；已连接则返回 null。
  Future<Map<String, String>?> _prepareLibre2BleAfterNfcRead({
    String? serialNumber,
  }) async {
    if (!Platform.isAndroid) {
      return null;
    }
    final String scanSn = serialNumber ?? state.cgmSN ?? '';
    final String? boundSn = state.patient?.cgmSn;
    if (scanSn.isNotEmpty &&
        boundSn != null &&
        boundSn.isNotEmpty &&
        scanSn != boundSn) {
      await _disConnectLibre2();
      return _enableStreamingNfcOnly();
    }
    if (BleChannel().isLibre2Connected) {
      return null;
    }
    final String bluetoothName =
        await LocalStorage.get(LocalStorageKey.LIBRE2_BLE_NAME) ?? '';
    final String macAddress =
        await LocalStorage.get(LocalStorageKey.LIBRE2_MAC_ADDRESS) ?? '';
    if (bluetoothName.isNotEmpty && macAddress.isNotEmpty) {
      // 探头侧此前已启流，本次仅需权限 + connect；仍确保 BLE 事件已注册
      initBluetoothEventBus();
      return <String, String>{
        'bluetoothName': bluetoothName,
        'macAddress': macAddress,
      };
    }
    return _enableStreamingNfcOnly();
  }

  /// NFC 启流并落盘 MAC/密钥；不申请权限、不 connect。
  Future<Map<String, String>?> _enableStreamingNfcOnly() async {
    initBluetoothEventBus();
    String result = await NfcChannel().enableStreaming();
    Map responseData = json.decode(result);
    String status = responseData['status'];
    LogUtil().logE(tag: TAG, msg: '_enableStreamingNfcOnly response = $responseData');
    if (status == 'Success') {
      Libre2LongKeyMacEntity? resultsData =
          JsonConvert.fromJsonAsT<Libre2LongKeyMacEntity>(
              json.decode(responseData['data']));
      if ((resultsData?.authKey ?? '').isNotEmpty &&
          (resultsData?.macAddress ?? '').isNotEmpty) {
        await LocalStorage.save(
            LocalStorageKey.LIBRE2_BLE_NAME, resultsData?.bluetoothName);
        await LocalStorage.save(
            LocalStorageKey.LIBRE2_AUTH_KEY, resultsData?.authKey);
        await LocalStorage.save(
            LocalStorageKey.LIBRE2_MAC_ADDRESS, resultsData?.macAddress);
        await LocalStorage.save(
            LocalStorageKey.NFC_TAG_ID, resultsData?.tagId);
        return <String, String>{
          'bluetoothName': resultsData?.bluetoothName ?? '',
          'macAddress': resultsData?.macAddress ?? '',
        };
      }
      LogUtil().logE(tag: TAG, msg: '_enableStreamingNfcOnly failed: empty key/mac');
    } else {
      LogUtil().logE(tag: TAG, msg: '_enableStreamingNfcOnly status = $status');
    }
    return null;
  }

  Future<void> _checkPermission(Map<String, String> deviceMap) async {
    // 仅 iOS Libre2 走 NFC-only，不触发蓝牙连接；其他类型（如 Eaglenos）保持原逻辑
    if (Platform.isIOS && state.sensorType == SensorType.LIBRE2_TYPE) {
      LogUtil().logE(tag: TAG, msg: 'iOS skip Libre2 BLE permission/connect, NFC-only flow');
      return;
    }

    if (Platform.isAndroid) {
      if (await BluetoothPermissionManager().ensureAndroidBleReady(
        locationServiceContext: context.mounted ? context : null,
      )) {
        BleChannel().connectBle(deviceMap, isLibre2Device: true);
      }
    }
  }

  //Libre2收到蓝牙血糖数据
  Future<void> _bleGlucoseResult(data) async {
    AlgorithmResultsData? glucoseInfo = data;
    glucoseInfo?.startTime = MyDateUtil.getMillisecondsTime(state.patient?.cgmStartTime ?? '') ~/1000;
    List<CgmDataCompanion> cgmDataList = [];
    final int writePatientId = await _resolveWritePatientId();
    List<AlgorithmResultsDataHistoricGlucose>? values = await _getValidData(glucoseInfo?.historicGlucose);

    // 同 measureTime 时修正值覆盖15分钟点
    if (values != null && values.isNotEmpty) {
      final Map<String, AlgorithmResultsDataHistoricGlucose> uniqueByMeasureTime = {};
      final List<String> measureTimeOrder = [];
      for (final value in values) {
        if ((value.id ?? 0) <= 60) {
          continue;
        }
        final DateTime measureDateTime = DateTime.fromMillisecondsSinceEpoch(((glucoseInfo?.startTime ?? 0) + (value.id ?? 0) * 60) * 1000);
        final String measureTime = MyDateUtil.measureTimeToMinute(measureDateTime);
        if (!uniqueByMeasureTime.containsKey(measureTime)) {
          measureTimeOrder.add(measureTime);
        }
        uniqueByMeasureTime[measureTime] = value;
      }
      values = measureTimeOrder.map((t) => uniqueByMeasureTime[t]!).toList();
    }

    final int? sensorRunTimeMin = glucoseInfo?.sensorTime;
    final AlgorithmResultsDataHistoricGlucose? realtimePoint = values == null ? null : _pickLibre2BleRealtimePoint(values, sensorRunTimeMin);

    if(values != null && values.isNotEmpty) {
      for (int i = 0; i < values.length; i++) {
        int dataType = 1;
        //数据序号
        int index = values[i].id ?? 0;
        //对于测量值为0的特殊处理
        if (values[i].value == 0) {
          //如果不是当次读取的最后一条，则根据前后一条的值产生一个随机数作为当前值，否则直接取
          double prevNotZero = await _getPrevNotZero(values, i) ?? 0;
          double nextNotZero = await _getNextNotZero(values, i) ?? 0;
          values[i].value = randomIntValue(prevNotZero,nextNotZero);
          dataType = 2;
        }
        double valueInt = double.parse((values[i].value ?? 0).toStringAsFixed(1));

        DateTime measureDateTime = DateTime.fromMillisecondsSinceEpoch(((glucoseInfo?.startTime ?? 0) + (values[i].id ?? 0) * 60) * 1000);
        String measureTime = MyDateUtil.measureTimeToMinute(measureDateTime);
        LogUtil().logE(tag: TAG, msg: 'Libre2 ble data ${values[i]}, measureTime = $measureTime');
        CgmDataCompanion dataCompanion = CgmDataCompanion.insert(
            patientId: writePatientId,
            index: index,
            value: valueInt,
            measureTime: measureTime,
            startTime: drift.Value(state.patient?.cgmStartTime),
            dataType: dataType,
            cgmSN: state.cgmSN ?? '',
            manufactor: EquipmentType.EQUIPMENT_LIBRE2,
            needUpload: drift.Value(true));
        cgmDataList.add(dataCompanion);
      }
    }

    if (realtimePoint != null && (realtimePoint.value ?? 0) > 0) {
      double valueInt = double.parse((realtimePoint.value ?? 0).toStringAsFixed(1));
      DateTime measureDateTime = DateTime.fromMillisecondsSinceEpoch(((glucoseInfo?.startTime ?? 0) + (realtimePoint.id ?? 0) * 60) * 1000);
      String measureTime = MyDateUtil.measureTimeToMinute(measureDateTime);
      LogUtil().logE(tag: TAG, msg: 'realTimeGlu = $realtimePoint');

      state.mRealTimeData = await DBUtil().getRealtimeData(state.cgmSN ?? '');
      CgmDataCompanion realCgmDataCompanion;
      if (state.mRealTimeData == null) {
        realCgmDataCompanion = CgmDataCompanion.insert(
            patientId: writePatientId,
            index: HesiConstants.LIBRE2_REALTIME_CGM_INDEX,
            value: valueInt,
            measureTime: measureTime,
            startTime: drift.Value(state.patient?.cgmStartTime),
            dataType: 5,
            cgmSN: state.cgmSN ?? '',
            manufactor: EquipmentType.EQUIPMENT_LIBRE2,
            needUpload: drift.Value(true));
      } else {
        realCgmDataCompanion = state.mRealTimeData!
            .copyWith(
            index: HesiConstants.LIBRE2_REALTIME_CGM_INDEX,
            measureTime: measureTime,
            startTime: drift.Value(state.patient?.cgmStartTime),
            dataType: 5,
            value: valueInt,
            cgmSN: state.cgmSN ?? '',
            manufactor: EquipmentType.EQUIPMENT_LIBRE2,
            needUpload: true,
            patientId: writePatientId)
            .toCompanion(false);
      }
      cgmDataList.add(realCgmDataCompanion);
    }
    //保存血糖信息
    await DBUtil().insertLibre2CgmDataList(cgmDataList, state.cgmSN ?? '');

    if (realtimePoint != null && (realtimePoint.value ?? 0) > 0) {
      final double latestValue =
          double.parse((realtimePoint.value ?? 0).toStringAsFixed(1));
      final DateTime latestDateTime = DateTime.fromMillisecondsSinceEpoch(
        ((glucoseInfo?.startTime ?? 0) + (realtimePoint.id ?? 0) * 60) * 1000,
      );
      final String latestMeasureTime = MyDateUtil.measureTimeToMinute(latestDateTime);
      await Libre2BluetoothGlucoseCorrector.applyPreviousMinuteCorrection(
        cgmSN: state.cgmSN ?? '',
        latestMeasureTime: latestMeasureTime,
        latestValue: latestValue,
      );
    }

    state.mCgmDataList = await DBUtil().getCgmDataList(state.cgmSN ?? '', HesiConstants.COMPLEMENT_CGM);
    state.mCgmDataList.sort((cgmData1,cgmData2){
      return cgmData2.measureTime.compareTo(cgmData1.measureTime);
    });
    await refreshView();
    //同步CGM数据
    await _synCgmData();
  }

  /// Libre2 蓝牙：当前分钟点（id == sensorTime），取最后一条（修正值在原生列表末尾）。
  AlgorithmResultsDataHistoricGlucose? _pickLibre2BleRealtimePoint(
      List<AlgorithmResultsDataHistoricGlucose> values,
      int? sensorTime,
      ) {
    if (values.isEmpty || sensorTime == null || sensorTime <= 0) {
      return null;
    }
    AlgorithmResultsDataHistoricGlucose? result;
    for (final item in values) {
      if (item.id == sensorTime) {
        result = item;
      }
    }
    return result;
  }

  void initBluetoothEventBus() {
    //蓝牙设备连接状态通知
    EventBus().on(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE_LIBRE2, _deviceStateChange);
    EventBus().on(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE_OFF, _refreshDeviceState);
    EventBus().on(EventBusName.BLUETOOTH_CONNECT_CHANGE_LIBRE2, _refreshStateAndConnect);
  }

  void unInitBluetoothEventBus() {
    EventBus().off(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE_LIBRE2, _deviceStateChange);
    EventBus().off(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE_OFF, _refreshDeviceState);
    EventBus().off(EventBusName.BLUETOOTH_CONNECT_CHANGE_LIBRE2, _refreshStateAndConnect);
    _libre2ReconnectScheduler.reset();
  }

  Future<void> _connectLibre2FromStorage() async {
    final String bluetoothName =
        await LocalStorage.get(LocalStorageKey.LIBRE2_BLE_NAME) ?? '';
    final String macAddress =
        await LocalStorage.get(LocalStorageKey.LIBRE2_MAC_ADDRESS) ?? '';
    if (bluetoothName.isEmpty || macAddress.isEmpty) {
      LogUtil().logE(
        tag: TAG,
        msg: 'Libre2 reconnect skipped: bleName=$bluetoothName mac=$macAddress',
      );
      return;
    }
    final Map<String, String> deviceMap = {
      'bluetoothName': bluetoothName,
      'macAddress': macAddress,
    };
    await BleChannel().connectBle(deviceMap, isLibre2Device: true);
  }

  //蓝牙连接状态发生变化
  Future<void> _deviceStateChange(device) async {
    final BluetoothDeviceEntity? bluetoothDevice = device;
    if (bluetoothDevice == null) {
      return;
    }
    if (bluetoothDevice.state == 2) {
      if (BleChannel().isLibre2ServiceReady) {
        _libre2ReconnectScheduler.onConnected();
      }
      update();
      return;
    }
    if (bluetoothDevice.state != 0) {
      return;
    }

    update();
    _libre2ReconnectScheduler.scheduleReconnect(
      gattStatus: bluetoothDevice.gattStatus,
      onReconnect: _connectLibre2FromStorage,
    );
  }

  void initEaglenosEventBus() {
    EventBus().on(EventBusName.EAGLENOS_CGM_DEVICE_STATE_CHANGE, _eaglenosDeviceStateChange);
    EventBus().on(EventBusName.CGM_DEVICE_STATUS_RESULT, _eaglenosDeviceStatusResult);
    EventBus().on(EventBusName.CGM_RUN_TIME_RESULT, _eaglenosCGMRunTimeResult);
    EventBus().on(EventBusName.CGM_START_TIME_RESULT, _eaglenosStartTimeResult);
    EventBus().on(EventBusName.EAGLENOS_REALTIME_VALUE, _saveBluetoothValue);
    EventBus().on(EventBusName.HANDLE_COMMAND_ERROR, _handleCommandError);
    EventBus().on(EventBusName.EAGLENOS_HISTORY_GLU_RESULT, _checkHistoricalResult);
    EventBus().on(EventBusName.EAGLENOS_REFRESH_HISTORY_GLU, _refreshHistoryGlu);
    EventBus().on(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE_OFF, _refreshDeviceState);
    EventBus().on(EventBusName.EAGLENOS_SENSOR_FAILURE, _eaglenosSensorFailure);
    EventBus().on(EventBusName.EAGLENOS_TEMPERATURE_ABNORMAL, _eaglenosTemperatureAbnormal);
    EventBus().on(EventBusName.EAGLENOS_CGM_FINISH, _eaglenosCgmFinish);
  }

  void unInitEaglenosEventBus() {
    EventBus().off(EventBusName.EAGLENOS_CGM_DEVICE_STATE_CHANGE, _eaglenosDeviceStateChange);
    EventBus().off(EventBusName.CGM_DEVICE_STATUS_RESULT, _eaglenosDeviceStatusResult);
    EventBus().off(EventBusName.CGM_RUN_TIME_RESULT, _eaglenosCGMRunTimeResult);
    EventBus().off(EventBusName.CGM_START_TIME_RESULT, _eaglenosStartTimeResult);
    EventBus().off(EventBusName.EAGLENOS_REALTIME_VALUE, _saveBluetoothValue);
    EventBus().off(EventBusName.HANDLE_COMMAND_ERROR, _handleCommandError);
    EventBus().off(EventBusName.EAGLENOS_HISTORY_GLU_RESULT, _checkHistoricalResult);
    EventBus().off(EventBusName.EAGLENOS_REFRESH_HISTORY_GLU, _refreshHistoryGlu);
    EventBus().off(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE_OFF, _refreshDeviceState);
    EventBus().off(EventBusName.EAGLENOS_SENSOR_FAILURE, _eaglenosSensorFailure);
    EventBus().off(EventBusName.EAGLENOS_TEMPERATURE_ABNORMAL, _eaglenosTemperatureAbnormal);
    EventBus().off(EventBusName.EAGLENOS_CGM_FINISH, _eaglenosCgmFinish);
  }

  //蓝牙开关关闭, 刷新界面
  Future<void> _refreshDeviceState(arg) async {
    update();
  }

  //发现Libre2蓝牙服务超时,重新连接
  Future<void> _refreshStateAndConnect(arg) async {
    update();
    _libre2ReconnectScheduler.scheduleReconnect(
      gattStatus: null,
      onReconnect: _connectLibre2FromStorage,
    );
  }

  //Eaglenos 蓝牙连接状态变化
  Future<void> _eaglenosDeviceStateChange(device) async {
    state.bluetoothDevice = device;
    if (state.bluetoothDevice?.state == 0) {
      update();
      //断连释放资源
      final Map<String, String> deviceMap = {};
      deviceMap['bluetoothName'] = state.bluetoothDevice?.bluetoothName ?? '';
      deviceMap['macAddress'] = state.bluetoothDevice?.macAddress ?? '';
      BleChannel().releaseCgmBle(deviceMap);
      EaglenosCgmOperator.instance.readHistoricalGlucoseFinish([]);
      String eaglenosBluetoothName = await LocalStorage.get(LocalStorageKey.EAGLENOS_BLE_NAME) ?? '';
      String eaglenosAddress = await LocalStorage.get(LocalStorageKey.EAGLENOS_MAC_ADDRESS) ?? '';
      if(eaglenosBluetoothName.isNotEmpty && eaglenosAddress.isNotEmpty) {
        BleChannel().startScanCgm(deviceName: eaglenosBluetoothName, deviceMac: eaglenosAddress);
      }
    } else if (state.bluetoothDevice?.state == 2) {
      if(state.mCgmDataList.length < EaglenosCgmConstant.totalHistoryRecordCount) {
        update();
        //获取设备状态
        EaglenosCgmOperator.instance.getDeviceStatus(state.bluetoothDevice?.bluetoothName ?? '',
            state.bluetoothDevice?.macAddress ?? '');
      } else {
        await LocalStorage.save(LocalStorageKey.EAGLENOS_BLE_NAME, '');
        await LocalStorage.save(LocalStorageKey.EAGLENOS_MAC_ADDRESS, '');
        final Map<String, String> deviceMap = {
          'bluetoothName': state.bluetoothDevice?.bluetoothName ?? '',
          'macAddress': state.bluetoothDevice?.macAddress ?? '',
        };
        BleChannel().disconnectCgmBle(deviceMap: deviceMap);
      }
    }
  }

  //晶捷CGM探头失效
  Future<void> _eaglenosSensorFailure(arg) async {
    _showResult('探头已失效，请更换');
    await LocalStorage.save(LocalStorageKey.EAGLENOS_BLE_NAME, '');
    await LocalStorage.save(LocalStorageKey.EAGLENOS_MAC_ADDRESS, '');
    update();

    final Map<String, String> deviceMap = {
      'bluetoothName': state.bluetoothDevice?.bluetoothName ?? '',
      'macAddress': state.bluetoothDevice?.macAddress ?? '',
    };
    BleChannel().disconnectCgmBle(deviceMap: deviceMap);
  }

  //晶捷CGM温度异常
  Future<void> _eaglenosTemperatureAbnormal(arg) async {
    _showResult('探头温度异常');
  }

  Future<void> _eaglenosDeviceStatusResult(result) async {
    print('$TAG: _eaglenosDeviceStatus =   $result');
    DeviceStatus deviceStatus = result;
    if(deviceStatus.resetSource == 1 || deviceStatus.resetSource == 2
        || deviceStatus.resetSource == 3) {
      if(deviceStatus.firstMeasurementAfterReset == 0) {
        //获取运行时间
        EaglenosCgmOperator.instance.getRunTime(state.bluetoothDevice?.bluetoothName ?? '',
            state.bluetoothDevice?.macAddress ?? '');
      } else {
        //设备发生复位 1:霍尔唤醒 2:电池唤醒 3:软件唤醒
        _showResult('探头已失效，请更换');
        await LocalStorage.save(LocalStorageKey.EAGLENOS_BLE_NAME, '');
        await LocalStorage.save(LocalStorageKey.EAGLENOS_MAC_ADDRESS, '');
        update();

        final Map<String, String> deviceMap = {
          'bluetoothName': state.bluetoothDevice?.bluetoothName ?? '',
          'macAddress': state.bluetoothDevice?.macAddress ?? '',
        };
        BleChannel().disconnectCgmBle(deviceMap: deviceMap);
      }
    } else {
      //获取运行时间
      EaglenosCgmOperator.instance.getRunTime(state.bluetoothDevice?.bluetoothName ?? '',
          state.bluetoothDevice?.macAddress ?? '');
    }
  }

  Future<void> _eaglenosCGMRunTimeResult(time) async {
    print('$TAG: _eaglenosCGMGetRunTime');
    EaglenosCgmOperator.instance.getStartTime(state.bluetoothDevice?.bluetoothName ?? '',
        state.bluetoothDevice?.macAddress ?? '');
  }

  Future<void> _eaglenosStartTimeResult(time) async {
    print('$TAG: _eaglenos StartTime $time');
    if(state.mCgmDataList.length < EaglenosCgmConstant.totalHistoryRecordCount) {
      EaglenosCgmOperator.instance.checkHistoricalData(state.bluetoothDevice?.bluetoothName ?? '',
          state.bluetoothDevice?.macAddress ?? '');
    }
  }

  //获取数据失败, 重试
  Future<void> _handleCommandError(commandCode) async {
    print('$TAG: _handleCommandError');
    if(commandCode == EaglenosCgmOperator.CMD_GET_RUNTIME) {
      EaglenosCgmOperator.instance.getRunTime(state.bluetoothDevice?.bluetoothName ?? '',
          state.bluetoothDevice?.macAddress ?? '');
    } else if(commandCode == EaglenosCgmOperator.CMD_GET_START_TIME) {
      EaglenosCgmOperator.instance.getStartTime(state.bluetoothDevice?.bluetoothName ?? '',
          state.bluetoothDevice?.macAddress ?? '');
    } else if(commandCode == EaglenosCgmOperator.CMD_GET_DEVICE_STATUS) {
      EaglenosCgmOperator.instance.getDeviceStatus(state.bluetoothDevice?.bluetoothName ?? '',
          state.bluetoothDevice?.macAddress ?? '');
    }
  }

  Future<void> _eaglenosCGMBind(device) async{
    state.bluetoothDevice = device;
    initEaglenosEventBus();
    EaglenosCgmOperator.instance.getRunTime(state.bluetoothDevice?.bluetoothName ?? '',
        state.bluetoothDevice?.macAddress ?? '');
  }

  //绑定设备成功, 绑定患者
  Future<void> _eaglenosCGMBindPatient(companion) async {
    state.sensorType = SensorType.EAGLENOS_TYPE;
    BindDeviceCompanion bindDevice = companion;
    state.cgmSN = bindDevice.deviceSN.value;
    CgmInfoEntity cgmInfo = CgmInfoEntity();
    cgmInfo.mSensorSN = bindDevice.deviceSN.value;
    cgmInfo.mStartTime = bindDevice.bindTime.value;
    cgmInfo.mSensorRunTime = 0;
    //匹配患者
    await queryBindPatient(cgmInfo, 0);
    refreshView();
    _synCgmData();
    //绑定CGM设备
    String startTime = state.patient?.cgmSn == state.cgmSN ? state.patient?.cgmStartTime ?? '' : '';
    _cgmActiveToService(state.patient?.patientId ?? -1, state.cgmSN ?? '',
        bindDevice.equipmentType.value, startTime, cgmMac: bindDevice.deviceMac.value);
  }

  //绑定设备成功, 绑定患者
  Future<void> _serviceDeviceBind(companion) async {
    if (companion == null || companion is! BindDeviceCompanion) {
      return;
    }
    final BindDeviceCompanion bindDevice = companion;
    if(bindDevice.categoryType.value == DeviceCategoryType.DEVICE_CGM) {
      state.cgmSN = bindDevice.deviceSN.value;
      String equipmentType = bindDevice.equipmentType.value;
      if(equipmentType == EquipmentType.EQUIPMENT_FREESTYLE) {
        equipmentType = EquipmentType.EQUIPMENT_LIBREH;
        state.sensorType = SensorType.LIBREH_TYPE;
      } else if(equipmentType == EquipmentType.EQUIPMENT_LIBREH) {
        state.sensorType = SensorType.LIBREH_TYPE;
      } else if(equipmentType == EquipmentType.EQUIPMENT_LIBRE2) {
        state.sensorType = SensorType.LIBRE2_TYPE;
        if(Platform.isAndroid) {
          // 仅 SN 落库、无有效 MAC 时不注册 BLE，避免空/假 MAC 重连
          final String mac =
              await LocalStorage.get(LocalStorageKey.LIBRE2_MAC_ADDRESS) ?? '';
          final String sn = bindDevice.deviceSN.value;
          if (mac.isNotEmpty && mac != sn) {
            initBluetoothEventBus();
          }
        }
      } else if(equipmentType == EquipmentType.EQUIPMENT_EAGLENOS) {
        state.sensorType = SensorType.EAGLENOS_TYPE;
        initEaglenosEventBus();
      }
      CgmInfoEntity cgmInfo = CgmInfoEntity();
      cgmInfo.mSensorSN = bindDevice.deviceSN.value;
      cgmInfo.mStartTime = bindDevice.bindTime.value;
      cgmInfo.mSensorRunTime = 0;
      //匹配患者
      await queryBindPatient(cgmInfo, 0);
      refreshView();
      _synCgmData();
    }
  }

  //保存Eaglenos 3分钟蓝牙数据
  Future<void> _saveBluetoothValue(result) async {
    try {
      MeasurementData data = result;
      List<CgmDataCompanion> cgmDataList = [];
      double value = data.originalValue ?? 0;
      CgmDataData? cgmDataData;
      //所有的血糖数据中，从预热完成后的第7条开始需要做算法2处理
      if ((data.getTimeOffset() ?? 0) > (state.warmUpLastIndex + EaglenosCgmConstant.eaglenosPreCount)) {
        HSPatientModelData? patient = await DBUtil().getSinglePatient();
        //获取当前序号数据之前的6条血糖，Fixme：没有6条 执行读取历史数据？？
        List<CgmDataData> glucoseLocal = await DBUtil().getCgmGlucoseLimit(patient?.cgmSn ?? '',EaglenosCgmConstant.eaglenosPreCount, result.timeOffset ?? 0);
        if (glucoseLocal.length < EaglenosCgmConstant.eaglenosPreCount) {
          await EaglenosCgmOperator.instance.checkHistoricalData(state.bluetoothDevice?.bluetoothName ?? '',
              state.bluetoothDevice?.macAddress ?? '');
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
        filterMap['bluetoothName'] =  state.bluetoothDevice?.bluetoothName ?? '';
        filterMap['macAddress'] =  state.bluetoothDevice?.macAddress ?? '';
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
        print('$TAG, 修正血糖值传入参数: $filterMap');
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
        cgmDataData = EaglenosCgmOperator.instance.generateCgmGlucose(state.patient,data,value);
      }

      int dataType = 1;
      //数据序号
      int index = data.getTimeOffset() ?? 0;

      LogUtil().logE(tag: TAG, msg: 'Eagleos CGM收到的数据 ${value}, measureTime = ${cgmDataData?.measureTime}');
      CgmDataCompanion dataCompanion = CgmDataCompanion.insert(
          patientId: state.patient?.patientId ?? -1,
          index: index,
          value: value,
          originalValue: drift.Value(cgmDataData?.originalValue),
          measureTime: cgmDataData?.measureTime ?? '',
          startTime: drift.Value(cgmDataData?.startTime),
          dataType: dataType,
          cgmSN: state.cgmSN ?? '',
          manufactor: EquipmentType.EQUIPMENT_EAGLENOS,
          needUpload: drift.Value(true));
      cgmDataList.add(dataCompanion);
      //保存血糖信息
      await DBUtil().insertCgmDataList(cgmDataList, state.cgmSN ?? '');
      if(state.sensorType == SensorType.EAGLENOS_TYPE) {
        state.mCgmDataList = await DBUtil().getEaglenosCgmDataList(state.cgmSN ?? '');
      } else {
        state.mCgmDataList = await DBUtil().getCgmDataList(state.cgmSN ?? '', HesiConstants.COMPLEMENT_CGM);
      }
      state.mCgmDataList.sort((cgmData1,cgmData2){
        return cgmData2.measureTime.compareTo(cgmData1.measureTime);
      });
      await refreshView();
      //同步CGM数据
      await _synCgmData();
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '_saveRealTimeValue error ex = ${e.toString()}');
    }
  }

  //获取到历史值结果,修正数据
  Future<void> _checkHistoricalResult(historyList) async {
    List<MeasurementData> historyData = historyList;
    EaglenosCgmOperator.instance.historicalDataAlgorithmFilter(historyData, state.bluetoothDevice?.bluetoothName ?? '',
        state.bluetoothDevice?.macAddress ?? '');
  }

  //刷新历史值
  Future<void> _refreshHistoryGlu(arg) async {
    if(state.sensorType == SensorType.EAGLENOS_TYPE) {
      state.mCgmDataList = await DBUtil().getEaglenosCgmDataList(state.cgmSN ?? '');
    } else {
      state.mCgmDataList = await DBUtil().getCgmDataList(state.cgmSN ?? '', HesiConstants.COMPLEMENT_CGM);
    }
    state.mCgmDataList.sort((cgmData1,cgmData2){
      return cgmData2.measureTime.compareTo(cgmData1.measureTime);
    });
    await refreshView();
    //同步CGM数据
    await _synCgmData();
  }

  //设备型号
  String parseMode() {
    if(state.sensorType == SensorType.LIBRE2_TYPE) {
      return '雅培 Libre2';
    } else if(state.sensorType == SensorType.EAGLENOS_TYPE) {
      return 'Eaglenos D115';
    } else if(state.sensorType == SensorType.LIBREH_TYPE) {
      return '雅培 LibreH';
    } else {
      return '';
    }
  }

  String parseModeType() {
    if(state.sensorType == SensorType.LIBRE2_TYPE) {
      return '辅理善瞬感';
    } else if(state.sensorType == SensorType.EAGLENOS_TYPE) {
      return '晶捷妙感';
    } else if(state.sensorType == SensorType.LIBREH_TYPE) {
      return '辅理善瞬感';
    } else {
      return '';
    }
  }

  Future<void> _eaglenosCgmFinish(arg) async {
    await LocalStorage.save(LocalStorageKey.EAGLENOS_BLE_NAME, '');
    await LocalStorage.save(LocalStorageKey.EAGLENOS_MAC_ADDRESS, '');
    final Map<String, String> deviceMap = {
      'bluetoothName': state.bluetoothDevice?.bluetoothName ?? '',
      'macAddress': state.bluetoothDevice?.macAddress ?? '',
    };
    BleChannel().disconnectCgmBle(deviceMap: deviceMap);
  }

  //佩戴结束, 断开Libre2连接,清空蓝牙信息
  Future<void> _disConnectLibre2() async {
    _libre2ReconnectScheduler.reset();
    BleChannel().stopConnectLibre2Timer();
    //释放Libre2
    String bluetoothName = await LocalStorage.get(LocalStorageKey.LIBRE2_BLE_NAME) ?? '';
    String macAddress = await LocalStorage.get(LocalStorageKey.LIBRE2_MAC_ADDRESS) ?? '';

    if (bluetoothName.isNotEmpty && macAddress.isNotEmpty) {
      final Map<String, String> deviceMap = {
        'bluetoothName': bluetoothName,
        'macAddress': macAddress,
      };
      await BleChannel().disconnectBle(deviceMap,isLibre2Device: true);
      await BleChannel().releaseLibre2Ble(deviceMap);

      await LocalStorage.save(LocalStorageKey.LIBRE2_BLE_NAME, '');
      await LocalStorage.save(LocalStorageKey.LIBRE2_AUTH_KEY, '');
      await LocalStorage.save(LocalStorageKey.LIBRE2_MAC_ADDRESS, '');
      await LocalStorage.save(LocalStorageKey.NFC_TAG_ID, '');
      await LocalStorage.save(LocalStorageKey.NFC_CALIBRATION, '');
    }
  }

  //佩戴结束, 断开Eaglenos连接,清空蓝牙信息
  Future<void> _disConnectEaglenos() async {
    await LocalStorage.save(LocalStorageKey.EAGLENOS_BLE_NAME, '');
    await LocalStorage.save(LocalStorageKey.EAGLENOS_MAC_ADDRESS, '');
    final Map<String, String> deviceMap = {
      'bluetoothName': state.bluetoothDevice?.bluetoothName ?? '',
      'macAddress': state.bluetoothDevice?.macAddress ?? '',
    };
    await BleChannel().disconnectCgmBle(deviceMap: deviceMap);
    await BleChannel().releaseCgmBle(deviceMap);
  }

}
