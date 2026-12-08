import 'dart:async';

import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/entity/pump_data_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/common/storage/pump_bind_time_helper.dart';
import 'package:ecare_health_flutter/ui/data_page/data_logic.dart';
import 'package:ecare_health_flutter/ui/data_page/data_state.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/utouch_insulin_pump_chart.dart';
import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_connection_coordinator.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_sn_bind_coordinator.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_sn_local_bind.dart';
import 'package:ecare_health_flutter/pump/utouch/alarm/pump_alarm_display.dart';
import 'package:ecare_health_flutter/pump/utouch/storage/pump_alarm_status_store.dart';
import 'package:ecare_health_flutter/pump/utouch/storage/pump_runtime_pause_store.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_widget/custom_dialog.dart';
import 'package:ecare_health_flutter/pump/utouch/compose/pump_basal_segment_record_persist.dart';
import 'package:ecare_health_flutter/pump/utouch/utouch_pump_service.dart';
import 'package:ecare_health_flutter/pump/utouch/status/pump_basal_segment_live_rate.dart';
import 'package:ecare_health_flutter/pump/utouch/status/pump_status_uploader.dart';
import 'package:ecare_health_flutter/pump/utouch/storage/pump_live_status_store.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';
import 'package:ecare_health_flutter/utils/cgm_wearing_status_utils.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:get/get.dart' as getx;
import 'package:intl/intl.dart';

import 'utouch_insulin_pump_state.dart';

class UtouchInsulinPumpLogic extends BaseGetxController {
  static const String tag = 'UtouchInsulinPumpLogic';
  final UtouchInsulinPumpState state = UtouchInsulinPumpState();
  final DataState dataState = getx.Get.find<DataLogic>().state;
  Timer? _glucoseTimeRefreshTimer;

  @override
  void onInit() {
    super.onInit();
    EventBus().on(EventBusName.REFRESH_DATA_PAGE, _onRefreshPage);
    EventBus().on(EventBusName.UTOUCH_PUMP_DATA_REFRESH, _onRefreshPage);
    EventBus().on(EventBusName.REFRESH_CGM_LOCAL_DATA, _onCgmLocalDataChanged);
    if (UtouchPumpChannel.instance.isNativeSupported) {
      UtouchPumpConnectionCoordinator.instance.addListener(_onPumpEvent);
    }
  }

  @override
  void onClose() {
    _stopGlucoseTimeRefreshTimer();
    EventBus().off(EventBusName.REFRESH_DATA_PAGE, _onRefreshPage);
    EventBus().off(EventBusName.UTOUCH_PUMP_DATA_REFRESH, _onRefreshPage);
    EventBus().off(EventBusName.REFRESH_CGM_LOCAL_DATA, _onCgmLocalDataChanged);
    UtouchPumpConnectionCoordinator.instance.removeListener(_onPumpEvent);
    super.onClose();
  }

  /// 从本地 DB / 缓存刷新展示（不触发 BLE 连接）。
  Future<void> refreshLocalDisplay() async {
    await _loadBoundDevice();
    await loadLocalData();
    await loadCgmData();
    _prepareDisplayMetrics();
    update();
  }

  Future<void> onPageVisible() async {
    await refreshLocalDisplay();
    await _ensureBleConnected();
    _startGlucoseTimeRefreshTimer();
  }

  UtouchInsulinPumpChart get chart => UtouchInsulinPumpChart(state);

  Future<void> onPageHidden() async {
    _stopGlucoseTimeRefreshTimer();
    // 离开泵页：停止 SN 占位搜连，避免后台一直扫；再进入会重新 startIfPendingNeeded。
    await UtouchPumpSnBindCoordinator.instance.pauseOnPageHidden();
  }

  /// CGM 本地数据更新：刷新图谱曲线与最新血糖（「X分钟前」仍由定时器驱动）。
  Future<void> _onCgmLocalDataChanged(dynamic _) async {
    await loadCgmData();
    _prepareDisplayMetrics();
    update();
  }

  Future _onRefreshPage(dynamic _) async {
    await _loadBoundDevice();
    await loadLocalData();
    await loadCgmData();
    await _syncBleConnectedState();
    if (!UtouchPumpService.instance.syncRunner.isRunning) {
      state.syncing = false;
    }
    _prepareDisplayMetrics();
    update();
  }

