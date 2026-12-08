import 'dart:async';

import 'package:ecare_health_flutter/common_widget/app_page_scroll_physics.dart';
import 'package:ecare_health_flutter/common_widget/stepper_repeat_button.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'patch_pump_run_progress.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_bolus_preset_store.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/patch/presentation/patch_pump_view_model.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_bolus_progress_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_safety_code_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_bolus_meal_setting.dart';
import 'package:ecare_health_flutter/utils/input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class _DoseItem {
  _DoseItem({
    required this.name,
    required this.type,
    required this.amount,
    required this.squareDose,
    required this.durationMin,
    this.temp = false,
  });

  String name;
  PumpBolusPresetType type;
  double amount;
  double squareDose;
  int durationMin;
  bool temp;

  double get normalDose => (amount - squareDose).clamp(0, amount);

  PatchPumpBolusPreset toPreset() => PatchPumpBolusPreset(
        name: name,
        type: type,
        amount: amount,
        squareDose: squareDose,
        durationMin: durationMin,
        temp: temp,
      );

  factory _DoseItem.fromPreset(PatchPumpBolusPreset preset) => _DoseItem(
        name: preset.name,
        type: preset.type,
        amount: preset.amount,
        squareDose: preset.squareDose,
        durationMin: preset.durationMin,
        temp: preset.temp,
      );
}

/// 贴敷泵大剂量页，对照原型 `bolus-home`。
class PatchPumpBolusPage extends StatefulWidget {
  const PatchPumpBolusPage({
    super.key,
    required this.viewModel,
    this.wearMode = false,
  });

  final PatchPumpViewModel viewModel;
  final bool wearMode;

  @override
  State<PatchPumpBolusPage> createState() => _PatchPumpBolusPageState();
}

