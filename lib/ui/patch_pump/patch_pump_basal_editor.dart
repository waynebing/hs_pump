import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_profile.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/basal_setting/utouch_basal_chart_pager.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_basal_mode_calculator.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_basal_profile_mapper.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_segment.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_setting_state.dart';
import 'package:flutter/foundation.dart';

/// 贴敷泵基础率编辑：界面与联影段法一致，下发走输注方案而非预设缓存。
class PatchPumpBasalEditor extends ChangeNotifier {
  PatchPumpBasalEditor({
    PatchPumpBasalProfile? profile,
    double? maxBasalUnitsPerHour,
  }) {
    state.maxBasalUnitsPerHour = maxBasalUnitsPerHour;
    for (final count in PumpBasalSettingState.segmentModeOptions) {
      _ensureDefaultSnapshot(count);
    }
    loadFromProfile(profile);
  }

  static const double _minRate = 0.05;
  static const double _fallbackMaxRate = 15.0;
  static const double _rateStep = 0.05;
  static const int _dayMinutes = 24 * 60;
  static const double minDailyTotalUnits = 6;
  static const double maxDailyTotalUnits = 40;
  static const double dailyTotalStepUnits = 2;
  static const int minSegmentMinutes = 30;
  static const Set<int> _proportionalModeCounts = {2, 3, 6, 24};
  static const bool _enableProportionalRateAdjust = false;

  final PumpBasalSettingState state = PumpBasalSettingState();
  List<double>? _proportionalAnchorRates;

  double get effectiveMaxRate =>
      state.maxBasalUnitsPerHour ?? _fallbackMaxRate;

  double get _effectiveMaxRate => effectiveMaxRate;

  void toastMaxBasalLimit() => _toastMaxBasalLimit();

  void _toastMaxBasalLimit() {
    final maxText = InsulinDosageFormat.forDoseDisplay(_effectiveMaxRate);
    ToastUtil.showToast('基础率不能超过 $maxText U/h');
  }

  void loadFromProfile(
    PatchPumpBasalProfile? profile, {
    int? preferredModeCount,
  }) {
    if (profile == null || profile.segments.isEmpty) {
      if (preferredModeCount != null &&
          PumpBasalSettingState.segmentModeOptions.contains(preferredModeCount)) {
        _ensureDefaultSnapshot(preferredModeCount);
        state.selectedModeCount = preferredModeCount;
        _clearProportionalAnchor();
        _applySnapshot(state.modeSnapshots[preferredModeCount]!);
        _syncProportionalAnchor(preferredModeCount);
        _syncProfile48FromCurrent();
        _clearDirty();
        notifyListeners();
        return;
      }
      _applyEmptyFallbackCustom();
      _clearDirty();
      notifyListeners();
      return;
    }
    final segments = <PumpBasalSegment>[];
    for (final segment in profile.segments) {
      final start = (segment.startSecond / 60).round().clamp(0, _dayMinutes);
      final end = segment.endSecond >= 86400
          ? _dayMinutes
          : (segment.endSecond / 60).round().clamp(0, _dayMinutes);
      if (end <= start) {
        continue;
      }
      segments.add(
        PumpBasalSegment(
          startMinutes: start,
          endMinutes: end,
          rateUph: segment.unitsPerHour,
        ),
      );
    }
    if (segments.isEmpty) {
      _applyEmptyFallbackCustom();
      _clearDirty();
      notifyListeners();
      return;
    }
    segments.first.startMinutes = 0;
    segments.last.endMinutes = _dayMinutes;
    final snapshot = PumpBasalProfileMapper.snapshotFromSegments(segments);
    _clearProportionalAnchor();
    _applySnapshot(snapshot);
    final matchedMode = preferredModeCount != null &&
            state.segmentCount == preferredModeCount &&
            PumpBasalSettingState.segmentModeOptions.contains(preferredModeCount)
        ? preferredModeCount
        : null;
    state.selectedModeCount = matchedMode;
    if (matchedMode != null) {
      state.modeSnapshots[matchedMode] = snapshot;
      _syncProportionalAnchor(matchedMode);
    } else {
      state.customSnapshot = snapshot;
    }
    _syncProfile48FromCurrent();
    _clearDirty();
    notifyListeners();
  }

