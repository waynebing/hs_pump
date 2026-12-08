import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_widget/custom_dialog.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_profile.dart';
import 'package:ecare_health_flutter/pump/utouch/storage/pump_live_status_store.dart';
import 'package:ecare_health_flutter/pump/utouch/upload/pump_preset_value_uploader.dart';
import 'package:ecare_health_flutter/pump/utouch/utouch_pump_service.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_setting_state.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_segment.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_basal_mode_calculator.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/basal_setting/utouch_basal_chart_pager.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_basal_profile_mapper.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:get/get.dart';

class UtouchBasalSettingLogic extends BaseGetxController {
  static const String tag = 'UtouchBasalSettingLogic';
  static const double _minRate = 0.05;
  /// ±ÃÉÏÏÞÎ´¶Áµ½Ê±µÄÊäÈë¶µµ×ÉÏÏÞ£¨U/h£©¡£
  static const double _fallbackMaxRate = 15.0;
  static const double _rateStep = 0.05;
  static const int _dayMinutes = 24 * 60;
  static const int pagedSegmentMode = 24;
  static const int segmentsPerChartPage = UtouchBasalChartPager.maxPerPage;
  static const int minSegmentMinutes = 30;

  /// 2/3/6/24 ¶Î·¨Ö§³Ö°´±ÈÀýÁª¶¯µ÷Õû£»1 ¶Î·¨½öµ¥¶ÎÎÞÐèÁª¶¯¡£
  static const Set<int> _proportionalModeCounts = {2, 3, 6, 24};

  /// Îª false Ê± n ¶Î·¨¸÷¶Î¶ÀÁ¢µ÷ÂÊ£¬²»ÔÙ°´±ÈÀýÁª¶¯ÆäËü¶Î¡£
  static const bool _enableProportionalRateAdjust = false;

  final PumpBasalSettingState state = PumpBasalSettingState();

  /// n ¶Î·¨£¨2/3/6/24£©½øÈëÊ±¸÷¶Î»ù×¼ËÙÂÊ£»°´±ÈÀýµ÷ÕûÊ±Ïà¶Ô´ËÃªµã£¬±ÜÃâ¶à´Î ¡À0.05 ÀÛ³ËÎó²î¡£
  List<double>? _proportionalAnchorRates;

  @override
  void onInit() {
    super.onInit();
    for (final count in PumpBasalSettingState.segmentModeOptions) {
      _ensureDefaultSnapshot(count);
    }
    EventBus().on(EventBusName.UTOUCH_PUMP_DATA_REFRESH, _onPumpDataRefresh);
    _loadFromCache();
    _loadPumpMaxBasalLimit();
  }

  /// ½øÈëÒ³Ê±¶ÁÈ¡±Ã»ù´¡ÂÊÉÏÏÞ£¨0x0532£©£¬¹©ÊäÈë½×¶ÎÐ£Ñé¡£
  Future<void> _loadPumpMaxBasalLimit() async {
    if (!await UtouchPumpChannel.instance.isSessionReady()) {
      return;
    }
    final limits = await UtouchPumpService.instance.queryMaxLimits();
    if (limits == null) {
      return;
    }
    state.maxBasalUnitsPerHour = limits.maxBasalUnitsPerHour;
    update();
  }

  double get effectiveMaxRate =>
      state.maxBasalUnitsPerHour ?? _fallbackMaxRate;

  double get _effectiveMaxRate => effectiveMaxRate;

  void toastMaxBasalLimit() => _toastMaxBasalLimit();

  void _toastMaxBasalLimit() {
    final maxText = InsulinDosageFormat.forDoseDisplay(_effectiveMaxRate);
    ToastUtil.showToast('»ù´¡ÂÊ²»ÄÜ³¬¹ý±ÃÉÏÏÞ $maxText U/h');
  }

  @override
  void onClose() {
    EventBus().off(EventBusName.UTOUCH_PUMP_DATA_REFRESH, _onPumpDataRefresh);
    super.onClose();
  }

  void _onPumpDataRefresh(dynamic _) {
    if (!state.isCustom || state.hasUnsavedChanges || state.saving) return;
    _loadFromCache();
  }

  void _markDirty() {
    state.hasUnsavedChanges = true;
  }