  /// 从 DB 加载 CGM 列表与实时点，供图谱曲线与「最新血糖」共用。
  Future<void> loadCgmData() async {
    state.patient = await DBUtil().getSinglePatient();
    state.cgmSN = state.patient?.cgmSn;
    if (state.cgmSN != null && state.cgmSN!.isNotEmpty) {
      if (state.patient?.sensorType == SensorType.EAGLENOS_TYPE) {
        state.mCgmDataList =
            await DBUtil().getEaglenosCgmDataList(state.cgmSN!);
      } else {
        state.mCgmDataList = await DBUtil().getCgmDataList(
          state.cgmSN!,
          HesiConstants.COMPLEMENT_CGM,
        );
      }
      state.mRealTimeData = await DBUtil().getRealtimeData(state.cgmSN!);
    } else {
      state.mCgmDataList = [];
      state.mRealTimeData = null;
    }
  }

  static const List<int> chartHourOptions = [3, 6, 12, 24];

  void onChartHourSelected(int hours) {
    state.chartHours = hours;
    _prepareDisplayMetrics();
    update();
  }

  void toggleGlucoseChartVisible() {
    state.showGlucoseChart = !state.showGlucoseChart;
    update();
  }

  void toggleBasalChartVisible() {
    state.showBasalChart = !state.showBasalChart;
    update();
  }

  void toggleBolusChartVisible() {
    state.showBolusChart = !state.showBolusChart;
    update();
  }

  void _prepareDisplayMetrics() {
    UtouchInsulinPumpChart.resolveRecentBolus(state);
    UtouchInsulinPumpChart.prepareAxis(state);
  }