  PatchPumpBasalProfile toProfile() {
    _persistCurrentSnapshot();
    _syncPhysicalSegments();
    final out = <PatchPumpBasalSegment>[];
    for (var i = 0; i < state.segments.length; i++) {
      final segment = state.segments[i];
      out.add(
        PatchPumpBasalSegment(
          sequence: i + 1,
          startSecond: segment.startMinutes * 60,
          endSecond:
              segment.endMinutes >= _dayMinutes ? 86400 : segment.endMinutes * 60,
          rateX100: (segment.rateUph * 100).round(),
        ),
      );
    }
    return PatchPumpBasalProfile(out);
  }

  void setSaving(bool value) {
    state.saving = value;
    notifyListeners();
  }

  void _markDirty() {
    state.hasUnsavedChanges = true;
  }

  void _clearDirty() {
    state.hasUnsavedChanges = false;
  }

  String modeLabel(int count) => '$count段法';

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

  /// 对照原型：按所选日总量重算各段基础率（6～40 U，步进 2 U）。
  void applyDailyTotal(double targetDaily) {
    final snapped = _snapDailyTotal(targetDaily);
    final mode = state.selectedModeCount;
    _persistCurrentSnapshot();
    if (mode != null &&
        PumpBasalSettingState.segmentModeOptions.contains(mode)) {
      final snapshot = _scaleSnapshotToDaily(
        PumpBasalModeCalculator.buildSnapshot(mode, snapped),
        snapped,
      );
      state.modeSnapshots[mode] = snapshot;
      _applySnapshot(snapshot);
      _syncProportionalAnchor(mode);
    } else {
      _scaleCurrentRatesToDaily(snapped);
    }
    _syncProfile48FromCurrent();
    _persistCurrentSnapshot();
    _markDirty();
    notifyListeners();
  }

  double _snapDailyTotal(double value) {
    final stepped =
        (value / dailyTotalStepUnits).round() * dailyTotalStepUnits;
    return stepped.clamp(minDailyTotalUnits, maxDailyTotalUnits);
  }

  void _scaleCurrentRatesToDaily(double targetDaily) {
    if (state.logicalRates.isEmpty) return;
    state.logicalRates = _scaledRates(
      state.logicalRates,
      state.logicalEndMinutes,
      targetDaily,
    );
    _syncPhysicalSegments();
  }

  PumpBasalModeSnapshot _scaleSnapshotToDaily(
    PumpBasalModeSnapshot snapshot,
    double targetDaily,
  ) {
    return PumpBasalModeSnapshot(
      logicalEndMinutes: List<int>.from(snapshot.logicalEndMinutes),
      logicalRates: _scaledRates(
        snapshot.logicalRates,
        snapshot.logicalEndMinutes,
        targetDaily,
      ),
      selectedSegmentIndex: snapshot.selectedSegmentIndex,
      chartPageIndex: snapshot.chartPageIndex,
    );
  }