  void _clearDirty() {
    state.hasUnsavedChanges = false;
  }

  String modeLabel(int count) => '$count¶Î·¨';

  bool isModeSelected(int count) => state.selectedModeCount == count;

  double get dailyTotalUnits {
    var total = 0.0;
    for (final seg in state.segments) {
      total += seg.doseUnits;
    }
    return total;
  }

  String dailyTotalText() {
    return '${InsulinDosageFormat.forDoseDisplay(dailyTotalUnits)}U';
  }

  int get selectedLogicalIndex =>
      _logicalIndexForPhysical(state.selectedSegmentIndex);

  PumpBasalSegment? get selectedSegment {
    if (state.segments.isEmpty) return null;
    final idx = state.selectedSegmentIndex.clamp(0, state.segments.length - 1);
    final physical = state.segments[idx];
    final logicalIndex = selectedLogicalIndex;
    return PumpBasalSegment(
      startMinutes: physical.startMinutes,
      endMinutes: physical.endMinutes,
      rateUph: state.logicalRates[logicalIndex],
    );
  }

  /// ¸÷¶Î¾ù¿É¸Ä½áÊøÊ±¼ä£»½öÒ»¶Î»òÄ©¶ÎÑ¡ÔçÓÚ 24:00 Ê±²ð¶Î£¬Ä©¶ÎÑ¡ 24:00 ²»±ä¡£
  bool get canEditEndTime => state.segmentCount >= 1;

  bool get usesChartPager =>
      UtouchBasalChartPager.usesPager(state.segments.length);

  int get chartPageCount =>
      UtouchBasalChartPager.pageCount(state.segments.length);

  int chartPageStart(int pageIndex) =>
      UtouchBasalChartPager.pageStart(state.segments.length, pageIndex);

  int chartPageEnd(int pageIndex) =>
      UtouchBasalChartPager.pageEnd(state.segments.length, pageIndex);

  /// µ±Ç°Í¼±íÒ³×ó/ÓÒÊ±¼äÖá£º¶ÔÓ¦¸ÃÒ³Ê×¶Î¿ªÊ¼¡¢Ä©¶Î½áÊø¡£
  String chartPageStartTimeLabel([int? pageIndex]) {
    final page = pageIndex ?? state.chartPageIndex;
    final start = chartPageStart(page);
    if (start < 0 || start >= state.segments.length) {
      return PumpBasalSegment.formatMinutes(0);
    }
    return state.segments[start].startLabel;
  }

  String chartPageEndTimeLabel([int? pageIndex]) {
    final page = pageIndex ?? state.chartPageIndex;
    final endExclusive = chartPageEnd(page);
    if (endExclusive <= 0 || endExclusive > state.segments.length) {
      return PumpBasalSegment.formatMinutes(_dayMinutes);
    }
    return state.segments[endExclusive - 1].endLabel;
  }

  Future<void> _loadFromCache() async {
    final pumpSn = await _resolvePumpSn();
    final profile = await PumpLiveStatusStore.getBasalProfile(pumpSn);
    if (profile != null &&
        profile.segmentsUnitsPerHour.length >= PumpBasalProfile.segmentCount) {
      state.profile48 = List<double>.from(profile.segmentsUnitsPerHour);
    } else {
      LogUtil().logW(
        tag: tag,
        msg: 'basal profile cache empty sn=$pumpSn, use empty fallback 3-segment 1.0',
      );
      _applyEmptyFallbackCustom();
      _clearDirty();
      update();
      return;
    }
    _applyCustomFromProfile48();
    _clearDirty();
    update();
  }