  Future<void> _loadBoundDevice() async {
    final all = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_PUMP);
    state.mDeviceList = all.where(UtouchPumpHelper.isUtouchPump).toList();
    if (state.mDeviceList.isEmpty) {
      state.pumpSn = '';
      state.pumpMac = '';
      state.bleConnected = false;
      return;
    }
    final device = state.mDeviceList.first;
    final bool active = device.status == '1' ||
        UtouchPumpSnLocalBind.isPendingSnBind(device);
    if (active) {
      state.pumpSn = UtouchPumpHelper.resolveStorageSn(device);
      state.pumpMac = device.deviceMac ?? '';
    } else {
      state.pumpSn = '';
      state.pumpMac = '';
      state.bleConnected = false;
    }
  }

  /// 未绑定或配对码被拒（「我的设备」已隐藏）：清空界面展示，不删 SQLite 泵历史。
  void _clearDisplayForNoBoundPump() {
    state.pumpData = null;
    state.pumpBaseInfo = PumpDataPumpBaseInfo();
    state.currentBasal = -1;
    state.lastBolusDose = -1;
    state.lastBolusMeasureTime = '';
    state.alarmWarnText = '';
    state.alarmUrgent = false;
    state.deliveryPaused = false;
    state.infusionControlPending = false;
    state.syncing = false;
    state.insulinMaxY = 10;
    state.insulinIntervalY = 2;
  }

  Future<void> loadLocalData() async {
    if (state.pumpSn.isEmpty && state.pumpMac.isEmpty) {
      _clearDisplayForNoBoundPump();
      update();
      return;
    }
    final bound =
        state.mDeviceList.isNotEmpty ? state.mDeviceList.first : null;
    if (bound != null &&
        bound.status == '1' &&
        !await UtouchPumpHelper.shouldDisplayPumpData(bound)) {
      _clearDisplayForNoBoundPump();
      update();
      return;
    }
    state.pumpData = PumpDataEntity();
    final pumpData = await DBUtil().getPumpBaseInfo(state.pumpSn);
    if (pumpData != null) {
      state.pumpBaseInfo = PumpDataPumpBaseInfo()
        ..pumpSN = pumpData.pumpSN
        ..pumpBattery = pumpData.pumpBattery
        ..pumpTime = pumpData.pumpTime
        ..pumpRemainingDosage = pumpData.pumpRemainingDosage
        ..pumpStatus = pumpData.pumpStatus;
    } else {
      state.pumpBaseInfo = PumpDataPumpBaseInfo();
    }
    await _applyBasicStatusMetricsToDisplay();
    state.pumpData?.pumpBaseInfo = state.pumpBaseInfo;
    await PumpBasalSegmentRecordPersist.reconcileStoredOverlaps(state.pumpSn);
    final basalList = await _pumpBasalAfterBind(state.pumpSn);
    final bolusList = await _pumpBolusAfterBind(state.pumpSn);
    state.pumpData?.pumpBasal = basalList
        .map((e) => PumpDataPumpBasal()
          ..startTime = e.startTime
          ..endTime = e.endTime
          ..baseRate = insulinDoseValue(e.baseRate) ?? e.baseRate)
        .toList()
      ..sort((a, b) {
        final sa = PumpDateUtils.parseRecordEpochMs(a.startTime);
        final sb = PumpDateUtils.parseRecordEpochMs(b.startTime);
        return sa.compareTo(sb);
      });
    state.pumpData?.pumpBolus = bolusList
        .map((e) => PumpDataPumpBolus()
          ..measureTime = e.measureTime
          ..measureEndTime = e.measureEndTime
          ..dose = insulinDoseValue(e.dose) ?? e.dose)
        .toList();
    _prepareDisplayMetrics();
    final alarmLevels = await PumpAlarmStatusStore.readAllLevels(state.pumpSn);
    state.alarmWarnText =
        PumpAlarmDisplay.formatPrimaryMessageFromLevels(alarmLevels);
    state.alarmUrgent =
        PumpAlarmDisplay.isPrimaryUrgentFromLevels(alarmLevels);
    state.deliveryPaused = await _resolveDeliveryPaused();
    update();
  }

  Future<List<PumpBasalRecord>> _pumpBasalAfterBind(String pumpSn) async {
    final rows = await DBUtil().getPumpBasal(pumpSn);
    final bindMs = await PumpBindTimeHelper.resolveBindTimeMs(pumpSn);
    if (bindMs <= 0) {
      return rows;
    }
    return rows
        .where(
          (row) => PumpBindTimeHelper.isBasalSegmentVisibleAfterBind(
            bindMs,
            PumpDateUtils.parseRecordEpochMs(row.endTime),
          ),
        )
        .toList();
  }

  Future<List<PumpBolusRecord>> _pumpBolusAfterBind(String pumpSn) async {
    final rows = await DBUtil().getPumpBolus(pumpSn);
    final bindMs = await PumpBindTimeHelper.resolveBindTimeMs(pumpSn);
    if (bindMs <= 0) {
      return rows;
    }
    return rows
        .where(
          (row) => PumpBindTimeHelper.isBolusVisibleAfterBind(
            bindMs,
            PumpDateUtils.parseRecordEpochMs(row.measureTime),
          ),
        )
        .toList();
  }

  /// 暂停态：优先 runtime store，其次 BLE 缓存的 0x0303，再次 pumpBaseInfo。
  Future<bool> _resolveDeliveryPaused() async {
    if (state.pumpSn.isEmpty) {
      return false;
    }
    if (await PumpRuntimePauseStore.isPaused(state.pumpSn)) {
      return true;
    }
    final delivery = await PumpLiveStatusStore.getDeliveryStatus(state.pumpSn);
    if (delivery?.paused == true) {
      return true;
    }
    final status = state.pumpBaseInfo.pumpStatus;
    return status != null && status == PumpState.PAUSE;
  }

  String deviceDisplayName() {
    // if (state.mDeviceList.isNotEmpty) {
    //   final name = state.mDeviceList.first.deviceName ?? '';
    //   if (name.isNotEmpty) return name;
    //   final sn = state.mDeviceList.first.deviceSN;
    //   if (sn.isNotEmpty) return sn;
    // }
    return UtouchPumpHelper.defaultEquipmentName;
  }

  String parseWarnText() {
    return state.alarmWarnText;
  }

  bool isAlarmUrgent() => state.alarmUrgent;

  static const int _insulinDisplayFractionDigits = 1;

  /// 基础率 / 大剂量界面展示：与 [InsulinDosageFormat.forDoseDisplay] 一致。
  static String insulinDoseDisplay(num value) =>
      InsulinDosageFormat.forDoseDisplay(value);

  static double? insulinDoseValue(num? value) {
    if (value == null) {
      return null;
    }
    return InsulinDosageFormat.toStorageDouble(value);
  }

  String formatMetric(double value, {int? fractionDigits}) {
    if (value < 0) return '--';
    final digits = fractionDigits ?? _insulinDisplayFractionDigits;
    if (digits == 0) {
      return NumberFormat('0').format(value);
    }
    return InsulinDosageFormat.forMetricDisplay(value, fractionDigits: digits);
  }

  String basalRateText() {
    if (isPumpPaused() || state.currentBasal < 0) return '--';
    return InsulinDosageFormat.forCurrentBasalDisplay(state.currentBasal);
  }

  String lastBolusText() {
    if (state.lastBolusDose < 0) return '--';
    return insulinDoseDisplay(state.lastBolusDose);
  }

  String lastBolusTimeText() {
    final raw = state.lastBolusMeasureTime.trim();
    if (raw.isEmpty) {
      return '';
    }
    final time = DateTime.tryParse(raw);
    if (time == null) {
      return '';
    }
    final local = time.isUtc ? time.toLocal() : time;
    final elapsed = DateTime.now().difference(local);
    if (!elapsed.isNegative && elapsed < const Duration(hours: 24)) {
      return DateFormat('HH:mm').format(local);
    }
    return DateFormat('MM:dd HH:mm').format(local);
  }

  String remainingText() => formatMetric(
        state.pumpBaseInfo.pumpRemainingDosage ?? -1,
        fractionDigits: _insulinDisplayFractionDigits,
      );

  String latestGlucoseText() {
    if (!shouldShowLatestGlucose()) {
      return '--';
    }
    final reading = _latestCgmReading();
    if (reading == null || !_isLatestGlucoseWithin24Hours(reading)) {
      return '--';
    }
    final value = reading.value;
    if (value < LibreHConstant.LO_VALUE) return LibreHConstant.LO;
    if (value > LibreHConstant.HI_VALUE) return LibreHConstant.HI;
    if (value <= 0) return '--';
    return value.toStringAsFixed(1);
  }

  /// 是否展示「最新血糖」行：24h 内有数据；或 CGM 佩戴中（24h 内无数据时仍显示 --）。
  /// 佩戴已结束且 24h 内无数据时不展示。
  bool shouldShowLatestGlucose() {
    final reading = _latestCgmReading();
    if (reading != null && _isLatestGlucoseWithin24Hours(reading)) {
      return true;
    }
    return CgmWearingStatusUtils.isActiveForLiveGlucose(state.patient);
  }

  /// 对齐 cgm_dev LibreGlucoseFragment.formatGlucoseTimeAgo，展示为 (N分钟前)。
  /// 5 分钟内不展示时间；仅 24h 内有有效读数时展示时间。
  String latestGlucoseTimeAgoText() {
    if (!shouldShowLatestGlucose()) {
      return '';
    }
    final reading = _latestCgmReading();
    if (reading == null ||
        !_isLatestGlucoseWithin24Hours(reading) ||
        reading.value <= 0) {
      return '';
    }
    final diffSeconds = _latestGlucoseDiffSeconds(reading);
    if (diffSeconds == null) {
      return '';
    }
    final diffMinutes = diffSeconds ~/ 60;
    if (diffMinutes <= 5) {
      return '';
    }
    final String timeDiff;
    if (diffMinutes < 60) {
      timeDiff = '$diffMinutes分钟前';
    } else {
      timeDiff = '${diffMinutes ~/ 60}小时前';
    }
    return '($timeDiff)';
  }

  bool _isLatestGlucoseWithin24Hours(CgmDataData reading) {
    final diffSeconds = _latestGlucoseDiffSeconds(reading);
    if (diffSeconds == null) {
      return false;
    }
    return diffSeconds < 24 * 3600;
  }

  int? _latestGlucoseDiffSeconds(CgmDataData reading) {
    final measureTime = reading.measureTime.trim();
    if (measureTime.isEmpty) {
      return null;
    }
    final measuredAt = DateTime.tryParse(measureTime);
    if (measuredAt == null) {
      return null;
    }
    final local = measuredAt.isUtc ? measuredAt.toLocal() : measuredAt;
    return MyDateUtil.calculateTimeDiffSecond(local, DateTime.now());
  }

  void _startGlucoseTimeRefreshTimer() {
    _stopGlucoseTimeRefreshTimer();
    _glucoseTimeRefreshTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      unawaited(_refreshLiveBasalRateDisplay());
      if (!shouldShowLatestGlucose()) {
        return;
      }
      if (_latestCgmReading() == null) {
        update();
        return;
      }
      update();
    });
  }

  void _stopGlucoseTimeRefreshTimer() {
    _glucoseTimeRefreshTimer?.cancel();
    _glucoseTimeRefreshTimer = null;
  }

  /// 从 §0x0A02 live 缓存刷新电量/药量；当前基础率由 §0x02B3 分段状态解析。
  Future<void> _applyBasicStatusMetricsToDisplay() async {
    if (state.pumpSn.isEmpty) {
      state.currentBasal = -1;
      return;
    }
    final basic = await PumpLiveStatusStore.getBasicStatus(state.pumpSn);
    if (basic != null) {
      if (basic.batteryPercent >= 0) {
        state.pumpBaseInfo.pumpBattery = basic.batteryPercent.toDouble();
      }
      if (basic.insulinRemainUnits >= 0) {
        state.pumpBaseInfo.pumpRemainingDosage =
            InsulinDosageFormat.toRemainingStorageDouble(
                  basic.insulinRemainUnits,
                ) ??
                basic.insulinRemainUnits;
      }
    }
    var displayBasal = await PumpBasalSegmentLiveRate.resolveDisplayRateForPump(
      state.pumpSn,
    );
    state.currentBasal =
        displayBasal >= 0 ? insulinDoseValue(displayBasal) ?? displayBasal : -1;
  }

  /// 定时刷新基本状态指标（药量/电量/当前基础率）。
  Future<void> _refreshLiveBasalRateDisplay() async {
    if (state.pumpSn.isEmpty) {
      return;
    }
    final prevBattery = state.pumpBaseInfo.pumpBattery;
    final prevRemaining = state.pumpBaseInfo.pumpRemainingDosage;
    final previousBasal = state.currentBasal;
    await _applyBasicStatusMetricsToDisplay();
    if (state.currentBasal != previousBasal &&
        state.pumpSn.isNotEmpty &&
        state.pumpMac.isNotEmpty &&
        previousBasal >= 0 &&
        state.currentBasal >= 0 &&
        await UtouchPumpChannel.instance.isSessionReady()) {
      unawaited(
        PumpStatusUploader.onBasalSegmentLiveRate(
          pumpSn: state.pumpSn,
          pumpMac: state.pumpMac,
        ),
      );
    }
    if (state.currentBasal == previousBasal &&
        state.pumpBaseInfo.pumpBattery == prevBattery &&
        state.pumpBaseInfo.pumpRemainingDosage == prevRemaining) {
      return;
    }
    update();
  }

  CgmDataData? _latestCgmReading() {
    if (state.mRealTimeData != null) {
      return state.mRealTimeData;
    }
    if (state.mCgmDataList.isEmpty) return null;
    CgmDataData? latest;
    DateTime? latestTime;
    for (final item in state.mCgmDataList) {
      final t = DateTime.tryParse(item.measureTime);
      if (t == null) continue;
      if (latestTime == null || t.isAfter(latestTime)) {
        latestTime = t;
        latest = item;
      }
    }
    return latest;
  }

  String batteryText() {
    final v = state.pumpBaseInfo.pumpBattery;
    if (v == null || v < 0) return '--';
    return v.toStringAsFixed(0);
  }

  String batteryIconAsset() {
    final v = state.pumpBaseInfo.pumpBattery;
    if (v == null || v < 0) {
      return ImageConfig.imgPumpBattery25;
    }
    if (v > 75) {
      return ImageConfig.imgPumpBattery100;
    }
    if (v > 50) {
      return ImageConfig.imgPumpBattery75;
    }
    if (v > 25) {
      return ImageConfig.imgPumpBattery50;
    }
    return ImageConfig.imgPumpBattery25;
  }

  bool isPumpPaused() => state.deliveryPaused;

  Future<void> togglePumpInfusion() async {
    if (state.infusionControlPending) {
      return;
    }
    if (state.pumpSn.isEmpty) {
      ToastUtil.showToast('未绑定胰岛素泵');
      return;
    }
    if (!state.bleConnected) {
      ToastUtil.showToast('蓝牙已断开, 请连接后再试');
      return;
    }
    final pause = !isPumpPaused();
    getx.Get.dialog(
      AlertSingleBtnDialog.defaultStyle(
        title: '提示',
        content: pause ? '确定暂停所有输注?' : '确定恢复标准基础率输注?',
        ok: '确定',
        cancel: '取消',
        onOkTap: () => _executePumpInfusionControl(pause: pause),
      ),
      barrierDismissible: false,
    );
  }

  Future<void> _executePumpInfusionControl({required bool pause}) async {
    if (state.infusionControlPending) {
      return;
    }
    if (UtouchPumpService.instance.isIncrementalSyncRunning) {
      ToastUtil.showToast('正在同步胰岛素泵数据，请稍候');
      return;
    }
    state.infusionControlPending = true;
    update();
    try {
      final result = await UtouchPumpService.instance.controlInfusion(
        pause: pause,
      );
      if (result == null) {
        ToastUtil.showToast('泵未响应，请确认连接后重试');
        return;
      }
      if (!result.accepted) {
        final message = result.errorMessage;
        ToastUtil.showToast(
          message.isNotEmpty ? message : '泵无法执行该操作',
        );
        await loadLocalData();
        return;
      }
      if (result.isAwaitingPumpConfirm) {
        ToastUtil.showToast(result.executionMessage);
        await UtouchPumpService.instance.queryDeliveryStatus();
        await loadLocalData();
        return;
      }
      if (result.isExecuted) {
        ToastUtil.showToast(pause ? '已暂停输注' : '已恢复输注');
        await loadLocalData();
        return;
      }
      if (result.isRejected || result.isTimedOut) {
        ToastUtil.showToast(result.executionMessage);
        return;
      }
      ToastUtil.showToast(result.executionMessage);
    } finally {
      state.infusionControlPending = false;
      update();
    }
  }

  Future<void> _ensureBleConnected() async {
    if (!UtouchPumpChannel.instance.isNativeSupported) {
      return;
    }
    // SN 占位绑定：走独立搜连流程，不进入原有 ensureConnected / 重连。
    final bound =
        state.mDeviceList.isNotEmpty ? state.mDeviceList.first : null;
    if (bound != null && UtouchPumpSnLocalBind.isPendingSnBind(bound)) {
      state.connectStatusText = '搜索设备中...';
      update();
      await UtouchPumpSnBindCoordinator.instance.startIfPendingNeeded();
      await _syncBleConnectedState();
      return;
    }
    if (state.pumpMac.isEmpty) {
      return;
    }
    state.connectStatusText = '连接中...';
    update();
    await UtouchPumpConnectionCoordinator.instance.ensureConnectedIfBound();
    await _syncBleConnectedState();
  }

  /// 绑定弹窗直连时 sessionReady 不会经协调器转发，需主动查询原生会话状态。
  Future<void> _syncBleConnectedState() async {
    if (!UtouchPumpChannel.instance.isNativeSupported ||
        state.pumpMac.isEmpty) {
      state.bleConnected = false;
      state.connectStatusText = '未连接';
      update();
      return;
    }
    final ready = await UtouchPumpChannel.instance.isSessionReady();
    state.bleConnected = ready;
    state.connectStatusText = ready ? '已连接' : '未连接';
    update();
  }

  Future<void> _onPumpEvent(Map<String, dynamic> event) async {
    final type = '${event['type'] ?? ''}';
    if (type != 'plainFrame' && type != 'hostCommandFinished') {
      LogUtil().logI(tag: tag, msg: 'event $type');
    }
    switch (type) {
      case 'connectionState':
        final s = '${event['state'] ?? ''}';
        if (s == 'DISCONNECTED') {
          state.bleConnected = false;
          state.connectStatusText = '未连接';
        } else if (s == 'CONNECTED') {
          final ready = await UtouchPumpChannel.instance.isSessionReady();
          state.bleConnected = ready;
          state.connectStatusText = ready ? '已连接' : '连接中...';
        }
        update();
        break;
      case 'pairingCodeRequired':
        state.bleConnected = false;
        state.connectStatusText = '待输入配对码';
        EventBus().emit(EventBusName.UTOUCH_PUMP_PAIRING_REQUIRED, event);
        update();
        break;
      case 'pairingCodeResult':
        final result = event['result'];
        if (UtouchPumpHelper.isPairingFailure(result is int ? result : null)) {
          state.bleConnected = false;
          state.connectStatusText = '配对码错误';
          update();
        }
        break;
      case 'plainFrame':
      case 'hostCommandFinished':
        break;
      case 'basicStatus':
        if (state.pumpMac.isEmpty) break;
        await loadLocalData();
        break;
      case 'deliveryStatus':
      case 'basalRecords':
      case 'bolusRecords':
        if (state.pumpMac.isEmpty) break;
        await loadLocalData();
        break;
      case 'sessionReady':
        if (state.pumpMac.isEmpty) break;
        if (state.pumpSn.isEmpty) {
          await _loadBoundDevice();
        }
        state.syncing = true;
        state.bleConnected = true;
        state.connectStatusText = '已连接';
        update();
        break;
      case 'error':
        state.connectStatusText = '${event['message'] ?? '连接失败'}';
        update();
        break;
      default:
        break;
    }
  }
}
