import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_widget/custom_dialog.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/utouch/model/pump_parser_support_models.dart';
import 'package:ecare_health_flutter/pump/utouch/protocol/pump_protocol_util.dart';
import 'package:ecare_health_flutter/pump/utouch/storage/pump_live_status_store.dart';
import 'package:ecare_health_flutter/pump/utouch/upload/pump_preset_value_uploader.dart';
import 'package:ecare_health_flutter/pump/utouch/utouch_pump_service.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_bolus_meal_setting.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_temp_bolus_item.dart';
import 'package:ecare_health_flutter/pump/utouch/storage/pump_temp_bolus_day_store.dart';
import 'package:ecare_health_flutter/pump/utouch/util/pump_bolus_dispatch_mapper.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/bolus_setting/utouch_bolus_setting_state.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:get/get.dart';

class UtouchBolusSettingLogic extends BaseGetxController {
  static const String tag = 'UtouchBolusSettingLogic';
  static const double _minDose = 0.0;
  static const double _maxDose = 25.0;
  static const double _defaultTempDose = 6.0;

  double get maxTotalDose => _maxDose;

  void toastMaxTotalDose() {
    final maxText = InsulinDosageFormat.forDoseDisplay(_maxDose);
    ToastUtil.showToast('大剂量不能超过 $maxText U');
  }

  void toastMaxSquareDose(double maxUnits) {
    final maxText = InsulinDosageFormat.forDoseDisplay(maxUnits);
    ToastUtil.showToast('方波剂量不能超过 $maxText U');
  }

  static const double _doseStep = 0.1;
  static const double _minDuration = 0.5;
  static const double _maxDuration = 8.0;
  static const double _durationStep = 0.5;

  final UtouchBolusSettingState state = UtouchBolusSettingState();
  int _tempIdSeq = 0;

  bool get isPresetSelection =>
      state.selectionKind == BolusSelectionKind.preset;

  bool get isTempSelection => state.selectionKind == BolusSelectionKind.temp;

  bool get isReadOnlySelection =>
      isTempSelection && (selectedTempItem?.isReadOnly ?? false);

  /// 已下发的临时大剂量不展示「下发」按钮。
  bool get shouldHideDispatchButton =>
      isTempSelection && (selectedTempItem?.dispatched ?? false);

  PumpTempBolusItem? get selectedTempItem {
    if (state.tempBoluses.isEmpty) {
      return null;
    }
    final index = state.selectedTempIndex.clamp(0, state.tempBoluses.length - 1);
    return state.tempBoluses[index];
  }

  @override
  void onInit() {
    super.onInit();
    EventBus().on(EventBusName.UTOUCH_PUMP_DATA_REFRESH, _onPumpDataRefresh);
    _loadFromCache();
  }

  @override
  void onClose() {
    EventBus().off(EventBusName.UTOUCH_PUMP_DATA_REFRESH, _onPumpDataRefresh);
    super.onClose();
  }

  void _onPumpDataRefresh(dynamic _) {
    if (state.dirtyMealIndices.isNotEmpty || state.saving) return;
    _loadFromCache();
  }

  void _markMealDirty(int index) {
    if (index < 0 || index >= state.meals.length) return;
    state.dirtyMealIndices.add(index);
  }

  void _syncBaselineFromMeals() {
    state.baselineMeals = state.meals.map((m) => m.copy()).toList();
  }

  void _clearDirtyAndBaseline() {
    _syncBaselineFromMeals();
    state.dirtyMealIndices.clear();
  }

  String tempBolusLabel(PumpTempBolusItem item, int visibleIndex) {
    final serial = '临时${visibleIndex + 1}';
    if (item.dispatched &&
        item.dispatchTime != null &&
        item.dispatchTime!.trim().isNotEmpty) {
      return '$serial(${MyDateUtil.dateToHM(item.dispatchTime!)})';
    }
    return serial;
  }

  int tempVisibleIndex(PumpTempBolusItem item) {
    final visible = state.visibleTempBoluses;
    return visible.indexWhere((e) => e.id == item.id);
  }