  Future<String> _resolvePumpSn() async {
    final all = await DBUtil()
        .getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_PUMP);
    final bound = all.where(UtouchPumpHelper.isUtouchPump).toList();
    if (bound.isEmpty || bound.first.status != '1') {
      return '';
    }
    return bound.first.deviceSN;
  }

  void selectMode(int segmentCount) {
    if (state.selectedModeCount == segmentCount) {
      _persistCurrentSnapshot();
      _restoreCustomSnapshot();
      _markDirty();
      update();
      return;
    }
    final fromCustom = state.isCustom;
    final targetDaily = dailyTotalUnits;
    _persistCurrentSnapshot();
    state.selectedModeCount = segmentCount;
    if (fromCustom) {
      state.modeSnapshots[segmentCount] = PumpBasalModeCalculator.buildSnapshot(
        segmentCount,
        targetDaily,
      );
    } else {
      _ensureDefaultSnapshot(segmentCount);
    }
    _applySnapshot(state.modeSnapshots[segmentCount]!);
    _syncProportionalAnchor(segmentCount);
    _syncProfile48FromCurrent();
    update();
  }

  void _syncProportionalAnchor(int segmentCount) {
    if (_proportionalModeCounts.contains(segmentCount)) {
      _proportionalAnchorRates = List<double>.from(state.logicalRates);
    } else {
      _clearProportionalAnchor();
    }
  }

  void _clearProportionalAnchor() {
    _proportionalAnchorRates = null;
  }

  void selectSegment(int index) {
    if (index < 0 || index >= state.segments.length) return;
    state.selectedSegmentIndex = index;
    if (usesChartPager) {
      state.chartPageIndex = UtouchBasalChartPager.pageIndexForSegment(
        state.segments.length,
        index,
      );
    }
    _persistCurrentSnapshot();
    _markDirty();
    update();
  }

  void onChartPageChanged(int page) {
    if (!usesChartPager) return;
    if (state.chartPageIndex == page) return;
    state.chartPageIndex = page;
    _persistCurrentSnapshot();
    update();
  }

  bool canAdjustSelectedRate(double delta, {String? rawText}) {
    final index = selectedLogicalIndex;
    if (index < 0 || index >= state.logicalRates.length) return false;
    final base = _parseRateInput(rawText, state.logicalRates[index]);
    final next = _clampSteppedRate(
      _stepRateValue(base, delta),
      previous: state.logicalRates[index],
    );
    return (next - base).abs() >= 1e-9;
  }

  bool adjustSelectedRate(double delta, {String? rawText}) {
    if (!canAdjustSelectedRate(delta, rawText: rawText)) {
      if (delta > 0) {
        final index = selectedLogicalIndex;
        if (index >= 0 && index < state.logicalRates.length) {
          final base = _parseRateInput(rawText, state.logicalRates[index]);
          if (base >= _effectiveMaxRate - 1e-9) {
            _toastMaxBasalLimit();
          }
        }
      }
      return false;
    }
    final index = selectedLogicalIndex;
    final base = _parseRateInput(rawText, state.logicalRates[index]);
    final next = _clampSteppedRate(
      _stepRateValue(base, delta),
      previous: state.logicalRates[index],
    );
    _applySelectedRateValue(index, next, quantizeOnCommit: false);
    return true;
  }

  /// ÊÖ¶¯ÊäÈë»ù´¡ÂÊ£¨U/h£©£»Ê§½¹/È·ÈÏÊ±Á¿»¯µ½ 0.025 U/h¡£
  void applySelectedRateInput(String raw) {
    final index = selectedLogicalIndex;
    if (index < 0 || index >= state.logicalRates.length) return;
    final parsed = double.tryParse(raw.trim());
    if (parsed == null) {
      ToastUtil.showToast('ÇëÊäÈëÓÐÐ§µÄ»ù´¡ÂÊ');
      update();
      return;
    }
    if (parsed > _effectiveMaxRate + 1e-9) {
      _toastMaxBasalLimit();
    }
    _applySelectedRateValue(index, parsed, quantizeOnCommit: true);
  }

  void _applySelectedRateValue(
    int index,
    double newValue, {
    bool quantizeOnCommit = true,
  }) {
    final previous = state.logicalRates[index];
    final quantized = quantizeOnCommit
        ? _quantizeRateOnCommit(newValue, previous: previous)
        : _storageRate(newValue);
    if ((quantized - previous).abs() < 1e-9) {
      update();
      return;
    }
    if (_shouldAdjustRateProportionally) {
      _applyProportionalRatesAtIndex(index, quantized);
    } else {
      state.logicalRates[index] = quantized;
    }
    _syncPhysicalSegments();
    _syncProfile48FromCurrent();
    _persistCurrentSnapshot();
    _markDirty();
    update();
  }

  void _applyProportionalRatesAtIndex(int index, double newValue) {
    final anchor = _proportionalAnchorRates;
    if (anchor == null ||
        anchor.length != state.logicalRates.length ||
        index >= anchor.length) {
      state.logicalRates[index] = newValue;
      return;
    }
    final anchorValue = anchor[index];
    if (anchorValue <= 0) {
      state.logicalRates[index] = newValue;
      return;
    }
    final ratio = newValue / anchorValue;
    for (var i = 0; i < state.logicalRates.length; i++) {
      state.logicalRates[i] = _quantizeProportionalRate(anchor[i] * ratio);
    }
  }

  /// Ñ¡ÖÐ 2/3/6/24 ¶Î·¨ Tab ÇÒ [_enableProportionalRateAdjust] Îª true Ê±£¬¸÷¶Î°´±¶ÂÊÁª¶¯¡£
  bool get _shouldAdjustRateProportionally =>
      _enableProportionalRateAdjust &&
      !state.isCustom &&
      state.selectedModeCount != null &&
      _proportionalModeCounts.contains(state.selectedModeCount);

  /// ÉáÈëµ½ 0.025 U/h Íø¸ñ£»0 ÈÔ±íÊ¾¹Ø±Õ¸Ã¶Î»ù´¡ÂÊ¡£
  double _roundRate(double v) =>
      InsulinDosageFormat.quantizeToDoseQuantum(v);

  double _storageRate(double v) {
    if (v <= 0) {
      return 0;
    }
    return InsulinDosageFormat.toStorageDouble(v.clamp(0.0, _effectiveMaxRate)) ??
        v.clamp(0.0, _effectiveMaxRate);
  }

  /// ²½½ø ¡À0.05£º·Ç 0.025 ÕûÊý±¶Ê±ÏÈ¶ÔÆë£¬ÔÙ°´²½½ø±ä»¯¡£
  double _stepRateValue(double base, double delta) {
    final start =
        InsulinDosageFormat.normalizeForStepping(base.clamp(0.0, _effectiveMaxRate));
    return _storageRate((start + delta).clamp(0.0, _effectiveMaxRate));
  }

  double _clampSteppedRate(double next, {required double previous}) {
    if (next <= 0) {
      return previous >= _minRate ? _minRate : 0.0;
    }
    if (next > 0 && next < _minRate) {
      return _minRate;
    }
    return next.clamp(_minRate, _effectiveMaxRate);
  }

  double _parseRateInput(String? raw, double fallback) {
    if (raw == null || raw.trim().isEmpty) {
      return fallback;
    }
    return double.tryParse(raw.trim()) ?? fallback;
  }

  /// È·ÈÏÊäÈë£ºÁ¿»¯µ½ 0.025 U/h£»´Ó ¡Ý0.05 ²»ÄÜÔÙ¼õµ½ 0¡£
  double _quantizeRateOnCommit(double v, {required double previous}) {
    if (v <= 0) {
      return previous >= _minRate ? _minRate : 0.0;
    }
    var rounded = _roundRate(v.clamp(0.0, _effectiveMaxRate));
    if (rounded > 0 && rounded < _minRate) {
      rounded = _minRate;
    }
    return rounded.clamp(_minRate, _effectiveMaxRate);
  }

  /// °´±ÈÀýÁª¶¯Ê±¸÷¶ÎËÙÂÊ£º0 ¿É±£Áô£¬ÕýÊý×îÐ¡ 0.05¡£
  double _quantizeProportionalRate(double v) {
    final rounded = _roundRate(v.clamp(0.0, _effectiveMaxRate));
    if (rounded <= 0) {
      return 0.0;
    }
    return rounded.clamp(_minRate, _effectiveMaxRate);
  }

  int endTimePickerInitialIndex() {
    final options = endTimeOptions();
    if (options.isEmpty) return 0;
    final seg = selectedSegment;
    if (seg == null) return 0;
    final idx = options.indexOf(seg.endLabel);
    if (idx >= 0) return idx;
    // µ¥¶Î 00:00¨C24:00 Ê±½çÃæÕ¹Ê¾ 24:00£¬¿ÉÑ¡ÁÐ±í²»º¬¸ÃÖµ£¬Ä¬ÈÏ 08:00 ±ãÓÚ²ð·Ö¡£
    const preferred = '08:00';
    final prefIdx = options.indexOf(preferred);
    if (prefIdx >= 0) return prefIdx;
    return options.length ~/ 2;
  }

  List<String> endTimeOptions() {
    if (!canEditEndTime) return [];
    final index = selectedLogicalIndex;
    final minEnd = _logicalStart(index) + minSegmentMinutes;
    final maxEnd = _maxEndMinutes(index);
    final times = <int>[];
    for (var m = minEnd; m <= maxEnd; m += minSegmentMinutes) {
      if (_isValidEndTime(index, m)) {
        times.add(m);
      }
    }
    return times.map(PumpBasalSegment.formatMinutes).toList();
  }

  int _maxEndMinutes(int index) {
    final minEnd = _logicalStart(index) + minSegmentMinutes;
    for (var e = _dayMinutes; e >= minEnd; e -= minSegmentMinutes) {
      if (_isValidEndTime(index, e)) return e;
    }
    return minEnd;
  }

  void updateSelectedEndTime(String endLabel) {
    if (!canEditEndTime) return;
    final index = selectedLogicalIndex;
    final endMinutes = PumpBasalSegment.parseMinutes(endLabel);
    if (!_isValidEndTime(index, endMinutes)) return;
    if (state.segmentCount == 1) {
      _splitSingleSegmentAt(endMinutes);
    } else if (index == state.segmentCount - 1) {
      if (endMinutes >= _dayMinutes) return;
      _splitLastSegmentAt(endMinutes);
    } else {
      state.logicalEndMinutes[index] = endMinutes;
    }
    _markAsCustom();
    _syncPhysicalSegments();
    _syncSelectionAfterStructureChange(index);
    _syncProfile48FromCurrent();
    _markDirty();
    update();
  }

  /// ½«Î¨Ò»Ò»¶ÎÔÚ [endMinutes] ´¦²ðÎªÁ½¶Î£¬µÚ¶þ¶ÎÑÓÐøÖÁ 24:00¡£
  void _splitSingleSegmentAt(int endMinutes) {
    final double rate =
        state.logicalRates.isNotEmpty ? state.logicalRates[0] : 0.0;
    state.segmentCount = 2;
    state.logicalEndMinutes = <int>[endMinutes];
    state.logicalRates = <double>[rate, rate];
  }

  /// Ëõ¶ÌÄ©¶Î£ºÔ­Ä©¶ÎÖ¹ÓÚ [endMinutes]£¬ÐÂÔöÎ²¶Î [endMinutes, 24:00]¡£
  void _splitLastSegmentAt(int endMinutes) {
    if (endMinutes >= _dayMinutes) return;
    final tailRate = state.logicalRates.last;
    state.logicalEndMinutes.add(endMinutes);
    state.logicalRates.add(tailRate);
    state.segmentCount = state.logicalRates.length;
  }

  void _markAsCustom() {
    if (state.selectedModeCount != null) {
      state.selectedModeCount = null;
    }
    _clearProportionalAnchor();
    _persistCustomSnapshot();
  }

  bool _isValidEndTime(int index, int endMinutes) {
    final start = _logicalStart(index);
    if (endMinutes < start + minSegmentMinutes || endMinutes > _dayMinutes) {
      return false;
    }
    // ½öÒ»¶Î£º½áÊøÊ±¼äÐëÔçÓÚ 24:00£¬ÒÔ±ãÁô³öµÚ¶þ¶Î¡£
    if (state.segmentCount == 1) {
      return endMinutes <= _dayMinutes - minSegmentMinutes;
    }
    if (index >= state.segmentCount - 1) {
      if (endMinutes == _dayMinutes) return true;
      return endMinutes >= start + minSegmentMinutes &&
          endMinutes <= _dayMinutes - minSegmentMinutes;
    }
    final trialEnds = List<int>.from(state.logicalEndMinutes);
    trialEnds[index] = endMinutes;
    return _validateLogicalEnds(trialEnds);
  }

  bool _validateLogicalEnds(List<int> ends) {
    final n = state.segmentCount;
    var logical = 0;
    var start = 0;
    while (logical < n && start < _dayMinutes) {
      final end = logical == n - 1 ? _dayMinutes : ends[logical];
      var j = logical;
      while (j + 1 < n - 1 && end > ends[j + 1]) {
        j++;
      }
      final physicalEnd = end > _dayMinutes ? _dayMinutes : end;
      if (physicalEnd - start < minSegmentMinutes) {
        return false;
      }
      start = physicalEnd;
      if (start >= _dayMinutes) {
        return true;
      }
      logical = j + 1;
    }
    return start == _dayMinutes;
  }

  int _logicalStart(int index) {
    if (index <= 0) return 0;
    return state.logicalEndMinutes[index - 1];
  }

  int _logicalIndexForPhysical(int physicalIndex) {
    if (!state.isCustom && state.selectedModeCount != null) {
      return physicalIndex.clamp(0, state.segmentCount - 1);
    }
    if (physicalIndex <= 0) return 0;
    final ends = state.logicalEndMinutes;
    final n = state.segmentCount;
    var logical = 0;
    var physical = 0;
    while (physical < physicalIndex && logical < n) {
      final end = logical == n - 1 ? _dayMinutes : ends[logical];
      var j = logical;
      while (j + 1 < n - 1 && end > ends[j + 1]) {
        j++;
      }
      logical = j + 1;
      physical++;
    }
    return logical.clamp(0, n - 1);
  }

  int _physicalIndexForLogical(int logicalIndex) {
    if (state.segments.isEmpty) return 0;
    final safeLogical = logicalIndex.clamp(0, state.segmentCount - 1);
    for (var physical = 0; physical < state.segments.length; physical++) {
      if (_logicalIndexForPhysical(physical) == safeLogical) {
        return physical;
      }
    }
    return safeLogical.clamp(0, state.segments.length - 1);
  }

  bool _isSegmentOnChartPage(int segmentIndex, int pageIndex) {
    final count = state.segments.length;
    if (count <= 0) return true;
    final start = UtouchBasalChartPager.pageStart(count, pageIndex);
    final end = UtouchBasalChartPager.pageEnd(count, pageIndex);
    return segmentIndex >= start && segmentIndex < end;
  }

  /// ¶ÎÊý»òÎïÀí·Ö¶Î±ä»¯ºó£¬±£³ÖÂß¼­¶ÎÑ¡ÖÐ£»µ±Ç°Ò³ÈÔÄÜÕ¹Ê¾¸Ã¶ÎÔò²»·­Ò³£¬·ñÔò½öÏòÄ¿±êÒ³¿¿½ü¡£
  void _syncSelectionAfterStructureChange(int logicalIndex) {
    if (state.segments.isEmpty) {
      state.selectedSegmentIndex = 0;
      return;
    }
    final safeLogical = logicalIndex.clamp(0, state.segmentCount - 1);
    state.selectedSegmentIndex = _physicalIndexForLogical(safeLogical);
    if (!usesChartPager) return;

    final segmentIndexForPage =
        state.segments.length == state.segmentCount
            ? safeLogical.clamp(0, state.segments.length - 1)
            : state.selectedSegmentIndex;
    final pageCount = chartPageCount;
    var page = state.chartPageIndex.clamp(0, pageCount - 1);

    if (_isSegmentOnChartPage(segmentIndexForPage, page)) {
      state.chartPageIndex = page;
      return;
    }

    final targetPage = UtouchBasalChartPager.pageIndexForSegment(
      state.segments.length,
      segmentIndexForPage,
    );
    if (targetPage > page) {
      page = page + 1;
    } else if (targetPage < page) {
      page = page - 1;
    } else {
      page = targetPage;
    }
    if (!_isSegmentOnChartPage(segmentIndexForPage, page)) {
      page = targetPage;
    }
    state.chartPageIndex = page.clamp(0, pageCount - 1);
    state.chartPagerEpoch++;
  }

  void _syncPhysicalSegments() {
    if (!state.isCustom && state.selectedModeCount != null) {
      _syncPhysicalSegmentsForMode();
      return;
    }
    final n = state.segmentCount;
    final ends = state.logicalEndMinutes;
    final rates = state.logicalRates;
    final physical = <PumpBasalSegment>[];

    var logical = 0;
    var start = 0;
    while (logical < n && start < _dayMinutes) {
      final end = logical == n - 1 ? _dayMinutes : ends[logical];
      var j = logical;
      while (j + 1 < n - 1 && end > ends[j + 1]) {
        j++;
      }
      final physicalEnd = end > _dayMinutes ? _dayMinutes : end;
      physical.add(PumpBasalSegment(
        startMinutes: start,
        endMinutes: physicalEnd,
        rateUph: rates[logical].clamp(0.0, _effectiveMaxRate),
      ));
      start = physicalEnd;
      if (start >= _dayMinutes) {
        break;
      }
      logical = j + 1;
    }

    state.segments = physical;
    if (state.segments.isEmpty) {
      state.selectedSegmentIndex = 0;
      return;
    }
    if (state.selectedSegmentIndex >= state.segments.length) {
      state.selectedSegmentIndex = state.segments.length - 1;
    }
  }

  /// n ¶Î·¨£ºÂß¼­¶ÎÓëÍ¼±í¶Î 1:1£¬ÏàÁÚÍ¬ËÙÂÊÒ²²»ºÏ²¢£¬±ãÓÚÖð¶ÎÐÞ¸Ä¡£
  void _syncPhysicalSegmentsForMode() {
    final n = state.segmentCount;
    final physical = <PumpBasalSegment>[];
    for (var i = 0; i < n; i++) {
      final start = _logicalStart(i);
      final end = i == n - 1 ? _dayMinutes : state.logicalEndMinutes[i];
      physical.add(
        PumpBasalSegment(
          startMinutes: start,
          endMinutes: end,
          rateUph: state.logicalRates[i].clamp(0.0, _effectiveMaxRate),
        ),
      );
    }
    state.segments = physical;
    if (state.segments.isEmpty) {
      state.selectedSegmentIndex = 0;
      return;
    }
    if (state.selectedSegmentIndex >= state.segments.length) {
      state.selectedSegmentIndex = state.segments.length - 1;
    }
  }

  void _applyCustomFromProfile48() {
    state.selectedModeCount = null;
    _clearProportionalAnchor();
    final snapshot =
        PumpBasalProfileMapper.snapshotFromProfile48(state.profile48);
    state.customSnapshot = snapshot;
    _applySnapshot(snapshot);
  }

  /// ·´Ñ¡ n ¶Î·¨ Tab£º»Ö¸´½øÈë¶Î·¨Ç°±£´æµÄ±Ã/custom ÅäÖÃ¡£
  void _restoreCustomSnapshot() {
    state.selectedModeCount = null;
    _clearProportionalAnchor();
    final snapshot = state.customSnapshot;
    if (snapshot != null && snapshot.logicalRates.isNotEmpty) {
      _applySnapshot(snapshot);
      _syncProfile48FromCurrent();
      return;
    }
    if (state.profile48.length >= PumpBasalProfile.segmentCount) {
      _applyCustomFromProfile48();
      return;
    }
    _applyEmptyFallbackCustom();
  }

  /// ÎÞ±ÃÊý¾ÝÊ±µÄÄ¬ÈÏ 3 ¶Î¶µµ×¡£
  void _applyEmptyFallbackCustom() {
    state.selectedModeCount = null;
    _clearProportionalAnchor();
    final fallback = PumpBasalModeCalculator.buildEmptyFallbackSnapshot();
    state.profile48 =
        PumpBasalProfileMapper.profile48FromSnapshot(fallback);
    state.customSnapshot = fallback.copy();
    _applySnapshot(fallback);
  }

  void _applySnapshot(PumpBasalModeSnapshot snapshot) {
    state.segmentCount = snapshot.logicalRates.length;
    state.logicalEndMinutes = List<int>.from(snapshot.logicalEndMinutes);
    state.logicalRates = List<double>.from(snapshot.logicalRates);
    state.selectedSegmentIndex = snapshot.selectedSegmentIndex
        .clamp(0, state.segmentCount - 1);
    state.chartPageIndex = snapshot.chartPageIndex;
    _syncPhysicalSegments();
  }

  void _syncProfile48FromCurrent() {
    final snapshot = _snapshotFromState();
    state.profile48 =
        PumpBasalProfileMapper.profile48FromSnapshot(snapshot);
  }

  PumpBasalModeSnapshot _snapshotFromState() {
    return PumpBasalModeSnapshot(
      logicalEndMinutes: List<int>.from(state.logicalEndMinutes),
      logicalRates: List<double>.from(state.logicalRates),
      selectedSegmentIndex: state.selectedSegmentIndex,
      chartPageIndex: state.chartPageIndex,
    );
  }

  void _persistCurrentSnapshot() {
    if (state.logicalRates.isEmpty) return;
    final snapshot = _snapshotFromState();
    if (state.isCustom) {
      state.customSnapshot = snapshot;
    } else if (state.selectedModeCount != null) {
      state.modeSnapshots[state.selectedModeCount!] = snapshot;
    }
  }

  void _persistCustomSnapshot() {
    if (state.logicalRates.isEmpty) return;
    state.customSnapshot = _snapshotFromState();
  }

  void _ensureDefaultSnapshot(int segmentCount) {
    if (state.modeSnapshots.containsKey(segmentCount)) return;
    state.modeSnapshots[segmentCount] = PumpBasalModeCalculator.buildSnapshot(
      segmentCount,
      PumpBasalModeCalculator.referenceDailyUnits,
    );
  }

  Future<void> save() async {
    if (state.saving) return;
    if (!await UtouchPumpChannel.instance.isSessionReady()) {
      ToastUtil.showToast('À¶ÑÀÒÑ¶Ï¿ª, ÇëÁ¬½ÓºóÔÙÊÔ');
      return;
    }
    if (UtouchPumpService.instance.isIncrementalSyncRunning) {
      ToastUtil.showToast('ÕýÔÚÍ¬²½ÒÈµºËØ±ÃÊý¾Ý£¬ÇëÉÔºò');
      return;
    }
    _persistCurrentSnapshot();
    _syncProfile48FromCurrent();
    if (state.profile48.length < PumpBasalProfile.segmentCount) {
      ToastUtil.showToast('»ù´¡ÂÊÊý¾ÝÎÞÐ§');
      return;
    }
    state.profile48 = state.profile48
        .map((r) => r <= 0 ? 0.0 : _quantizeProportionalRate(r))
        .toList();
    final limitMessage = await UtouchPumpService.instance
        .basalProfileLimitExceededMessage(state.profile48);
    if (limitMessage != null) {
      ToastUtil.showToast(limitMessage);
      return;
    }
    Get.dialog(
      AlertSingleBtnDialog.defaultStyle(
        title: 'ÌáÊ¾',
        content: 'ÏÂ·¢»ù´¡ÂÊ»á¸Ä±äÒÈµºËØ±Ãµ±Ç°ÅäÖÃ£¬È·ÈÏÏÂ·¢£¿',
        ok: 'È·ÈÏ',
        cancel: 'È¡Ïû',
        onOkTap: _executeSave,
      ),
      barrierDismissible: false,
    );
  }

  Future<void> _executeSave() async {
    if (state.saving) return;
    state.saving = true;
    update();
    try {
      LogUtil().logI(
        tag: tag,
        msg:
            'save basal custom=${state.isCustom} mode=${state.selectedModeCount} '
            'total=${dailyTotalText()} segments=${state.segments.length}',
      );
      final result = await UtouchPumpService.instance.setBasalProfile(
        state.profile48,
      );
      if (result == null) {
        ToastUtil.showToast('ÏÂ·¢Ê§°Ü£¬ÇëÖØÊÔ');
        return;
      }
      if (!result.isSuccess) {
        if (result.resultCode == 0x0b) {
          final detailMessage = await UtouchPumpService.instance
              .basalProfileLimitExceededMessage(state.profile48);
          ToastUtil.showToast(
            detailMessage ?? result.message,
          );
        } else {
          ToastUtil.showToast(result.message);
        }
        return;
      }
      final pumpSn = await _resolvePumpSn();
      final uploaded = await PumpPresetValueUploader.uploadBasalPreset(
        pumpSn: pumpSn,
        segments: state.segments,
        totalDose: dailyTotalUnits,
      );
      ToastUtil.showToast('ÏÂ·¢³É¹¦', length: Toast.LENGTH_LONG);
      _clearDirty();
    } finally {
      state.saving = false;
      update();
    }
  }

  double get rateStep => _rateStep;
}