  List<double> _scaledRates(
    List<double> rates,
    List<int> endMinutes,
    double targetDaily,
  ) {
    var start = 0;
    var total = 0.0;
    for (var i = 0; i < rates.length; i++) {
      final end = i == rates.length - 1 ? _dayMinutes : endMinutes[i];
      total += rates[i] * ((end - start) / 60.0);
      start = end;
    }
    if (total <= 0) return List<double>.from(rates);
    final factor = targetDaily / total;
    return [
      for (final rate in rates) _quantizeProportionalRate(rate * factor),
    ];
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

  /// 各段均可改结束时间；仅一段或末段选早于 24:00 时拆段，末段选 24:00 不变。
  bool get canEditEndTime => state.segmentCount >= 1;

  bool get usesChartPager =>
      UtouchBasalChartPager.usesPager(state.segments.length);

  int get chartPageCount =>
      UtouchBasalChartPager.pageCount(state.segments.length);

  int chartPageStart(int pageIndex) =>
      UtouchBasalChartPager.pageStart(state.segments.length, pageIndex);

  int chartPageEnd(int pageIndex) =>
      UtouchBasalChartPager.pageEnd(state.segments.length, pageIndex);

  /// 当前图表页左/右时间轴：对应该页首段开始、末段结束。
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

  void selectMode(int segmentCount) {
    if (state.selectedModeCount == segmentCount) {
      _persistCurrentSnapshot();
      _restoreCustomSnapshot();
      _markDirty();
      notifyListeners();
      return;
    }
    final fromCustom = state.isCustom;
    final targetDaily = dailyTotalUnits;
    _persistCurrentSnapshot();
    state.selectedModeCount = segmentCount;
    if (fromCustom) {
      state.modeSnapshots[segmentCount] = _scaleSnapshotToDaily(
        PumpBasalModeCalculator.buildSnapshot(
          segmentCount,
          targetDaily,
        ),
        targetDaily <= 0
            ? PumpBasalModeCalculator.referenceDailyUnits
            : targetDaily,
      );
    } else {
      _ensureDefaultSnapshot(segmentCount);
    }
    _applySnapshot(state.modeSnapshots[segmentCount]!);
    _syncProportionalAnchor(segmentCount);
    _syncProfile48FromCurrent();
    notifyListeners();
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
    notifyListeners();
  }

  void onChartPageChanged(int page) {
    if (!usesChartPager) return;
    if (state.chartPageIndex == page) return;
    state.chartPageIndex = page;
    _persistCurrentSnapshot();
    notifyListeners();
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

  /// 手动输入基础率（U/h）；失焦/确认时量化到 0.025 U/h。
  void applySelectedRateInput(String raw) {
    final index = selectedLogicalIndex;
    if (index < 0 || index >= state.logicalRates.length) return;
    final parsed = double.tryParse(raw.trim());
    if (parsed == null) {
      ToastUtil.showToast('请输入有效的基础率');
      notifyListeners();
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
      notifyListeners();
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
    notifyListeners();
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

  /// 选中 2/3/6/24 段法 Tab 且 [_enableProportionalRateAdjust] 为 true 时，各段按倍率联动。
  bool get _shouldAdjustRateProportionally =>
      _enableProportionalRateAdjust &&
      !state.isCustom &&
      state.selectedModeCount != null &&
      _proportionalModeCounts.contains(state.selectedModeCount);

  /// 舍入到 0.025 U/h 网格；0 仍表示关闭该段基础率。
  double _roundRate(double v) =>
      InsulinDosageFormat.quantizeToDoseQuantum(v);

  double _storageRate(double v) {
    if (v <= 0) {
      return 0;
    }
    return InsulinDosageFormat.toStorageDouble(v.clamp(0.0, _effectiveMaxRate)) ??
        v.clamp(0.0, _effectiveMaxRate);
  }

  /// 步进 ±0.05：非 0.025 整数倍时先对齐，再按步进变化。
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

  /// 确认输入：量化到 0.025 U/h；从 ≥0.05 不能再减到 0。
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

  /// 按比例联动时各段速率：0 可保留，正数最小 0.05。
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
    // 单段 00:00–24:00 时界面展示 24:00，可选列表不含该值，默认 08:00 便于拆分。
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
    notifyListeners();
  }

  /// 将唯一一段在 [endMinutes] 处拆为两段，第二段延续至 24:00。
  void _splitSingleSegmentAt(int endMinutes) {
    final double rate =
        state.logicalRates.isNotEmpty ? state.logicalRates[0] : 0.0;
    state.segmentCount = 2;
    state.logicalEndMinutes = <int>[endMinutes];
    state.logicalRates = <double>[rate, rate];
  }

  /// 缩短末段：原末段止于 [endMinutes]，新增尾段 [endMinutes, 24:00]。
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
    // 仅一段：结束时间须早于 24:00，以便留出第二段。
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

  /// 段数或物理分段变化后，保持逻辑段选中；当前页仍能展示该段则不翻页，否则仅向目标页靠近。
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

  /// n 段法：逻辑段与图表段 1:1，相邻同速率也不合并，便于逐段修改。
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

  /// 反选 n 段法 Tab：恢复进入段法前保存的泵/custom 配置。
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

  /// 无泵数据时的默认 3 段兜底。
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

  double get rateStep => _rateStep;
}
