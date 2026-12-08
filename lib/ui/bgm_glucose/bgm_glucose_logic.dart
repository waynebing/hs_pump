import 'dart:async';
import 'dart:convert';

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
import 'package:ecare_health_flutter/entity/bgm_history_entity.dart';
import 'package:ecare_health_flutter/entity/blue_data_entity.dart';
import 'package:ecare_health_flutter/entity/bluetooth_device_entity.dart';
import 'package:ecare_health_flutter/entity/upload_bgm_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/math_utils.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';

import 'bgm_glucose_state.dart';

class BgmGlucoseLogic extends BaseGetxController {
  final String TAG = 'BgmGlucoseLogic';
  final BgmGlucoseState state = BgmGlucoseState();

  //定时器-获取血糖数据
  Timer? _bloodGlucoseTimer;

  @override
  void onInit() {
    super.onInit();
    setBusy();
    EventBus().on(EventBusName.ADD_BGM_REFRESH_PAGE, _addBGMRefreshView); // 手动录入血糖监听
    EventBus().on(EventBusName.REFRESH_GLU_LOGININFO, _getLoginInfo); //刷新登录患者信息
    EventBus().on(EventBusName.MEASURE_PERIOD_CHANGED, _periodRefresh); //更新时段
    EventBus().on(EventBusName.REFRESH_BGM_GLUCOSE, _refreshMeasureData); // 收到血糖数据: 更新页面,上传数据
  }

  //手动添加血糖, 刷新界面
  Future<void> _addBGMRefreshView(bgmData) async {
    //获取本地数据库血糖数据
    await _getLocalBGMList();
    update();
    if(state.mBGMDataList.isNotEmpty) {
      //手动添加的值
      BloodGlucoseRecordData addData = bgmData;
      //血糖列表中最后一条值
      BloodGlucoseRecordData lastData = state.mBGMDataList[0];
      if(addData.measureTime.compareTo(lastData.measureTime) >= 0) {
        state.isManualChangePeriod = false;
        state.glucoseRecordData = bgmData;
        state.measureTime = state.glucoseRecordData?.measureTime ?? '';
        state.glucosePeriod = state.glucoseRecordData?.measurePeriod ?? 'SJ';
        for (var index = 0; index < state.measurePeriodList.length; index++) {
          MeasurePeriodModelData period = state.measurePeriodList[index];
          if(state.glucosePeriod == period.measurePeriod) {
            state.glucosePeriodName = period.displayName;
            state.periodMin = period.minValue;
            state.periodMax = period.maxValue;
            break;
          }
        }
        parseGlucoseValue();
      }
    }
  }

  Future<void> _periodRefresh(arg) async {
    LogUtil().logE(tag: TAG, msg: '_periodRefresh');
    _getMeasurePeriod();
  }

  @override
  void onClose() {
    EventBus().off(EventBusName.ADD_BGM_REFRESH_PAGE,_addBGMRefreshView);
    EventBus().off(EventBusName.REFRESH_GLU_LOGININFO, _getLoginInfo);
    EventBus().off(EventBusName.MEASURE_PERIOD_CHANGED, _periodRefresh);
    EventBus().off(EventBusName.REFRESH_BGM_GLUCOSE, _refreshMeasureData);
    if(state.isBluetoothDevice) {
      unInitBluetoothEventBus();
    } else {
      stopBloodLipidTimer();
    }
    super.onClose();
  }