class _PatchPumpBolusPageState extends State<PatchPumpBolusPage>
    with HorizontalPageDragGuard {
  static const double _minDose = 0.1;
  static const double _maxDose = PatchPumpSafetyPolicy.maxBolusTotalUnits;
  static const double _doseStep = 0.1;
  static const double _defaultTempDose = 6.0;
  static const int _minDuration = 15;
  static const int _maxDuration = 480;
  static const int _durationStep = 15;
  static const int _squareDefaultDuration = 60;
  static const int _dualDefaultDuration = 90;
  static const int _maxBarsPerPage = 5;
  static const double _presetTypeItemHeight = 44;
  static const double _presetTypeDropdownHeight = _presetTypeItemHeight * 3 + 4;

  final List<_DoseItem> _items = [
    _DoseItem(
      name: '早餐',
      type: PumpBolusPresetType.normal,
      amount: 5.0,
      squareDose: 2.5,
      durationMin: 30,
    ),
    _DoseItem(
      name: '中餐',
      type: PumpBolusPresetType.normal,
      amount: 6.0,
      squareDose: 3.0,
      durationMin: 30,
    ),
    _DoseItem(
      name: '晚餐',
      type: PumpBolusPresetType.normal,
      amount: 5.0,
      squareDose: 2.5,
      durationMin: 30,
    ),
  ];
  int _selectedIndex = 0;
  bool _busy = false;

  bool _presetTypeDropdownExpanded = false;
  final LayerLink _presetTypeLayerLink = LayerLink();
  final GlobalKey _presetTypeAnchorKey = GlobalKey();
  OverlayEntry? _presetTypeOverlayEntry;
  PageController? _chartPageController;
  int _chartPageIndex = 0;
  int? _lastChartPageCount;
  bool _scrollChartToSelectionAfterAdd = false;
  bool _ignoreChartPageCallbacks = false;
  int _chartPagerEpoch = 0;

  final TextEditingController _totalDoseController = TextEditingController();
  final TextEditingController _squareDoseController = TextEditingController();
  final FocusNode _totalDoseFocus = FocusNode();
  final FocusNode _squareDoseFocus = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _totalDoseFieldKey = GlobalKey();
  final GlobalKey _squareDoseFieldKey = GlobalKey();

  _DoseItem get _current => _items[_selectedIndex];

  List<_DoseItem> get _mealItems => _items.where((item) => !item.temp).toList();

  List<_DoseItem> get _tempItems => _items.where((item) => item.temp).toList();

  @override
  void initState() {
    super.initState();
    _totalDoseFocus.addListener(() => _scrollFieldIntoView(_totalDoseFieldKey));
    _squareDoseFocus
        .addListener(() => _scrollFieldIntoView(_squareDoseFieldKey));
    unawaited(_restorePresets());
  }

  Future<void> _restorePresets() async {
    final meals = await PatchPumpBolusPresetStore.loadMeals();
    if (!mounted) return;
    setState(() {
      _items
        ..clear()
        ..addAll(meals.map(_DoseItem.fromPreset));
      _selectedIndex = 0;
    });
  }

  void _scrollFieldIntoView(GlobalKey fieldKey) {
    final focus =
        fieldKey == _totalDoseFieldKey ? _totalDoseFocus : _squareDoseFocus;
    if (!focus.hasFocus) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !focus.hasFocus) return;
        scrollPatchPumpFieldAboveKeyboard(
          pageContext: context,
          fieldKey: fieldKey,
          controller: _scrollController,
        );
      });
    });
  }

  @override
  void dispose() {
    _removePresetTypeOverlay();
    _chartPageController?.dispose();
    _scrollController.dispose();
    _totalDoseController.dispose();
    _squareDoseController.dispose();
    _totalDoseFocus.dispose();
    _squareDoseFocus.dispose();
    super.dispose();
  }

  void _syncDoseFieldControllers(_DoseItem item) {
    if (!_totalDoseFocus.hasFocus) {
      final text = _formatDose(item.amount);
      if (_totalDoseController.text != text) {
        _totalDoseController.text = text;
      }
    }
    if (!_squareDoseFocus.hasFocus) {
      final text = _formatDose(item.squareDose);
      if (_squareDoseController.text != text) {
        _squareDoseController.text = text;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final footerHeight = 10.w + 45.w + bottomSafe + 12.w;
    final formOverlap = patchPumpFormKeyboardOverlap(
      keyboardInset: keyboardInset,
      footerHeight: footerHeight,
    );
    if (keyboardInset > 0 &&
        (_totalDoseFocus.hasFocus || _squareDoseFocus.hasFocus)) {
      final fieldKey =
          _totalDoseFocus.hasFocus ? _totalDoseFieldKey : _squareDoseFieldKey;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        scrollPatchPumpFieldAboveKeyboard(
          pageContext: context,
          fieldKey: fieldKey,
          controller: _scrollController,
        );
      });
    }
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final snapshot = widget.viewModel.state.snapshot;
        final now = DateTime.now();
        final canSend = snapshot.canSendTherapy;
        final infusing = snapshot.isBolusInfusingAt(now);
        return PatchPumpScaffold(
          title: widget.wearMode ? '设置大剂量' : '大剂量设置',
          pageBackgroundColor: patchPumpHomeBg,
          navBackgroundColor: patchPumpHomeBg,
          body: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: formOverlap),
                  child: ListView(
                    controller: _scrollController,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(16.w, 4.w, 16.w, 16.w),
                    children: [
                      if (!canSend)
                        PatchPumpTherapyRestrictBanner(
                          reason: snapshot.therapyTemplateOnlyReason,
                        ),
                      _mealChipRow(),
                      SizedBox(height: 16.w),
                      _chartCard(),
                      SizedBox(height: 16.w),
                      _editorCard(),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  20.w,
                  10.w,
                  20.w,
                  bottomSafe + 12.w,
                ),
                child: widget.wearMode
                    ? _wearFooter()
                    : infusing
                        ? PatchPumpRunFooter(
                            busy: _busy,
                            onCancel: snapshot.isReady
                                ? () => unawaited(_cancelInfusion())
                                : null,
                            progress: PatchPumpRunProgress(
                              startedAt: snapshot.activeBolus!.startedAt,
                              endsAt: snapshot.activeBolus!.endsAt,
                              showTimes: true,
                              titleBuilder: (progress) =>
                                  '约 ${(snapshot.activeBolus!.units * progress).toStringAsFixed(1)} U / ${snapshot.activeBolus!.units.toStringAsFixed(1)} U',
                            ),
                          )
                        : PatchPumpTherapyFooter(
                            canSend: canSend,
                            showDisconnectedHint:
                                snapshot.showTherapyDisconnectedHint,
                            onSave: () => unawaited(_saveConfig()),
                            saveLabel: '保存',
                            onDelete: _current.temp
                                ? () => unawaited(_deleteTemp())
                                : null,
                            onDispatch: () => unawaited(_dispatch()),
                            dispatchLabel: '开始输注',
                            dispatchBusy: _busy,
                          ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _wearFooter() {
    return Row(
      children: [
        Expanded(
          child: TextButton(
            style: PatchPumpButtonStyles.mainButtonNegativeStyle.copyWith(
              minimumSize: WidgetStateProperty.all(Size(0, 45.w)),
            ),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              '暂不预设',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: COLOR_PRIMARY,
              ),
            ),
          ),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: TextButton(
            style: PatchPumpButtonStyles.mainButtonPositiveStyle.copyWith(
              minimumSize: WidgetStateProperty.all(Size(0, 45.w)),
            ),
            onPressed: () => unawaited(_saveWearPreset()),
            child: Text(
              '保存预设',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _saveWearPreset() async {
    if (!await _confirmBolusSafetyOnSave()) return;
    await PatchPumpBolusPresetStore.saveMeals(
      _items.map((item) => item.toPreset()).toList(),
    );
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Widget _mealChipRow() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final gap = 8.w;
        final slotWidth = (constraints.maxWidth - gap * 3) / 4;
        return Wrap(
          spacing: gap,
          runSpacing: 8.w,
          children: [
            for (var i = 0; i < _items.length; i++)
              SizedBox(
                width: slotWidth,
                child: PatchPumpSchemeChip(
                  label: _items[i].name,
                  selected: i == _selectedIndex,
                  onTap: () => _selectMeal(i),
                  onEdit: () => unawaited(_renameMeal(i)),
                ),
              ),
            if (_items.length < PatchPumpBolusPresetStore.maxCount)
              SizedBox(
                width: slotWidth,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: PatchPumpAddSchemeButton(onTap: _addTemp),
                ),
              ),
          ],
        );
      },
    );
  }

  void _selectMeal(int index) {
    if (index == _selectedIndex || index < 0 || index >= _items.length) {
      return;
    }
    _closePresetTypeDropdown();
    setState(() => _selectedIndex = index);
  }

  Future<void> _renameMeal(int index) async {
    final current = _items[index];
    final name = await showPatchPumpTextInput(
      context,
      title: '餐次名称',
      message: '请输入名称',
      hint: '例如：加餐',
      initial: current.name,
    );
    if (!mounted || name == null) return;
    setState(() => current.name = name);
  }

  Future<void> _saveConfig() async {
    if (!await _confirmBolusSafetyOnSave()) return;
    await PatchPumpBolusPresetStore.saveMeals(
      _items.map((item) => item.toPreset()).toList(),
    );
    if (!mounted) return;
    showPatchPumpMessage(
      context,
      title: '保存模板',
      message: '已成功保存到${_current.name}',
    );
  }

  PatchPumpBolusRequest _requestForItem(_DoseItem item) {
    return PatchPumpBolusRequest(
      doseX100: (item.amount * 100).round(),
      mode: switch (item.type) {
        PumpBolusPresetType.normal => PatchPumpBolusMode.regular,
        PumpBolusPresetType.square => PatchPumpBolusMode.square,
        PumpBolusPresetType.dual => PatchPumpBolusMode.dual,
      },
      durationMin:
          item.type == PumpBolusPresetType.normal ? 0 : item.durationMin,
    );
  }

  Future<bool> _confirmBolusSafetyOnSave() async {
    final exceededNames = <String>[];
    for (final item in _items) {
      final validation = widget.viewModel.validateBolus(
        _requestForItem(item),
        checkRuntimeLimits: false,
      );
      if (validation.hasBlockers) {
        if (!mounted) return false;
        showPatchPumpMessage(
          context,
          title: '无法保存',
          message:
              '${item.name}：${validation.issues.map((issue) => issue.message).join('\n')}',
        );
        return false;
      }
      if (validation.warnings.any(
        (issue) => issue.code == 'bolus.max_single_exceeded',
      )) {
        exceededNames.add(item.name);
      }
    }
    if (exceededNames.isEmpty) return true;
    if (!mounted) return false;
    final policy = widget.viewModel.state.snapshot.safetyPolicy;
    return confirmPatchPumpAction(
      context,
      title: '超过大剂量阈值',
      message:
          '${exceededNames.join('、')} 的剂量超过安全参数中的大剂量阈值（${formatPatchPumpAmount(policy.maxBolusX100)} U），确认仍要保存？',
      confirmLabel: '仍要保存',
    );
  }

  void _addTemp() {
    if (_items.length >= PatchPumpBolusPresetStore.maxCount) return;
    _closePresetTypeDropdown();
    setState(() {
      _items.add(
        _DoseItem(
          name: patchPumpNextTempBolusName(_items.map((item) => item.name)),
          type: PumpBolusPresetType.normal,
          amount: _defaultTempDose,
          squareDose: 0,
          durationMin: 0,
          temp: true,
        ),
      );
      _selectedIndex = _items.length - 1;
      _scrollChartToSelectionAfterAdd = true;
    });
  }

  Future<void> _deleteTemp() async {
    final current = _current;
    if (!current.temp) return;
    final confirmed = await confirmPatchPumpPrototypeAction(
      context: context,
      title: '确认删除配置',
      message: '确认删除「${current.name}」？删除后无法恢复。',
      confirmLabel: '确认删除',
      danger: true,
      insetHorizontal: 16,
    );
    if (!confirmed || !mounted) return;
    _closePresetTypeDropdown();
    setState(() {
      final removedIndex = _selectedIndex;
      _items.removeAt(removedIndex);
      _selectedIndex = (removedIndex - 1).clamp(0, _items.length - 1);
      _chartPageIndex = 0;
      _scrollChartToSelectionAfterAdd = false;
      _chartPagerEpoch++;
    });
  }

  Widget _chartCard() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(16.w, 16.w, 16.w, 12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.w),
        boxShadow: patchPumpHomeCardShadows(),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final layout = _buildChartLayout(constraints.maxWidth);
          _syncChartPageController(layout);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                  alignment: Alignment.centerLeft,
                  child: Text('今日大剂量（--U）',
                      style: TextStyle(
                          fontSize: 13.w, color: patchPumpHomeTextSub))),
              SizedBox(
                height: 180.w,
                child: layout.usesChartPager
                    ? _pagedChart(layout)
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: layout.pageRows.first,
                      ),
              ),
              if (layout.usesChartPager) ...[
                SizedBox(height: 8.w),
                _chartPageIndicator(layout.pageCount),
              ],
            ],
          );
        },
      ),
    );
  }

  _PatchPumpBolusChartLayout _buildChartLayout(double availableWidth) {
    final temps = _tempItems;
    final pageRows = <List<Widget>>[
      if (_items.length <= _maxBarsPerPage)
        [
          for (final item in _items)
            _chartSlot(availableWidth * _maxBarsPerPage / _items.length,
                item: item)
        ]
      else
        _buildFirstPageSlots(availableWidth, temps: temps),
    ];
    for (var start = 2; start < temps.length; start += _maxBarsPerPage) {
      pageRows.add(
        _buildTempOnlyPageSlots(
          availableWidth,
          temps: temps,
          tempStartIndex: start,
        ),
      );
    }
    return _PatchPumpBolusChartLayout(
      usesChartPager: pageRows.length > 1,
      pageRows: pageRows,
    );
  }

  double _barSlotWidth(double availableWidth) =>
      availableWidth / _maxBarsPerPage;

  List<Widget> _buildFirstPageSlots(
    double availableWidth, {
    required List<_DoseItem> temps,
  }) {
    final meals = _mealItems;
    return [
      for (var i = 0; i < 3; i++)
        _chartSlot(
          availableWidth,
          item: i < meals.length ? meals[i] : null,
        ),
      for (var i = 0; i < 2; i++)
        _chartSlot(
          availableWidth,
          item: i < temps.length ? temps[i] : null,
        ),
    ];
  }

  List<Widget> _buildTempOnlyPageSlots(
    double availableWidth, {
    required List<_DoseItem> temps,
    required int tempStartIndex,
  }) {
    return List.generate(_maxBarsPerPage, (slotIndex) {
      final tempIndex = tempStartIndex + slotIndex;
      return _chartSlot(
        availableWidth,
        item: tempIndex < temps.length ? temps[tempIndex] : null,
      );
    });
  }

  Widget _chartSlot(double availableWidth, {_DoseItem? item}) {
    final slotWidth = _barSlotWidth(availableWidth);
    if (item == null) {
      return SizedBox(width: slotWidth);
    }
    final maxAmt = _items.fold<double>(
      1,
      (max, current) => current.amount > max ? current.amount : max,
    );
    final index = _items.indexOf(item);
    return SizedBox(
      width: slotWidth,
      child: _doseBar(
        item: item,
        selected: index == _selectedIndex,
        maxAmt: maxAmt,
        onTap: () {
          _closePresetTypeDropdown();
          setState(() => _selectedIndex = index);
        },
      ),
    );
  }

  int _pageIndexForSelection(_PatchPumpBolusChartLayout layout) {
    if (!layout.usesChartPager) {
      return 0;
    }
    final selected = _current;
    if (!selected.temp) {
      return 0;
    }
    final visibleIndex = _tempItems.indexOf(selected);
    if (visibleIndex <= 1) {
      return 0;
    }
    return 1 + (visibleIndex - 2) ~/ _maxBarsPerPage;
  }

  void _syncChartPageController(_PatchPumpBolusChartLayout layout) {
    if (!layout.usesChartPager) {
      if (_chartPageController != null) {
        _chartPageController!.dispose();
        _chartPageController = null;
        _lastChartPageCount = null;
        _chartPageIndex = 0;
      }
      _scrollChartToSelectionAfterAdd = false;
      return;
    }

    if (_scrollChartToSelectionAfterAdd) {
      _chartPageIndex = _pageIndexForSelection(layout);
      _ignoreChartPageCallbacks = true;
      _chartPageController?.dispose();
      _chartPageController = PageController(initialPage: _chartPageIndex);
      _lastChartPageCount = layout.pageCount;
      _chartPagerEpoch += 1;
      _scrollChartToSelectionAfterAdd = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _ignoreChartPageCallbacks = false;
      });
      return;
    }

    final targetPage = _chartPageIndex.clamp(0, layout.pageCount - 1);
    if (_chartPageController == null ||
        _lastChartPageCount != layout.pageCount) {
      _ignoreChartPageCallbacks = true;
      _chartPageController?.dispose();
      _chartPageController = PageController(initialPage: targetPage);
      _lastChartPageCount = layout.pageCount;
      _chartPageIndex = targetPage;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _ignoreChartPageCallbacks = false;
      });
    }
  }

  Widget _pagedChart(_PatchPumpBolusChartLayout layout) {
    return wrapHorizontalPageView(
      PageView.builder(
        key:
            ValueKey('patch-bolus-pager-$_chartPagerEpoch-${layout.pageCount}'),
        controller: _chartPageController,
        physics: AppPageScrollPhysics.horizontal(),
        itemCount: layout.pageCount,
        onPageChanged: (page) {
          if (_ignoreChartPageCallbacks || !mounted) {
            return;
          }
          setState(() => _chartPageIndex = page);
        },
        itemBuilder: (context, pageIndex) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: layout.pageRows[pageIndex],
          );
        },
      ),
    );
  }

  Widget _chartPageIndicator(int pageCount) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(pageCount, (index) {
        final active = _chartPageIndex == index;
        return Container(
          width: 6.w,
          height: 6.w,
          margin: EdgeInsets.symmetric(horizontal: 3.w),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active ? COLOR_666666 : const Color(0xFFD9D9D9),
          ),
        );
      }),
    );
  }

  Widget _doseBar({
    required _DoseItem item,
    required bool selected,
    required double maxAmt,
    required VoidCallback onTap,
  }) {
    final ratio = maxAmt <= 0 || item.amount <= 0
        ? 0.0
        : (item.amount / maxAmt).clamp(0.12, 1.0);
    final barHeight = 110.w * ratio;
    final textColor = patchPumpHomeTextSub;
    final topTextColor = selected
        ? patchPumpHomeTextMain
        : (item.temp ? patchPumpHomePrimary : patchPumpHomeOrange);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            _formatDose(item.amount),
            style: TextStyle(
              fontSize: selected ? 15.w : 13.w,
              color: topTextColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 6.w),
          Container(
            height: barHeight,
            width: selected ? 24.w : 20.w,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(5.w),
                topRight: Radius.circular(5.w),
              ),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: item.temp
                    ? (selected
                        ? [const Color(0xFF7EB6FF), patchPumpHomePrimary]
                        : [const Color(0xFFB7D4FF), const Color(0xFF5B9CFF)])
                    : (selected
                        ? [const Color(0xFFFFA94D), const Color(0xFFFF7A00)]
                        : [const Color(0xFFFFD9A8), const Color(0xFFFFB871)]),
              ),
            ),
          ),
          SizedBox(height: 8.w),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: Text(
                item.name,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.w,
                  color: textColor,
                  height: 1.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _editorCard() {
    final item = _current;
    _syncDoseFieldControllers(item);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(15.w, 0.w, 15.w, 25.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.w),
        boxShadow: cardBoxShadows(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: 10.w, bottom: 12.w),
                  child: Text(
                    item.name,
                    style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_16,
                      fontWeight: FontWeight.w500,
                      color: Colors.black,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Text(
            '预设类型',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_14,
              color: COLOR_666666,
            ),
          ),
          SizedBox(height: 4.w),
          _presetTypeDropdown(item),
          SizedBox(height: 18.w),
          _labeledDoseStepper(
            label: item.type == PumpBolusPresetType.dual ? '总剂量 (U)' : '剂量 (U)',
            fieldKey: _totalDoseFieldKey,
            trailing: item.type == PumpBolusPresetType.dual
                ? '常规: ${_formatDose(item.normalDose)}U'
                : null,
            controller: _totalDoseController,
            focusNode: _totalDoseFocus,
            canDecrease: item.amount > _minDose + 1e-9,
            canIncrease: item.amount < _maxDose - 1e-9,
            onDecrease: () => _adjustAmount(-_doseStep),
            onIncrease: () => _adjustAmount(_doseStep),
            onCommit: _applyTotalInput,
            belowValue: PatchPumpMaxSettableHint(
              label:
                  '最大可设置 ${formatPatchPumpAmount(widget.viewModel.state.snapshot.safetyPolicy.maxBolusX100)} U',
              tipMessage: '如需修改，请在“菜单-参数设置-最大大剂量”修改。',
              questionSemanticLabel: '如何修改最大可设置剂量',
            ),
            inputFormatters: [
              MaxDecimalInputFormatter(
                maxValue: _maxDose,
                onExceedMax: () {},
              ),
            ],
          ),
          if (item.type == PumpBolusPresetType.dual) ...[
            SizedBox(height: 18.w),
            _labeledDoseStepper(
              label: '方波剂量 (U)',
              fieldKey: _squareDoseFieldKey,
              controller: _squareDoseController,
              focusNode: _squareDoseFocus,
              canDecrease: item.squareDose > _minDose + 1e-9,
              canIncrease: item.squareDose < item.amount - 1e-9,
              onDecrease: () => _adjustSquare(-_doseStep),
              onIncrease: () => _adjustSquare(_doseStep),
              onCommit: _applySquareInput,
              inputFormatters: [
                MaxDecimalInputFormatter(
                  maxValue: item.amount,
                  onExceedMax: () {},
                ),
              ],
            ),
          ],
          if (item.type != PumpBolusPresetType.normal) ...[
            SizedBox(height: 18.w),
            _labeledStepper(
              label: '时长 (小时)',
              value: '${item.durationMin / 60}',
              canDecrease: item.durationMin > _minDuration,
              canIncrease: item.durationMin < _maxDuration,
              onDecrease: () => _adjustDuration(-_durationStep),
              onIncrease: () => _adjustDuration(_durationStep),
            ),
          ],
        ],
      ),
    );
  }

  void _closePresetTypeDropdown() {
    if (!_presetTypeDropdownExpanded && _presetTypeOverlayEntry == null) {
      return;
    }
    setState(() => _presetTypeDropdownExpanded = false);
    _removePresetTypeOverlay();
  }

  void _removePresetTypeOverlay() {
    _presetTypeOverlayEntry?.remove();
    _presetTypeOverlayEntry = null;
  }

  void _togglePresetTypeDropdown(_DoseItem item) {
    if (_presetTypeDropdownExpanded) {
      _closePresetTypeDropdown();
      return;
    }
    setState(() => _presetTypeDropdownExpanded = true);
    _showPresetTypeOverlay(item);
  }

  void _showPresetTypeOverlay(_DoseItem item) {
    _removePresetTypeOverlay();
    final overlay = Overlay.of(context);
    _presetTypeOverlayEntry = OverlayEntry(
      builder: (overlayContext) {
        double menuWidth = MediaQuery.sizeOf(overlayContext).width;
        final RenderBox? anchorBox = _presetTypeAnchorKey.currentContext
            ?.findRenderObject() as RenderBox?;
        if (anchorBox != null && anchorBox.hasSize) {
          menuWidth = anchorBox.size.width;
        }

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closePresetTypeDropdown,
              ),
            ),
            CompositedTransformFollower(
              link: _presetTypeLayerLink,
              showWhenUnlinked: false,
              offset: Offset(0, 44.w + 4.w),
              child: SizedBox(
                width: menuWidth,
                height: _presetTypeDropdownHeight.w,
                child: Material(
                    color: Colors.transparent,
                    child: _buildPresetTypeDropdownList(item)),
              ),
            ),
          ],
        );
      },
    );
    overlay.insert(_presetTypeOverlayEntry!);
  }

  Widget _presetTypeDropdown(_DoseItem item) {
    return CompositedTransformTarget(
      link: _presetTypeLayerLink,
      child: GestureDetector(
        onTap: () => _togglePresetTypeDropdown(item),
        child: Container(
          key: _presetTypeAnchorKey,
          height: 44.w,
          padding: EdgeInsets.symmetric(horizontal: 12.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.all(Radius.circular(8.w)),
            color: COLOR_F6F7FB,
            border: Border.all(
              color: _presetTypeDropdownExpanded
                  ? COLOR_PRIMARY
                  : Colors.transparent,
              width: 1.w,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  item.type.label,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_242424,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(
                _presetTypeDropdownExpanded
                    ? Icons.keyboard_arrow_up
                    : Icons.keyboard_arrow_down,
                color: COLOR_666666,
                size: 20.w,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPresetTypeDropdownList(_DoseItem item) {
    final options = PumpBolusPresetType.values;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(8.w)),
        color: Colors.white,
        border: Border.all(color: COLOR_DDDDDD, width: 1.w),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListView.separated(
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: options.length,
        separatorBuilder: (_, __) => Divider(
          height: 1.w,
          thickness: 1.w,
          color: COLOR_F5F5F5,
        ),
        itemBuilder: (context, index) {
          final type = options[index];
          final selected = item.type == type;
          return InkWell(
            onTap: () => _onPresetTypeSelected(type),
            child: Container(
              height: _presetTypeItemHeight.w,
              padding: EdgeInsets.symmetric(horizontal: 12.w),
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      type.label,
                      style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_16,
                        color: selected ? COLOR_PRIMARY : COLOR_242424,
                        fontWeight:
                            selected ? FontWeight.w500 : FontWeight.normal,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (selected)
                    Icon(Icons.check, color: COLOR_PRIMARY, size: 18.w),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _onPresetTypeSelected(PumpBolusPresetType type) {
    _closePresetTypeDropdown();
    setState(() {
      _current.type = type;
      switch (type) {
        case PumpBolusPresetType.normal:
          _current.squareDose = 0;
          _current.durationMin = 0;
        case PumpBolusPresetType.square:
          _current.squareDose = _current.amount;
          if (_current.durationMin <= 0) {
            _current.durationMin = _squareDefaultDuration;
          }
        case PumpBolusPresetType.dual:
          if (_current.squareDose <= 0 ||
              _current.squareDose >= _current.amount) {
            _current.squareDose =
                (_current.amount / 2).clamp(_minDose, _current.amount);
          }
          if (_current.durationMin <= 0) {
            _current.durationMin = _dualDefaultDuration;
          }
      }
    });
  }

  Widget _labeledDoseStepper({
    required String label,
    GlobalKey? fieldKey,
    required TextEditingController controller,
    required FocusNode focusNode,
    required bool canDecrease,
    required bool canIncrease,
    required VoidCallback onDecrease,
    required VoidCallback onIncrease,
    required void Function(String) onCommit,
    required List<TextInputFormatter> inputFormatters,
    String? trailing,
    Widget? belowValue,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_14,
                color: COLOR_666666,
              ),
            ),
            const Spacer(),
            if (trailing != null)
              Text(
                trailing,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                  color: COLOR_666666,
                ),
              ),
          ],
        ),
        SizedBox(height: 4.w),
        KeyedSubtree(
          key: fieldKey,
          child: _editableDoseStepper(
            controller: controller,
            focusNode: focusNode,
            canDecrease: canDecrease,
            canIncrease: canIncrease,
            onDecrease: onDecrease,
            onIncrease: onIncrease,
            onCommit: onCommit,
            inputFormatters: inputFormatters,
            belowValue: belowValue,
          ),
        ),
      ],
    );
  }

  Widget _editableDoseStepper({
    required TextEditingController controller,
    required FocusNode focusNode,
    required bool canDecrease,
    required bool canIncrease,
    required VoidCallback onDecrease,
    required VoidCallback onIncrease,
    required void Function(String) onCommit,
    required List<TextInputFormatter> inputFormatters,
    Widget? belowValue,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PatchPumpCircleStepButton(
          label: '－',
          enabled: canDecrease,
          onStep: () {
            onDecrease();
            return true;
          },
        ),
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: 40.w,
              child: Center(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26.w,
                    height: 1,
                    color: patchPumpHomeTextMain,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  scrollPadding: EdgeInsets.only(bottom: 24),
                  inputFormatters: inputFormatters,
                  onSubmitted: onCommit,
                  onEditingComplete: () {
                    onCommit(controller.text);
                    focusNode.unfocus();
                  },
                  onTapOutside: (_) {
                    if (focusNode.hasFocus) {
                      onCommit(controller.text);
                      focusNode.unfocus();
                    }
                  },
                ),
              ),
            ),
            if (belowValue != null) belowValue,
          ]),
        ),
        PatchPumpCircleStepButton(
          label: '＋',
          enabled: canIncrease,
          onStep: () {
            onIncrease();
            return true;
          },
        ),
      ],
    );
  }

  Widget _labeledStepper({
    required String label,
    required String value,
    required bool canDecrease,
    required bool canIncrease,
    required VoidCallback onDecrease,
    required VoidCallback onIncrease,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_14,
            color: COLOR_666666,
          ),
        ),
        SizedBox(height: 4.w),
        Container(
          height: 46.w,
          decoration: BoxDecoration(
            color: COLOR_F6F7FB,
            borderRadius: BorderRadius.circular(10.w),
          ),
          child: Row(
            children: [
              StepperRepeatButton(
                asset: ImageConfig.imgTimeReduce,
                enabled: canDecrease,
                onStep: () {
                  onDecrease();
                  return true;
                },
              ),
              Expanded(
                child: Center(
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_18,
                      color: Colors.black,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              StepperRepeatButton(
                asset: ImageConfig.imgTimeAdd,
                enabled: canIncrease,
                onStep: () {
                  onIncrease();
                  return true;
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _applyTotalInput(String raw) {
    final parsed = double.tryParse(raw.trim());
    if (parsed == null) {
      setState(() {});
      return;
    }
    setState(() {
      _current.amount = parsed.clamp(_minDose, _maxDose);
      if (_current.type == PumpBolusPresetType.square) {
        _current.squareDose = _current.amount;
      } else if (_current.squareDose > _current.amount) {
        _current.squareDose = _current.amount;
      }
    });
  }

  void _applySquareInput(String raw) {
    final parsed = double.tryParse(raw.trim());
    if (parsed == null) {
      setState(() {});
      return;
    }
    setState(() {
      _current.squareDose = parsed.clamp(_minDose, _current.amount);
    });
  }

  void _adjustAmount(double delta) {
    setState(() {
      _current.amount = (_current.amount + delta).clamp(_minDose, _maxDose);
      if (_current.type == PumpBolusPresetType.square) {
        _current.squareDose = _current.amount;
      } else if (_current.squareDose > _current.amount) {
        _current.squareDose = _current.amount;
      }
    });
  }

  void _adjustSquare(double delta) {
    setState(() {
      _current.squareDose =
          (_current.squareDose + delta).clamp(_minDose, _current.amount);
    });
  }

  void _adjustDuration(int delta) {
    setState(() {
      _current.durationMin =
          (_current.durationMin + delta).clamp(_minDuration, _maxDuration);
    });
  }

  String _formatDose(double dose) {
    return InsulinDosageFormat.forDoseDisplay(dose);
  }

  PatchPumpBolusMode get _mode {
    return switch (_current.type) {
      PumpBolusPresetType.normal => PatchPumpBolusMode.regular,
      PumpBolusPresetType.square => PatchPumpBolusMode.square,
      PumpBolusPresetType.dual => PatchPumpBolusMode.dual,
    };
  }

  Future<void> _cancelInfusion() async {
    if (_busy) return;
    final confirmed = await confirmPatchPumpAction(context,
        title: '取消输注', message: '确认取消正在输注的大剂量？', confirmLabel: '取消输注');
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final result = await widget.viewModel.cancelActiveBolus();
    if (!mounted) return;
    setState(() => _busy = false);
    showPatchPumpResult(context, result);
  }

  Future<void> _dispatch() async {
    final snapshot = widget.viewModel.state.snapshot;
    if (!snapshot.canSendTherapy) {
      showPatchPumpTherapyGate(
        context,
        reason: snapshot.therapyTemplateOnlyReason,
      );
      return;
    }
    if (snapshot.isBolusInfusingAt(DateTime.now())) {
      showPatchPumpMessage(
        context,
        title: '正在输注',
        message: '当前大剂量尚未结束，请等待完成或先取消。',
      );
      return;
    }
    final durationMin =
        _current.type == PumpBolusPresetType.normal ? 0 : _current.durationMin;
    final request = PatchPumpBolusRequest(
      doseX100: (_current.amount * 100).round(),
      mode: _mode,
      durationMin: durationMin,
    );
    final validation = widget.viewModel.validateBolus(request);
    if (validation.hasBlockers) {
      final exceedsReservoir = validation.issues.any(
        (issue) => issue.code == 'bolus.exceeds_reservoir',
      );
      if (exceedsReservoir) {
        showPatchPumpMessage(
          context,
          title: '不允许下发',
          message:
              '待下发大剂量 ${_formatDose(_current.amount)} U 超过剩余药量 ${formatPatchPumpReservoirAmount(
                unknown: snapshot.reservoirUnknown,
                amountX100: snapshot.reservoirX100,
              )} U。不允许下发。',
        );
      } else {
        showPatchPumpMessage(
          context,
          title: '无法下发',
          message: validation.issues.map((issue) => issue.message).join('\n'),
        );
      }
      return;
    }
    final bool confirmed;
    if (validation.warnings.any((issue) => issue.code == 'bolus.recent_dose')) {
      confirmed = await _confirmRecentBolus(snapshot, validation);
    } else {
      if (!mounted) return;
      confirmed = await confirmPatchPumpAction(
        context,
        title: '确认下发大剂量',
        message: _bolusDispatchMessage(validation),
        confirmLabel: '开始输注',
      );
    }
    if (!confirmed || !mounted) return;
    if (!await confirmPatchPumpSafetyCodeIfNeeded(context)) return;
    if (!mounted) return;
    setState(() => _busy = true);
    final result = await widget.viewModel.deliverBolus(
      PatchPumpBolusRequest(
        doseX100: request.doseX100,
        mode: request.mode,
        durationMin: request.durationMin,
        confirmedWarningCodes: {
          for (final issue in validation.warnings) issue.code,
        },
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!result.isSuccess) {
      showPatchPumpResult(context, result);
      return;
    }
    if (_mode != PatchPumpBolusMode.regular) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PatchPumpBolusProgressPage(
          viewModel: widget.viewModel,
          amount: _current.amount,
          mode: _mode,
          durationMin: durationMin,
        ),
      ),
    );
  }

  String _bolusTypeLabel() {
    return switch (_current.type) {
      PumpBolusPresetType.normal => '常规',
      PumpBolusPresetType.square => '方波',
      PumpBolusPresetType.dual => '双波',
    };
  }

  String _bolusWarningText(PatchPumpValidationIssue issue) {
    final policy = widget.viewModel.state.snapshot.safetyPolicy;
    switch (issue.code) {
      case 'bolus.max_single_exceeded':
        return '超过个性化最大大剂量阈值（${_formatDose(_current.amount)} > ${formatPatchPumpAmount(policy.maxBolusX100)} U），已提示，仍可下发。';
      case 'bolus.daily_total_exceeded':
        return '超过个性化日总量阈值，已提示，仍可下发。';
      default:
        return issue.message;
    }
  }

  String _bolusDispatchMessage(PatchPumpValidationResult validation) {
    final lines = validation.warnings
        .where((issue) => issue.code != 'bolus.recent_dose')
        .map(_bolusWarningText)
        .toList();
    if (lines.isEmpty) {
      return 'APP 将下发指令控制泵执行本次大剂量输注，请确保泵已正确佩戴。';
    }
    return '${lines.join('\n')}\n确认下发 ${_formatDose(_current.amount)} U 大剂量到泵？';
  }

  Future<bool> _confirmRecentBolus(
    PatchPumpSnapshot snapshot,
    PatchPumpValidationResult validation,
  ) {
    final last = snapshot.lastBolus;
    final lastHint = last == null
        ? '距上次大剂量不足1小时，是否继续输注？'
        : '距上次大剂量（${formatPatchPumpAmount(last.doseX100)}U  ${formatPatchPumpClock(last.finishedAt)}）不足1小时，是否继续输注？';
    var info = '剂量 ${_formatDose(_current.amount)} U　注射方式 ${_bolusTypeLabel()}';
    if (_current.type != PumpBolusPresetType.normal) {
      info += '　持续时长 ${_current.durationMin} 分钟';
    }
    final extra = validation.warnings
        .where((issue) => issue.code != 'bolus.recent_dose')
        .map(_bolusWarningText)
        .toList();
    final warnPrefix = extra.isEmpty ? '' : '${extra.join('\n')}\n\n';
    return confirmPatchPumpAction(
      context,
      title: '确认输注',
      message: '$info\n\n$warnPrefix$lastHint',
      confirmLabel: '确认输注',
    );
  }
}

class _PatchPumpBolusChartLayout {
  const _PatchPumpBolusChartLayout({
    required this.usesChartPager,
    required this.pageRows,
  });

  final bool usesChartPager;
  final List<List<Widget>> pageRows;

  int get pageCount => pageRows.length;
}