  String selectedDispatchSummary() {
    if (isPresetSelection) {
      final meal = selectedMeal;
      if (meal == null) return '';
      final dose = InsulinDosageFormat.forDoseDisplay(_commitDose(meal.totalUnits));
      return '${meal.name}: ${dose}U';
    }
    final temp = selectedTempItem;
    if (temp == null) return '';
    final dose = InsulinDosageFormat.forDoseDisplay(_commitDose(temp.totalUnits));
    return '临时大剂量: ${dose}U';
  }

  Widget saveConfirmDialogBody() {
    final summary = selectedDispatchSummary();
    final isTemp = isTempSelection;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          '下发大剂量会改变胰岛素泵当前配置，确认下发？',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: COLOR_333333,
            fontSize: CommonTextStyles.TEXT_SIZE_14,
          ),
        ),
        if (summary.isNotEmpty) ...[
          SizedBox(height: 16.w),
          Text(
            summary,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: COLOR_333333,
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }

  List<PumpBolusMealSetting> _buildMealsForDispatch() {
    final selected = state.selectedMealIndex.clamp(0, state.meals.length - 1);
    return List.generate(state.meals.length, (i) {
      if (i == selected) {
        final meal = state.meals[i].copy();
        meal.totalUnits = _commitDose(meal.totalUnits);
        meal.squareUnits =
            _commitDose(meal.squareUnits.clamp(0, meal.totalUnits));
        return meal;
      }
      if (state.dirtyMealIndices.contains(i) &&
          i < state.baselineMeals.length) {
        return state.baselineMeals[i].copy();
      }
      final meal = state.meals[i].copy();
      meal.totalUnits = _commitDose(meal.totalUnits);
      meal.squareUnits =
          _commitDose(meal.squareUnits.clamp(0, meal.totalUnits));
      return meal;
    });
  }

  Future<void> _loadFromCache() async {
    final pumpSn = await _resolvePumpSn();
    final config = await PumpLiveStatusStore.getPresetBolus(pumpSn);
    if (config != null && config.meals.isNotEmpty) {
      state.meals = _normalizeMeals(
        PumpBolusDispatchMapper.mealsFromPumpConfig(config),
      );
    } else {
      LogUtil().logW(
        tag: tag,
        msg: 'preset bolus cache empty sn=$pumpSn, use fallback',
      );
      if (state.meals.isEmpty) {
        state.meals = _defaultMeals();
      }
    }
    if (state.selectedMealIndex >= state.meals.length) {
      state.selectedMealIndex = state.meals.length - 1;
    }
    final sessionDrafts =
        state.tempBoluses.where((item) => !item.dispatched).toList();
    final dispatchedToday = pumpSn.isEmpty
        ? <PumpTempBolusItem>[]
        : await PumpTempBolusDayStore.loadToday(pumpSn);
    state.tempBoluses = PumpBolusDispatchMapper.mergeTempBoluses(
      dispatchedToday: dispatchedToday,
      sessionDrafts: sessionDrafts,
      config: config,
    );
    _clearDirtyAndBaseline();
    update();
  }

  Future<String> _resolvePumpSn() async {
    final all = await DBUtil()
        .getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_PUMP);
    final bound = all.where(UtouchPumpHelper.isUtouchPump).toList();
    if (bound.isEmpty || bound.first.status != '1') {
      return '';
    }
    return UtouchPumpHelper.resolveStorageSn(bound.first);
  }

  List<PumpBolusMealSetting> _defaultMeals() {
    return [
      PumpBolusMealSetting(
        name: '早餐',
        type: PumpBolusPresetType.normal,
        totalUnits: 6,
        squareUnits: 0,
        durationHours: 0,
      ),
      PumpBolusMealSetting(
        name: '中餐',
        type: PumpBolusPresetType.normal,
        totalUnits: 5,
        squareUnits: 0,
        durationHours: 0,
      ),
      PumpBolusMealSetting(
        name: '晚餐',
        type: PumpBolusPresetType.normal,
        totalUnits: 3,
        squareUnits: 0,
        durationHours: 0,
      ),
    ];
  }

  List<PumpBolusMealSetting> _normalizeMeals(
    List<PumpBolusMealSetting> meals,
  ) {
    final byName = {for (final m in meals) m.name: m};
    return UtouchBolusSettingState.mealNames
        .map(
          (name) =>
              byName[name] ??
              PumpBolusMealSetting(
                name: name,
                type: PumpBolusPresetType.normal,
                totalUnits: 0,
                squareUnits: 0,
                durationHours: 0,
              ),
        )
        .toList();
  }

  List<PumpBolusPresetType> get presetTypeOptions =>
      PumpBolusPresetType.values;

  PumpBolusMealSetting? get selectedMeal {
    if (state.meals.isEmpty) return null;
    final index = state.selectedMealIndex.clamp(0, state.meals.length - 1);
    return state.meals[index];
  }

  double get dailyTotalUnits {
    var total = 0.0;
    for (final meal in state.meals) {
      total += meal.chartUnits;
    }
    for (final temp in state.tempBoluses) {
      if (temp.visibleOnChart) {
        total += temp.chartUnits;
      }
    }
    return total;
  }

  String dailyTotalText() {
    return '${InsulinDosageFormat.forDoseDisplay(dailyTotalUnits)}U';
  }

  void selectMeal(int index) {
    if (index < 0 || index >= state.meals.length) return;
    state.selectionKind = BolusSelectionKind.preset;
    state.selectedMealIndex = index;
    update();
  }

  void selectTemp(int visibleIndex) {
    final visible = state.visibleTempBoluses;
    if (visibleIndex < 0 || visibleIndex >= visible.length) return;
    final item = visible[visibleIndex];
    final listIndex = state.tempBoluses.indexWhere((e) => e.id == item.id);
    if (listIndex < 0) return;
    state.selectionKind = BolusSelectionKind.temp;
    state.selectedTempIndex = listIndex;
    update();
  }

  void addTempBolus() {
    _tempIdSeq += 1;
    final item = PumpTempBolusItem(
      id: '${DateTime.now().millisecondsSinceEpoch}_$_tempIdSeq',
      type: PumpBolusPresetType.normal,
      totalUnits: _defaultTempDose,
      squareUnits: 0,
      durationHours: 0,
    );
    state.tempBoluses.add(item);
    state.selectionKind = BolusSelectionKind.temp;
    state.selectedTempIndex = state.tempBoluses.length - 1;
    update();
  }

  void confirmDeleteSelectedTemp() {
    final temp = selectedTempItem;
    if (temp == null || temp.isReadOnly) return;
    Get.dialog(
      AlertSingleBtnDialog.defaultStyle(
        title: '提示',
        content: '确定删除该临时大剂量？',
        ok: '确定',
        cancel: '取消',
        onOkTap: deleteSelectedTemp,
      ),
      barrierDismissible: false,
    );
  }

  void deleteSelectedTemp() {
    final temp = selectedTempItem;
    if (temp == null || temp.isReadOnly) return;
    final index = state.tempBoluses.indexWhere((e) => e.id == temp.id);
    if (index < 0) return;
    state.tempBoluses.removeAt(index);
    if (state.tempBoluses.isEmpty) {
      state.selectionKind = BolusSelectionKind.preset;
    } else {
      state.selectedTempIndex =
          index.clamp(0, state.tempBoluses.length - 1);
    }
    update();
  }

  void _removeTempIfZero(PumpTempBolusItem temp) {
    if (temp.isReadOnly || temp.totalUnits > 0) {
      return;
    }
    final index = state.tempBoluses.indexWhere((e) => e.id == temp.id);
    if (index < 0) return;
    state.tempBoluses.removeAt(index);
    if (state.selectionKind == BolusSelectionKind.temp) {
      if (state.tempBoluses.isEmpty) {
        state.selectionKind = BolusSelectionKind.preset;
      } else {
        state.selectedTempIndex =
            index.clamp(0, state.tempBoluses.length - 1);
      }
    }
  }

  void selectPresetType(PumpBolusPresetType type) {
    if (isReadOnlySelection) return;
    if (isPresetSelection) {
      _applyPresetType(selectedMeal, type);
      _markMealDirty(state.selectedMealIndex);
    } else {
      final temp = selectedTempItem;
      if (temp == null) return;
      _applyPresetTypeToTemp(temp, type);
    }
    update();
  }

  void _applyPresetType(PumpBolusMealSetting? meal, PumpBolusPresetType type) {
    if (meal == null) return;
    meal.type = type;
    _syncTypeSideEffects(meal);
  }

  void _applyPresetTypeToTemp(
    PumpTempBolusItem temp,
    PumpBolusPresetType type,
  ) {
    temp.type = type;
    final meal = temp.toMealSetting(label: '临时');
    _syncTypeSideEffects(meal);
    temp.totalUnits = meal.totalUnits;
    temp.squareUnits = meal.squareUnits;
    temp.durationHours = meal.durationHours;
  }

  void _syncTypeSideEffects(PumpBolusMealSetting meal) {
    switch (meal.type) {
      case PumpBolusPresetType.normal:
        meal.squareUnits = 0;
        meal.durationHours = 0;
        break;
      case PumpBolusPresetType.square:
        meal.squareUnits = meal.totalUnits;
        if (meal.durationHours <= 0) {
          meal.durationHours = 1.0;
        }
        break;
      case PumpBolusPresetType.dual:
        if (meal.squareUnits <= 0) {
          meal.squareUnits = _commitDose(meal.totalUnits / 2);
        }
        if (meal.durationHours <= 0) {
          meal.durationHours = 1.5;
        }
        if (meal.squareUnits > meal.totalUnits) {
          meal.totalUnits = meal.squareUnits;
        }
        break;
    }
  }

  bool canAdjustTotal(double delta, {String? rawText}) {
    if (isReadOnlySelection) return false;
    final base = _activeTotalUnits(rawText);
    if (base == null) return false;
    final next = _stepDoseValue(base, delta, max: _maxDose);
    return (next - base).abs() >= 1e-9;
  }

  bool adjustTotal(double delta, {String? rawText}) {
    if (!canAdjustTotal(delta, rawText: rawText)) return false;
    final base = _activeTotalUnits(rawText)!;
    final next = _stepDoseValue(base, delta, max: _maxDose);
    _setActiveTotalUnits(next);
    _syncSquareAfterTotalChange();
    if (isPresetSelection) {
      _markMealDirty(state.selectedMealIndex);
    }
    update();
    return true;
  }

  bool canAdjustSquare(double delta, {String? rawText}) {
    if (isReadOnlySelection) return false;
    final type = _activeType();
    if (type != PumpBolusPresetType.dual) return false;
    final base = _activeSquareUnits(rawText);
    if (base == null) return false;
    final max = _activeTotalUnits(null) ?? 0;
    final next = _stepDoseValue(base, delta, max: max);
    return (next - base).abs() >= 1e-9;
  }

  bool adjustSquare(double delta, {String? rawText}) {
    if (!canAdjustSquare(delta, rawText: rawText)) return false;
    final base = _activeSquareUnits(rawText)!;
    final max = _activeTotalUnits(null) ?? 0;
    _setActiveSquareUnits(_stepDoseValue(base, delta, max: max));
    if (isPresetSelection) {
      _markMealDirty(state.selectedMealIndex);
    }
    update();
    return true;
  }

  bool canAdjustDuration(double delta) {
    if (isReadOnlySelection) return false;
    final type = _activeType();
    if (type == PumpBolusPresetType.normal) return false;
    final current = _activeDurationHours();
    if (current == null) return false;
    final next = _roundDuration(
      (current + delta).clamp(_minDuration, _maxDuration),
    );
    return next != current;
  }

  bool adjustDuration(double delta) {
    if (!canAdjustDuration(delta)) return false;
    final current = _activeDurationHours()!;
    _setActiveDurationHours(
      _roundDuration((current + delta).clamp(_minDuration, _maxDuration)),
    );
    if (isPresetSelection) {
      _markMealDirty(state.selectedMealIndex);
    }
    update();
    return true;
  }

  void applyTotalInput(String raw) {
    if (isReadOnlySelection) return;
    final parsed = double.tryParse(raw.trim());
    if (parsed == null) {
      ToastUtil.showToast('请输入有效的大剂量');
      update();
      return;
    }
    if (parsed > _maxDose + 1e-9) {
      toastMaxTotalDose();
    }
    final next = _commitDose(parsed.clamp(_minDose, _maxDose));
    _setActiveTotalUnits(next);
    _syncSquareAfterTotalChange();
    if (isPresetSelection) {
      _markMealDirty(state.selectedMealIndex);
    } else {
      final temp = selectedTempItem;
      if (temp != null) {
        _removeTempIfZero(temp);
      }
    }
    update();
  }

  void applySquareInput(String raw) {
    if (isReadOnlySelection) return;
    if (_activeType() != PumpBolusPresetType.dual) return;
    final parsed = double.tryParse(raw.trim());
    if (parsed == null) {
      ToastUtil.showToast('请输入有效的方波剂量');
      update();
      return;
    }
    final max = _activeTotalUnits(null) ?? 0;
    if (parsed > max + 1e-9) {
      toastMaxSquareDose(max);
    }
    _setActiveSquareUnits(_commitDose(parsed.clamp(_minDose, max)));
    if (isPresetSelection) {
      _markMealDirty(state.selectedMealIndex);
    }
    update();
  }

  PumpBolusPresetType? _activeType() {
    if (isPresetSelection) {
      return selectedMeal?.type;
    }
    return selectedTempItem?.type;
  }

  double? _activeTotalUnits(String? rawText) {
    if (isPresetSelection) {
      final meal = selectedMeal;
      if (meal == null) return null;
      return _resolveDoseInput(rawText, meal.totalUnits);
    }
    final temp = selectedTempItem;
    if (temp == null) return null;
    return _resolveDoseInput(rawText, temp.totalUnits);
  }

  double? _activeSquareUnits(String? rawText) {
    if (isPresetSelection) {
      final meal = selectedMeal;
      if (meal == null) return null;
      return _resolveDoseInput(rawText, meal.squareUnits);
    }
    final temp = selectedTempItem;
    if (temp == null) return null;
    return _resolveDoseInput(rawText, temp.squareUnits);
  }

  double? _activeDurationHours() {
    if (isPresetSelection) {
      return selectedMeal?.durationHours;
    }
    return selectedTempItem?.durationHours;
  }

  void _setActiveTotalUnits(double value) {
    if (isPresetSelection) {
      selectedMeal?.totalUnits = value;
    } else {
      final temp = selectedTempItem;
      if (temp != null) {
        temp.totalUnits = value;
      }
    }
  }

  void _setActiveSquareUnits(double value) {
    if (isPresetSelection) {
      selectedMeal?.squareUnits = value;
    } else {
      final temp = selectedTempItem;
      if (temp != null) {
        temp.squareUnits = value;
      }
    }
  }

  void _setActiveDurationHours(double value) {
    if (isPresetSelection) {
      selectedMeal?.durationHours = value;
    } else {
      final temp = selectedTempItem;
      if (temp != null) {
        temp.durationHours = value;
      }
    }
  }

  void _syncSquareAfterTotalChange() {
    final type = _activeType();
    if (type == PumpBolusPresetType.square) {
      final total = _activeTotalUnits(null) ?? 0;
      _setActiveSquareUnits(total);
    } else if (type == PumpBolusPresetType.dual) {
      final total = _activeTotalUnits(null) ?? 0;
      final square = _activeSquareUnits(null) ?? 0;
      if (square > total) {
        _setActiveSquareUnits(total);
      }
    }
  }

  /// 编辑区绑定：预设餐次或临时大剂量。
  PumpBolusMealSetting? get editorMeal {
    if (isPresetSelection) {
      return selectedMeal;
    }
    final temp = selectedTempItem;
    if (temp == null) return null;
    final visibleIndex = tempVisibleIndex(temp);
    return temp.toMealSetting(
      label: visibleIndex >= 0 ? tempBolusLabel(temp, visibleIndex) : '临时',
    );
  }

  void _quantizeSelectionForSave() {
    if (isPresetSelection) {
      final meal = selectedMeal;
      if (meal == null) return;
      meal.totalUnits = _commitDose(meal.totalUnits);
      meal.squareUnits =
          _commitDose(meal.squareUnits.clamp(0, meal.totalUnits));
      return;
    }
    final temp = selectedTempItem;
    if (temp == null) return;
    temp.totalUnits = _commitDose(temp.totalUnits);
    temp.squareUnits =
        _commitDose(temp.squareUnits.clamp(0, temp.totalUnits));
  }

  Future<void> save() async {
    if (state.saving) return;
    if (isTempSelection && selectedTempItem == null) {
      ToastUtil.showToast('请先新增临时大剂量');
      return;
    }
    if (isTempSelection && (selectedTempItem?.isReadOnly ?? false)) {
      return;
    }
    if (!await UtouchPumpChannel.instance.isSessionReady()) {
      ToastUtil.showToast('蓝牙已断开, 请连接后再试');
      return;
    }
    if (UtouchPumpService.instance.isIncrementalSyncRunning) {
      ToastUtil.showToast('正在同步胰岛素泵数据，请稍候');
      return;
    }
    _quantizeSelectionForSave();
    if (isTempSelection) {
      final temp = selectedTempItem;
      if (temp == null || temp.totalUnits <= 0) {
        ToastUtil.showToast('请输入有效的大剂量');
        return;
      }
    }
    update();

    if (isPresetSelection) {
      final dispatchMeals = _buildMealsForDispatch();
      final pumpSn = await _resolvePumpSn();
      final cached = await PumpLiveStatusStore.getPresetBolus(pumpSn);
      final plan = PumpBolusDispatchMapper.buildFullSavePlan(
        dispatchMeals,
        cached: cached,
      );
      if (!plan.isValid) {
        ToastUtil.showToast(plan.error ?? '预设大剂量数据无效');
        return;
      }
    } else {
      final temp = selectedTempItem!;
      final pumpSn = await _resolvePumpSn();
      final cached = await PumpLiveStatusStore.getPresetBolus(pumpSn);
      final plan = PumpBolusDispatchMapper.buildTempBolusDispatchPlan(
        temp.toMealSetting(label: '临时'),
        cached: cached,
      );
      if (!plan.isValid) {
        ToastUtil.showToast(plan.error ?? '临时大剂量数据无效');
        return;
      }
    }

    Get.dialog(
      AlertSingleBtnDialog.defaultStyle(
        title: '提示',
        contentWidget: saveConfirmDialogBody(),
        ok: '确认',
        cancel: '取消',
        onOkTap: _executeSave,
      ),
      barrierDismissible: false,
    );
  }

  Future<void> _executeSave() async {
    if (state.saving) return;
    final pumpSn = await _resolvePumpSn();
    final cached = await PumpLiveStatusStore.getPresetBolus(pumpSn);

    if (isPresetSelection) {
      await _executePresetSave(pumpSn, cached);
    } else {
      await _executeTempSave(pumpSn, cached);
    }
  }

  Future<void> _executePresetSave(
    String pumpSn,
    PumpPresetBolusConfig? cached,
  ) async {
    final dispatchMeals = _buildMealsForDispatch();
    final plan = PumpBolusDispatchMapper.buildFullSavePlan(
      dispatchMeals,
      cached: cached,
    );
    if (!plan.isValid) {
      ToastUtil.showToast(plan.error ?? '预设大剂量数据无效');
      return;
    }
    state.saving = true;
    update();
    try {
      LogUtil().logI(
        tag: tag,
        msg: 'save preset bolus ${selectedDispatchSummary()}',
      );
      final result = await UtouchPumpService.instance.setPresetBolus(
        setOptions: plan.setOptions,
        meals: plan.meals,
      );
      if (result == null) {
        ToastUtil.showToast('下发失败，请重试');
        return;
      }
      if (!result.isSetSuccess) {
        ToastUtil.showToast(
          PumpProtocolUtil.presetBolusSetResultMessage(result.setResultFlag),
        );
        if (result.meals.isNotEmpty) {
          state.meals = _normalizeMeals(
            PumpBolusDispatchMapper.mealsFromPumpConfig(result),
          );
          _clearDirtyAndBaseline();
          update();
        }
        return;
      }
      state.meals = _normalizeMeals(
        PumpBolusDispatchMapper.mealsFromPumpConfig(result),
      );
      _clearDirtyAndBaseline();
      await PumpPresetValueUploader.uploadBolusPreset(
        pumpSn: pumpSn,
        meals: state.meals,
        totalDose: dailyTotalUnits,
      );
      ToastUtil.showToast('下发成功', length: Toast.LENGTH_LONG);
    } finally {
      state.saving = false;
      update();
    }
  }

  Future<void> _executeTempSave(
    String pumpSn,
    PumpPresetBolusConfig? cached,
  ) async {
    final temp = selectedTempItem;
    if (temp == null || temp.isReadOnly) return;

    final meal = temp.toMealSetting(label: '临时');
    final plan = PumpBolusDispatchMapper.buildTempBolusDispatchPlan(
      meal,
      cached: cached,
    );
    if (!plan.isValid) {
      ToastUtil.showToast(plan.error ?? '临时大剂量数据无效');
      return;
    }

    state.saving = true;
    update();
    try {
      LogUtil().logI(tag: tag, msg: 'dispatch temp bolus ${selectedDispatchSummary()}');
      final result = await UtouchPumpService.instance.setPresetBolus(
        setOptions: plan.setOptions,
        meals: plan.meals,
      );
      if (result == null) {
        ToastUtil.showToast('下发失败，请重试');
        return;
      }
      if (!result.isSetSuccess) {
        ToastUtil.showToast(
          PumpProtocolUtil.presetBolusSetResultMessage(result.setResultFlag),
        );
        return;
      }

      final dispatchTime = MyDateUtil.formatyDateMdHmss(DateTime.now());
      temp.dispatched = true;
      temp.fromPump = false;
      temp.dispatchTime = dispatchTime;
      temp.snapshot = PumpTempBolusSnapshot(
        type: temp.type,
        totalUnits: temp.totalUnits,
        squareUnits: temp.squareUnits,
        durationHours: temp.durationHours,
      );
      await PumpTempBolusDayStore.appendDispatched(pumpSn, temp.copy());
      ToastUtil.showToast('下发成功', length: Toast.LENGTH_LONG);
    } finally {
      state.saving = false;
      update();
    }
  }

  double get doseStep => _doseStep;
  double get durationStep => _durationStep;

  double _resolveDoseInput(String? rawText, double fallback) {
    if (rawText == null || rawText.trim().isEmpty) {
      return fallback;
    }
    return double.tryParse(rawText.trim()) ?? fallback;
  }

  double _storageDose(double v) {
    return InsulinDosageFormat.toStorageDouble(v) ?? v;
  }

  double _stepDoseValue(double base, double delta, {required double max}) {
    final start = InsulinDosageFormat.normalizeForStepping(
      base.clamp(_minDose, max),
    );
    return _storageDose((start + delta).clamp(_minDose, max));
  }

  double _commitDose(double v) => InsulinDosageFormat.quantizeToDoseQuantum(v);

  double _roundDuration(double v) => (v * 2).round() / 2.0;
}