  // 停止定时任务
  void stopBloodLipidTimer() {
    _bloodGlucoseTimer?.cancel();
    _bloodGlucoseTimer = null;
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
      state.glucoseRecordData = null;
      state.glucoseColor = Colors.black;
      state.ringColor = COLOR_PRIMARY;
      state.glucoseValue = '-.-';
      state.measureTime = '';
    }
    await _getMeasurePeriod();
    await getBloodGlucoseHistoryData();
  }

  //监听亮屏, 刷新页面数据
  Future screenResumed() async{
    LogUtil().logE(tag: TAG, msg: 'screenResumed');
    getBloodGlucoseData();
    getBloodGlucoseHistoryData();
  }

  @override
  void onReady() async {
    super.onReady();
    //获取时段信息
    await _getMeasurePeriod();
    //获取患者信息
    state.patient = await DBUtil().getSinglePatient();
    //已绑定的生化分析仪信息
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
        } else {
          LogUtil().logE(tag: TAG, msg: 'onReady bluetooth device is unbind');
        }
      } else { //4G设备
        //APP的启动时间
        state.launcherTime = await LocalStorage.get(LocalStorageKey.LAUNCH_APP_TIME) ?? '';
        getBloodGlucoseData();
        //开启定时任务, 4G设备30秒一次获取最新的血糖数据
        _bloodGlucoseTimer = Timer.periodic(Duration(seconds: 30), (timer) {
          getBloodGlucoseData();
          getBloodGlucoseHistoryData();
        });
      }

      //获取历史血糖数据,用来显示趋势图
      getBloodGlucoseHistoryData();
    }
    setIdle();
  }

  //获取最新的一条血糖数据
  Future<void> getBloodGlucoseData() async {
    if(await  NetUtils.isNetWorkConnected()) {
      int patientId = state.patient?.patientId ?? -1;
      Map<String,dynamic> params = {};
      if(patientId != -1) {
        params['patientId'] = state.patient?.patientId;
      } else {
        params['equipmentSn'] = state.device?.deviceSN;
        params['startTime'] = state.device?.bindTime;
      }

      params['pageNum'] = state.latestPageNum;
      params['pageSize'] = state.latestPageSize;

      ResultBean ret = await HttpManager().post(CommonNetUrl.bloodGlucoseList, params: params);
      if (ret.isSuccess()) {
        BgmHistoryEntity bgmData = JsonConvert.fromJsonAsT<BgmHistoryEntity>(ret.content) ?? BgmHistoryEntity();
        List<BgmHistoryRows> bgmRows = bgmData.rows ?? [];
        if(bgmRows.isNotEmpty) {
          for (var bgmData in bgmRows) {
            if(state.launcherTime.isNotEmpty) {
              try {
                DateTime measureTime = DateTime.parse(bgmData.measureTime ?? '');
                DateTime launcherTime = DateTime.parse(state.launcherTime);
                if(measureTime.isBefore(launcherTime)) {
                  continue;
                }
              } catch (e) {
                LogUtil().logE(tag: TAG, msg: '_getBloodGlucoseData，ex = ${e.toString()}');
                continue;
              }
            }
            BloodGlucoseRecordData bloodGlucoseData = BloodGlucoseRecordData(
                measureTime: bgmData.measureTime ?? '',
                value: bgmData.measureValue,
                patientId: state.patient?.patientId ?? -1,
                isQc: false,
                dataSource: 0,
                measurePeriod: bgmData.measurePeriod ?? 'SJ',
                needUpload: false,
            );
            state.glucoseRecordData = bloodGlucoseData;
          }
          if(state.glucoseRecordData != null) {
            _refreshBGMView();
          }
        }
      }
    }
  }

  //获取血糖历史数据
  Future<void> getBloodGlucoseHistoryData() async {
    if(await  NetUtils.isNetWorkConnected()) {
      int patientId = state.patient?.patientId ?? -1;
      Map<String,dynamic> params = {};
      if(patientId != -1) {
        params['patientId'] = state.patient?.patientId;
      } else {
        params['equipmentSn'] = state.device?.deviceSN;
        params['startTime'] = state.device?.bindTime;
      }

      params['pageNum'] = state.pageNum;
      params['pageSize'] = state.pageSize;

      ResultBean ret = await HttpManager().post(CommonNetUrl.bloodGlucoseList, params: params);
      if (ret.isSuccess()) {
        BgmHistoryEntity bgmData = JsonConvert.fromJsonAsT<BgmHistoryEntity>(ret.content) ?? BgmHistoryEntity();
        List<BgmHistoryRows> bgmRows = bgmData.rows ?? [];
        if(bgmRows.isNotEmpty) {
          List<BloodGlucoseRecordCompanion> companionList = [];
          for (var bgmData in bgmRows) {
            BloodGlucoseRecordData bloodGlucoseData = BloodGlucoseRecordData(
              measureTime: bgmData.measureTime ?? '',
              value: bgmData.measureValue,
              patientId: state.patient?.patientId ?? -1,
              isQc: false,
              dataSource: 0,
              measurePeriod: bgmData.measurePeriod ?? 'SJ',
              needUpload: false,
              deviceSN: patientId == -1 ? state.device?.deviceSN : null
            );
            BloodGlucoseRecordCompanion companion = bloodGlucoseData.toCompanion(false);
            companionList.add(companion);
          }
          await DBUtil().insertBGMDataList(companionList, state.patient?.patientId ?? -1);
          await _getLocalBGMList();
          update();
        } else {
          //获取本地数据库血糖数据
          await _getLocalBGMList();
          update();
        }
      } else {
        //获取本地数据库血糖数据
        await _getLocalBGMList();
        update();
      }
    } else {
      //获取本地数据库血糖数据
      await _getLocalBGMList();
      update();
    }
  }

  Future _getLocalBGMList() async {
    int patientId = state.patient?.patientId ?? -1;
    if(patientId == -1) {
      state.mBGMDataList = await DBUtil().getGlucoseRecord(patientId,deviceSN: state.device?.deviceSN);
    } else {
      state.mBGMDataList = await DBUtil().getGlucoseRecord(patientId);
    }
    state.mBGMDataList.sort((bgm1, bgm2) {
      return bgm2.measureTime.compareTo(bgm1.measureTime);
    });
  }

  void _refreshBGMView() {
    state.glucosePeriod = state.glucoseRecordData?.measurePeriod ?? 'SJ';
    state.measureTime = state.glucoseRecordData?.measureTime ?? '';
    for (var index = 0; index < state.measurePeriodList.length; index++) {
      MeasurePeriodModelData period = state.measurePeriodList[index];
      if(state.glucosePeriod == period.measurePeriod) {
        state.glucosePeriodName = period.displayName;
        state.periodMin = period.minValue;
        state.periodMax = period.maxValue;
        break;
      }
    }
    parseGlucoseValue();
  }

  void initBluetoothEventBus() {
    //蓝牙设备连接状态通知
    EventBus().on(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE, _deviceStateChange);
    EventBus().on(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE_OFF, _refreshDeviceState);
  }

  void unInitBluetoothEventBus() {
    EventBus().off(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE, _deviceStateChange);
    EventBus().off(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE_OFF, _refreshDeviceState);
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

  //解析测量结果
  Future<void> _refreshMeasureData(data) async {
    BleDataEntity bleData = data;
    state.measureTime = bleData.measureTime ?? MyDateUtil.formatyDateMdHmss(DateTime.now());
    //如果不是手动改变时段, 自动匹配时段
    if(!state.isManualChangePeriod) {
      await _getMeasurePeriod();
    }
    BloodGlucoseRecordData glucoseRecordData = BloodGlucoseRecordData(
      isQc: bleData.isQC ?? false,
      index: bleData.index,
      measureTime: state.measureTime,
      deviceSN: state.mDeviceSn,
      patientId: state.patient?.patientId ?? -1,
      value: bleData.value,
      dataSource: 2,
      measurePeriod: state.glucosePeriod,
      needUpload: true,
    );
    BloodGlucoseRecordCompanion companion = glucoseRecordData.toCompanion(false);
    //保存血糖测量结果
    await DBUtil().insertBloodGlucoseRecord(companion);
    state.isManualChangePeriod = false;
    //获取血糖历史数据,刷新趋势图
    _getLocalBGMList();
    //刷新血糖显示值
    state.glucoseRecordData = glucoseRecordData;
    parseGlucoseValue();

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
  }

  //血糖测量值与颜色
  void parseGlucoseValue() {
    var formatter = NumberFormat('0.0');
    double? glucoseValue = state.glucoseRecordData?.value;
    if (glucoseValue == AnalyzerValue.GLUCOSE_KETONE_MEASURE_LO) {
      state.glucoseColor = COLOR_E93C3C;
      state.glucoseValue = AnalyzerValue.LO;
      state.ringColor = COLOR_E93C3C;
    } else if (glucoseValue == AnalyzerValue.GLUCOSE_KETONE_MEASURE_HI) {
      state.glucoseColor = COLOR_FFB90F;
      state.glucoseValue = AnalyzerValue.HI;
      state.ringColor = COLOR_FFB90F;
    } else {
      state.glucoseValue = formatter.format(glucoseValue);

      int result = HesiMathUtils.glucoseResultJudgment(
          state.glucosePeriod, glucoseValue ?? 0, state.measurePeriodList);
      if (result == 1) {
        //偏低
        state.glucoseColor = COLOR_E93C3C;
        state.ringColor = COLOR_E93C3C;
      } else if (result == 2) {
        //偏高
        state.glucoseColor = COLOR_FFB90F;
        state.ringColor = COLOR_FFB90F;
      } else {
        //正常
        state.glucoseColor = Colors.black;
        state.ringColor = COLOR_PRIMARY;
      }
    }
    update();
  }

  static const double _bgmLowThreshold = 4.4;
  static const double _bgmHighThreshold = 10.0;

  static bool _isBgmThresholdY(double value, double target) =>
      (value - target).abs() < 0.001;

  //绘制血糖趋势图
  LineChartData glucoseData() {
    //获取30天之内的数据
    List<BloodGlucoseRecordData> recentList = getRecentMonthHoursData(state.mBGMDataList);
    return LineChartData(
      lineTouchData: const LineTouchData(enabled: false),
      gridData: FlGridData(
        show: true,
        drawHorizontalLine: true,
        drawVerticalLine: true,
        verticalInterval: 5,
        horizontalInterval: 0.1,
        checkToShowHorizontalLine: (double value) =>
            _isBgmThresholdY(value, _bgmLowThreshold) ||
            _isBgmThresholdY(value, _bgmHighThreshold),
        getDrawingHorizontalLine: (_) => const FlLine(
          color: COLOR_D0D0D0,
          strokeWidth: 1,
          dashArray: [3, 4],
        ),
        getDrawingVerticalLine: (value) {
          return const FlLine(
            color: COLOR_EBEDF0,
            strokeWidth: 1,
          );
        },
      ),
      titlesData: FlTitlesData(
        show: true,
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 18,
            getTitlesWidget: bottomTitleWidgets,
            interval: 5,
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            getTitlesWidget: leftTitleWidgets,
            reservedSize: 20,
            interval: state.intervalY,
          ),
        ),
        topTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
      ),
      borderData: FlBorderData(
        show: true,
        border: Border.all(color: COLOR_E0E2E5),
      ),
      minX: 0,
      maxX: 30,
      minY: 0,
      maxY: state.maxY,
      lineBarsData: [
        LineChartBarData(
          spots: _lineChartData(recentList),
          isCurved: true,
          curveSmoothness: 0,
          color: COLOR_PRIMARY,
          barWidth: 1,
          isStrokeCapRound: true,
          dotData: const FlDotData(
            show: false,
          ),
        ),
      ],
      extraLinesData: ExtraLinesData(
        extraLinesOnTop: true,
        horizontalLines: [
          HorizontalLine(
            y: _bgmHighThreshold,
            color: Colors.transparent,
            strokeWidth: 0,
            label: HorizontalLineLabel(
              show: true,
              alignment: Alignment.topRight,
              padding: EdgeInsets.only(right: 5.w, bottom: 5.w),
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_10,
                color: COLOR_FF7D17,
              ),
              labelResolver: (line) => '${line.y}',
            ),
          ),
          HorizontalLine(
            y: _bgmLowThreshold,
            color: Colors.transparent,
            strokeWidth: 0,
            label: HorizontalLineLabel(
              show: true,
              alignment: Alignment.bottomRight,
              padding: EdgeInsets.only(right: 5.w, top: 5.w),
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_10,
                color: COLOR_FF645D,
              ),
              labelResolver: (line) => '${line.y}',
            ),
          ),
        ],
      ),
      rangeAnnotations: RangeAnnotations(
        horizontalRangeAnnotations: [
          HorizontalRangeAnnotation(
            y1: _bgmLowThreshold,
            y2: _bgmHighThreshold,
            color: COLOR_PRIMARY.withOpacity(0.04),
          ),
        ],
      ),
    );
  }

  Widget bottomTitleWidgets(double value, TitleMeta meta) {
    var style = TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_10,color: COLOR_999999);
    DateTime now = DateTime.now();

    Widget text;
    switch (value.toInt()) {
      case 0:
        String thirtyDays = MyDateUtil.formatyDateMdHmss(now.subtract(Duration(days: 30)));
        text = Text(MyDateUtil.dateToMD(thirtyDays), style: style);
        break;
      case 5:
        text = Text('', style: style);
        break;
      case 10:
        String twentyDays = MyDateUtil.formatyDateMdHmss(now.subtract(Duration(days: 20)));
        text = Text(MyDateUtil.dateToMD(twentyDays), style: style);
        break;
      case 15:
        text = Text('', style: style);
        break;
      case 20:
        String tenDays = MyDateUtil.formatyDateMdHmss(now.subtract(Duration(days: 10)));
        text = Text(MyDateUtil.dateToMD(tenDays), style: style);
        break;
      case 25:
        text = Text('', style: style);
        break;
      case 30:
        String nowDays = MyDateUtil.formatyDateMdHmss(now);
        text = Text(MyDateUtil.dateToMD(nowDays), style: style);
        break;
      default:
        text = Text('', style: style);
        break;
    }

    return SideTitleWidget(
      meta: meta,
      space: 4,
      child: text,
    );
  }

  Widget leftTitleWidgets(double value, TitleMeta meta) {
    var style = TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_10, color: COLOR_999999);
    Widget text = Text('${value.toInt()}', style: style);
    return SideTitleWidget(
      meta: meta,
      space: 4,
      child: text,
    );
  }

  List<FlSpot> _lineChartData(List<BloodGlucoseRecordData> recentList) {
    List<FlSpot> spotList = [];
    int totalSize = 0;
    if (recentList.length > 8640) {
      totalSize = 8640;
    } else {
      totalSize = recentList.length;
    }
    for (int i = 0; i < totalSize; i++) {
      DateTime measureDate = DateTime.parse(recentList[i].measureTime);
      DateTime now = DateTime.now();
      DateTime today = DateTime(now.year, now.month, now.day);
      DateTime measureDay = DateTime(measureDate.year, measureDate.month, measureDate.day);
      int timeDifference = today.difference(measureDay).inDays;
      if(timeDifference <= 30) {
        int endIndex = timeDifference < 0 ? 30 : 30 - timeDifference;
        FlSpot flSpot = FlSpot(endIndex.toDouble(), recentList[i].value ?? 0);
        spotList.add(flSpot);
      }
    }
    return spotList;
  }

  //筛选出30天内的数据
  List<BloodGlucoseRecordData> getRecentMonthHoursData(List<BloodGlucoseRecordData> bgmDataList) {
    List<BloodGlucoseRecordData> recentData = [];
    DateTime now = DateTime.now();
    DateTime monthAgo = now.subtract(Duration(days: 30)).copyWith(hour: 0, minute: 0, second: 0, millisecond: 0, microsecond: 0);

    // 先筛选出30天内的数据
    List<BloodGlucoseRecordData> filteredData = [];
    for (var data in bgmDataList) {
      try {
        DateTime measureTime = DateTime.parse(data.measureTime);
        if (measureTime.isAfter(monthAgo) && measureTime.isBefore(now)) {
          filteredData.add(data);
        }
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: 'getRecentMonthHoursData error $e');
      }
    }

    filteredData.sort((data1, data2) {
      return data2.measureTime.compareTo(data1.measureTime);
    });

    double maxValue = 0;
    Map<String, BloodGlucoseRecordData> glucoseDataMap = {};
    for (var data in filteredData) {
      try {
        if((data.value ?? 0) != AnalyzerValue.GLUCOSE_KETONE_MEASURE_HI
            && (data.value ?? 0) != AnalyzerValue.GLUCOSE_KETONE_MEASURE_LO) {
          //血糖最大值
          if((data.value ?? 0) > maxValue) {
            maxValue = (data.value ?? 0);
          }

          if (!glucoseDataMap.containsKey(data.measureTime)) {
            glucoseDataMap[data.measureTime] = data;
          }
        }
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: 'getRecentMonthHoursData error processing data $e');
      }
    }

    //计算纵坐标最大值和间隔
    if((maxValue.ceil()) < 25) {
      state.maxY = 25;
      state.intervalY = 5;
    } else {
      if ((maxValue.ceil()) % 5 == 0) {
        state.maxY = (maxValue.ceil()) + 5;
      } else {
        state.maxY = (maxValue/5).ceil() * 5;
      }
      state.intervalY = 5;
    }

    // 将Map中的数据转为List
    recentData = glucoseDataMap.values.toList();
    return recentData;
  }

  Future<void> _getMeasurePeriod() async {
    state.measurePeriodList = await DBUtil().getMeasurePeriod();
    int initialIndex = 0;
    MeasurePeriodModelData? matchPeriod;
    for (var index = 0; index < state.measurePeriodList.length; index++) {
      DateTime now = DateTime.now();
      MeasurePeriodModelData period = state.measurePeriodList[index];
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
            initialIndex = index;
            break;
          }
        } else {
          if(now.isAfter(startDate) && now.isBefore(endDate)) {
            matchPeriod = period;
            initialIndex = index;
            break;
          }
        }
      } catch (e) {
        LogUtil().logE(tag: TAG, msg: '_getMeasurePeriod ex = ${e.toString()}');
      }
    }

    if(matchPeriod == null) {
      state.glucosePeriod = 'SJ';
      for (var index = 0; index < state.measurePeriodList.length; index++) {
        MeasurePeriodModelData period = state.measurePeriodList[index];
        if(state.glucosePeriod == period.measurePeriod) {
          state.glucosePeriodName = period.displayName;
          state.periodMin = period.minValue;
          state.periodMax = period.maxValue;
          initialIndex = index;
          break;
        }
      }
    } else {
      state.glucosePeriod = matchPeriod.measurePeriod;
      state.glucosePeriodName = matchPeriod.displayName;
      state.periodMin = matchPeriod.minValue;
      state.periodMax = matchPeriod.maxValue;
    }
    state.selectPeriodIndex = initialIndex;
    LogUtil().logE(tag: TAG,
        msg: 'glucosePeriod=${state.glucosePeriodName}( ${state.glucosePeriod}), range(${state.periodMin} ~ ${state.periodMax})');
    update();
  }

  /// 根据血糖值映射外环 progress（0~1），范围 0.6 ~ 33.3 mmol/L。
  double parseGlucoseProgress() {
    const double min = 0.6;
    const double max = 33.3;
    final double? glucoseValue = state.glucoseRecordData?.value;
    if (glucoseValue == null) {
      return 0;
    }
    if (glucoseValue == AnalyzerValue.GLUCOSE_KETONE_MEASURE_LO) {
      return 0;
    }
    if (glucoseValue == AnalyzerValue.GLUCOSE_KETONE_MEASURE_HI) {
      return 1;
    }
    final double clamped = glucoseValue.clamp(min, max);
    return (clamped - min) / (max - min);
  }

}
