import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/common_widget/app_page_scroll_physics.dart';
import 'package:ecare_health_flutter/common_widget/stepper_repeat_button.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_bolus_meal_setting.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_temp_bolus_item.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/bolus_setting/utouch_bolus_setting_logic.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/bolus_setting/utouch_bolus_setting_state.dart';
import 'package:ecare_health_flutter/utils/input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// 联影泵大剂量（预设）设置页。
class UtouchBolusSettingPage extends StatefulWidget {
  const UtouchBolusSettingPage({super.key});

  @override
  State<UtouchBolusSettingPage> createState() => _UtouchBolusSettingPageState();
}

class _UtouchBolusSettingPageState extends State<UtouchBolusSettingPage>
    with HorizontalPageDragGuard {
  final UtouchBolusSettingLogic logic = Get.put(UtouchBolusSettingLogic());
  final UtouchBolusSettingState state = Get.find<UtouchBolusSettingLogic>().state;

  static const Color _chartOrange = Color(0xFFFED181);
  static const Color _chartOrangeDeep = Color(0xFFFDA204);
  static const Color _chartGrayDeep = Color(0xFFCCCCCC);
  static const double _presetTypeItemHeight = 44;
  static const double _presetTypeDropdownHeight = _presetTypeItemHeight * 3;
  static const int _maxBarsPerPage = 5;

  bool _presetTypeDropdownExpanded = false;
  final LayerLink _presetTypeLayerLink = LayerLink();
  final GlobalKey _presetTypeAnchorKey = GlobalKey();
  OverlayEntry? _presetTypeOverlayEntry;

  final TextEditingController _totalDoseController = TextEditingController();
  final TextEditingController _squareDoseController = TextEditingController();
  final FocusNode _totalDoseFocus = FocusNode();
  final FocusNode _squareDoseFocus = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _totalDoseFieldKey = GlobalKey();
  final GlobalKey _squareDoseFieldKey = GlobalKey();

  PageController? _chartPageController;
  int _chartPageIndex = 0;
  int? _lastChartPageCount;
  int? _lastSyncedChartPage;
  int _chartPagerEpoch = 0;
  String? _lastChartSelectionKey;
  bool _ignoreChartPageCallbacks = false;
  bool _chartPageSyncScheduled = false;
  bool _scrollChartToSelectionAfterAdd = false;

  String _chartSelectionKey() {
    if (state.selectionKind == BolusSelectionKind.temp) {
      return 'temp:${logic.selectedTempItem?.id}';
    }
    return 'preset:${state.selectedMealIndex}';
  }

  @override
  void initState() {
    super.initState();
    _totalDoseFocus.addListener(_scrollTotalDoseFieldIntoView);
    _squareDoseFocus.addListener(_scrollSquareDoseFieldIntoView);
  }

  void _scrollTotalDoseFieldIntoView() {
    if (!_totalDoseFocus.hasFocus) {
      return;
    }
    _scrollFieldIntoView(_totalDoseFieldKey);
  }

  void _scrollSquareDoseFieldIntoView() {
    if (!_squareDoseFocus.hasFocus) {
      return;
    }
    _scrollFieldIntoView(_squareDoseFieldKey);
  }

  void _scrollFieldIntoView(GlobalKey fieldKey) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final fieldContext = fieldKey.currentContext;
        if (fieldContext == null || !mounted) {
          return;
        }
        Scrollable.ensureVisible(
          fieldContext,
          alignment: 0.45,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      });
    });
  }

  @override
  void dispose() {
    _totalDoseFocus.removeListener(_scrollTotalDoseFieldIntoView);
    _squareDoseFocus.removeListener(_scrollSquareDoseFieldIntoView);
    _removePresetTypeOverlay();
    _chartPageController?.dispose();
    _scrollController.dispose();
    _totalDoseController.dispose();
    _squareDoseController.dispose();
    _totalDoseFocus.dispose();
    _squareDoseFocus.dispose();
    super.dispose();
  }

  void _syncDoseFieldControllers(PumpBolusMealSetting meal) {
    if (!_totalDoseFocus.hasFocus) {
      final text = _formatDose(meal.totalUnits);
      if (_totalDoseController.text != text) {
        _totalDoseController.text = text;
      }
    }
    if (!_squareDoseFocus.hasFocus) {
      final text = _formatDose(meal.squareUnits);
      if (_squareDoseController.text != text) {
        _squareDoseController.text = text;
      }
    }
  }

  bool _stepTotalDose(double delta) {
    if (!logic.adjustTotal(delta, rawText: _totalDoseController.text)) {
      return false;
    }
    final meal = logic.editorMeal;
    if (meal == null) {
      return false;
    }
    _totalDoseController.text = _formatDose(meal.totalUnits);
    return true;
  }

  bool _stepSquareDose(double delta) {
    if (!logic.adjustSquare(delta, rawText: _squareDoseController.text)) {
      return false;
    }
    final meal = logic.editorMeal;
    if (meal == null) {
      return false;
    }
    _squareDoseController.text = _formatDose(meal.squareUnits);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    return CommonCustomScaffold(
      context: context,
      title: '大剂量',
      navBackgroundColor: Colors.white,
      pageBackgroundColor: Colors.white,
      titleColor: Colors.black,
      leftImage: Image.asset(ImageConfig.pageBack, height: 18.w, width: 18.w),
      leftImageColor: COLOR_333333,
      needSafeArea: false,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        bottom: false,
        child: GetBuilder<UtouchBolusSettingLogic>(
          builder: (_) {
            return SingleChildScrollView(
              controller: _scrollController,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.only(
                left: 12.w,
                right: 12.w,
                top: 15.w,
                bottom: bottomInset + bottomSafe + 24.w,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _summaryHeader(),
                  SizedBox(height: 12.w),
                  _chartCard(),
                  SizedBox(height: 16.w),
                  _mealEditorCard(),
                  SizedBox(height: 24.w),
                  _dispatchButton(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _dispatchButton() {
    if (logic.shouldHideDispatchButton) {
      return const SizedBox.shrink();
    }
    final readOnly = logic.isReadOnlySelection;
    return Align(
      alignment: Alignment.center,
      child: CommonStyleButton(
        style: CommonButtonStyles.mainButtonStyle,
        onPressed: state.saving || readOnly ? null : logic.save,
        child: Text(
          '下发',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            color: state.saving || readOnly ? COLOR_666666 : Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _summaryHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(width: 12.w),
        Text(
          '日总量: ',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_14,
            color: COLOR_666666,
            height: 1,
          ),
        ),
        Text(
          logic.dailyTotalText(),
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_14,
            color: Colors.black,
            height: 1,
          ),
        ),
        const Spacer(),
        GestureDetector(
          onTap: _onAddTempBolus,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 4.w, horizontal: 4.w),
            child: Text(
              '新增临时大剂量',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_14,
                color: COLOR_PRIMARY,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _onAddTempBolus() {
    logic.addTempBolus();
    _scrollChartToSelectionAfterAdd = true;
  }

  double _barSlotWidth(double availableWidth) {
    return availableWidth / _maxBarsPerPage;
  }

  List<Widget> _buildFixedFiveSlotRowChildren(
    double availableWidth, {
    required List<PumpTempBolusItem> temps,
    int tempStartIndex = 0,
  }) {
    final barSlotWidth = _barSlotWidth(availableWidth);

    Widget mealSlot(int index) {
      if (index >= state.meals.length) {
        return SizedBox(width: barSlotWidth);
      }
      return SizedBox(
        width: barSlotWidth,
        child: _presetChartBar(index),
      );
    }

    Widget tempSlot(int slotIndex) {
      final tempIndex = tempStartIndex + slotIndex;
      if (tempIndex >= temps.length) {
        return SizedBox(width: barSlotWidth);
      }
      return SizedBox(
        width: barSlotWidth,
        child: _tempChartBar(temps[tempIndex], tempIndex),
      );
    }

    return [
      mealSlot(0),
      mealSlot(1),
      mealSlot(2),
      tempSlot(0),
      tempSlot(1),
    ];
  }

  /// 第一页满后：5 槽均为临时大剂量，从左向右排列（不再预留三餐空位）。
  List<Widget> _buildTempOnlyFiveSlotRowChildren(
    double availableWidth, {
    required List<PumpTempBolusItem> temps,
    required int tempStartIndex,
  }) {
    final barSlotWidth = _barSlotWidth(availableWidth);
    return List.generate(_maxBarsPerPage, (slotIndex) {
      final tempIndex = tempStartIndex + slotIndex;
      if (tempIndex >= temps.length) {
        return SizedBox(width: barSlotWidth);
      }
      return SizedBox(
        width: barSlotWidth,
        child: _tempChartBar(temps[tempIndex], tempIndex),
      );
    });
  }

  _BolusChartLayout _buildChartLayout(double availableWidth) {
    final temps = state.visibleTempBoluses;
    final pageRows = <List<Widget>>[];
    final pageMetas = <_BolusChartPageMeta>[];

    pageMetas.add(const _BolusChartPageMeta(isFirstPage: true, tempStart: 0));
    pageRows.add(
      _buildFixedFiveSlotRowChildren(
        availableWidth,
        temps: temps,
        tempStartIndex: 0,
      ),
    );

    for (var start = 2; start < temps.length; start += _maxBarsPerPage) {
      pageMetas.add(_BolusChartPageMeta(isFirstPage: false, tempStart: start));
      pageRows.add(
        _buildTempOnlyFiveSlotRowChildren(
          availableWidth,
          temps: temps,
          tempStartIndex: start,
        ),
      );
    }

    return _BolusChartLayout(
      usesChartPager: pageRows.length > 1,
      pageRows: pageRows,
      pageMetas: pageMetas,
      pageWidth: availableWidth,
    );
  }

  Widget _buildStaticChartRow(double availableWidth) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: _buildFixedFiveSlotRowChildren(
        availableWidth,
        temps: state.visibleTempBoluses,
      ),
    );
  }

  int _resolveChartPageForSelection(_BolusChartLayout layout) {
    if (!layout.usesChartPager) {
      return 0;
    }
    if (state.selectionKind == BolusSelectionKind.temp) {
      final temp = logic.selectedTempItem;
      if (temp != null) {
        final visibleIndex =
            state.visibleTempBoluses.indexWhere((item) => item.id == temp.id);
        if (visibleIndex >= 0) {
          return layout.pageIndexForTempVisibleIndex(visibleIndex);
        }
      }
    }
    return _chartPageIndex.clamp(0, layout.pageCount - 1);
  }

  void _syncChartPageController(_BolusChartLayout layout) {
    if (!layout.usesChartPager) {
      if (_chartPageController != null) {
        _chartPageController!.dispose();
        _chartPageController = null;
        _lastChartPageCount = null;
        _lastSyncedChartPage = null;
        _chartPageIndex = 0;
        _lastChartSelectionKey = null;
      }
      _scrollChartToSelectionAfterAdd = false;
      return;
    }

    if (_scrollChartToSelectionAfterAdd) {
      _lastChartSelectionKey = _chartSelectionKey();
      _chartPageIndex = _resolveChartPageForSelection(layout);
      final targetPage = _chartPageIndex.clamp(0, layout.pageCount - 1);
      _ignoreChartPageCallbacks = true;
      _chartPageController?.dispose();
      _chartPageController = PageController(initialPage: targetPage);
      _lastChartPageCount = layout.pageCount;
      _lastSyncedChartPage = targetPage;
      _chartPageIndex = targetPage;
      _chartPagerEpoch += 1;
      _scrollChartToSelectionAfterAdd = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _ignoreChartPageCallbacks = false;
      });
      return;
    }

    final selectionKey = _chartSelectionKey();
    final selectionChanged = selectionKey != _lastChartSelectionKey;
    if (selectionChanged) {
      _lastChartSelectionKey = selectionKey;
      _chartPageIndex = _resolveChartPageForSelection(layout);
    }

    final targetPage = _chartPageIndex.clamp(0, layout.pageCount - 1);
    final pageCount = layout.pageCount;
    final pageCountChanged = _lastChartPageCount != pageCount;

    final shouldRecreateController =
        _chartPageController == null || pageCountChanged;

    if (shouldRecreateController) {
      _ignoreChartPageCallbacks = true;
      _chartPageController?.dispose();
      _chartPageController = PageController(initialPage: targetPage);
      _lastChartPageCount = pageCount;
      _lastSyncedChartPage = targetPage;
      _chartPageIndex = targetPage;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _ignoreChartPageCallbacks = false;
      });
      return;
    }

    if (_lastSyncedChartPage == targetPage) {
      return;
    }

    if (_chartPageSyncScheduled) {
      return;
    }
    if (horizontalPageUserDragging) {
      return;
    }
    _chartPageSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _chartPageSyncScheduled = false;
      if (!mounted || _chartPageController == null) {
        return;
      }
      final latestTarget =
          _chartPageIndex.clamp(0, layout.pageCount - 1);
      if (!_chartPageController!.hasClients) {
        _lastSyncedChartPage = latestTarget;
        return;
      }
      final current =
          _chartPageController!.page?.round() ?? latestTarget;
      if (current != latestTarget) {
        _ignoreChartPageCallbacks = true;
        _chartPageController!.jumpToPage(latestTarget);
        _ignoreChartPageCallbacks = false;
      }
      _lastSyncedChartPage = latestTarget;
      if (mounted && _chartPageIndex != latestTarget) {
        setState(() => _chartPageIndex = latestTarget);
      }
    });
  }

  Widget _chartCard() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(10.w, 5.w, 10.w, 10.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.w),
        border: Border.all(color: COLOR_DEDEDE),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final layout = _buildChartLayout(constraints.maxWidth);
          _syncChartPageController(layout);

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 155.w,
                child: layout.usesChartPager
                    ? _pagedChart(layout)
                    : _buildStaticChartRow(constraints.maxWidth),
              ),
              if (layout.usesChartPager) ...[
                SizedBox(height: 8.w),
                Center(child: _chartPageIndicator(layout.pageCount)),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _pagedChart(_BolusChartLayout layout) {
    return wrapHorizontalPageView(
      PageView.builder(
        key: ValueKey('bolus-pager-${_chartPagerEpoch}-${layout.pageCount}'),
        controller: _chartPageController,
        physics: AppPageScrollPhysics.horizontal(),
        itemCount: layout.pageCount,
        onPageChanged: (page) {
          if (_ignoreChartPageCallbacks || !mounted) {
            return;
          }
          _lastSyncedChartPage = page;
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

  double _chartMaxDose() {
    var maxDose = state.meals.map((e) => e.chartUnits).fold<double>(0, (a, b) => a > b ? a : b);
    for (final temp in state.visibleTempBoluses) {
      if (temp.chartUnits > maxDose) {
        maxDose = temp.chartUnits;
      }
    }
    return maxDose;
  }

  Widget _presetChartBar(int index) {
    final meal = state.meals[index];
    final selected =
        state.selectionKind == BolusSelectionKind.preset &&
            state.selectedMealIndex == index;
    return _buildChartBar(
      dose: meal.chartUnits,
      label: meal.name,
      selected: selected,
      isTempBar: false,
      onTap: () => _selectPreset(index),
    );
  }

  Widget _tempChartBar(PumpTempBolusItem item, int visibleIndex) {
    final selected =
        state.selectionKind == BolusSelectionKind.temp &&
            logic.selectedTempItem?.id == item.id;
    return _buildChartBar(
      dose: item.chartUnits,
      label: logic.tempBolusLabel(item, visibleIndex),
      selected: selected,
      isTempBar: true,
      tempDispatched: item.dispatched,
      onTap: () => _selectTemp(visibleIndex),
    );
  }

  Widget _buildChartBar({
    required double dose,
    required String label,
    required bool selected,
    required VoidCallback onTap,
    bool isTempBar = false,
    bool tempDispatched = false,
  }) {
    final maxDose = _chartMaxDose();
    final ratio = maxDose <= 0 || dose <= 0
        ? 0.0
        : (dose / maxDose).clamp(0.12, 1.0);
    final barHeight = 110.w * ratio;
    final highlightSelected = selected;
    final Color deepColor;
    final Color textColor;
    final Color topTextColor;
    if (isTempBar && tempDispatched) {
      deepColor = _chartGrayDeep;
      textColor = COLOR_999999;
      topTextColor = COLOR_999999;
    } else if (isTempBar) {
      deepColor = highlightSelected ? _chartOrangeDeep : _chartOrange;
      textColor = highlightSelected ? _chartOrangeDeep : COLOR_999999;
      topTextColor = highlightSelected ? _chartOrangeDeep : COLOR_666666;
    } else {
      deepColor = highlightSelected ? _chartOrangeDeep : _chartOrange;
      textColor = highlightSelected ? _chartOrangeDeep : COLOR_999999;
      topTextColor = highlightSelected ? _chartOrangeDeep : COLOR_666666;
    }

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            _formatDose(dose),
            style: TextStyle(
              fontSize: highlightSelected
                  ? CommonTextStyles.TEXT_SIZE_14
                  : CommonTextStyles.TEXT_SIZE_11,
              color: topTextColor,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 6.w),
          Container(
            height: barHeight,
            width: 10.w,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(5.w),
                topRight: Radius.circular(5.w),
              ),
              color: deepColor,
            ),
          ),
          SizedBox(height: 4.w),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: Text(
                label,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_10,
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

  Widget _mealEditorCard() {
    final meal = logic.editorMeal;
    if (meal == null) return const SizedBox.shrink();

    _syncDoseFieldControllers(meal);
    final readOnly = logic.isReadOnlySelection;
    final isTemp = logic.isTempSelection;
    final showDelete = isTemp && !readOnly;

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
                    meal.name,
                    style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_16,
                      fontWeight: FontWeight.w500,
                      color: readOnly ? COLOR_999999 : Colors.black,
                    ),
                  ),
                ),
              ),
              if (showDelete)
                GestureDetector(
                  onTap: logic.confirmDeleteSelectedTemp,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: EdgeInsets.only(left: 15.w, bottom: 15.w, top: 10.w),
                    child: Image.asset(
                      ImageConfig.imgPumpDeleteExtra,
                      width: 16.w,
                      height: 18.w,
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
          _presetTypeDropdown(meal, readOnly: readOnly),
          SizedBox(height: 18.w),
          _labeledDoseStepper(
            label: '总剂量 (U)',
            fieldKey: _totalDoseFieldKey,
            trailing: meal.type == PumpBolusPresetType.dual
                ? '常规: ${_formatDose(meal.normalUnits)}U'
                : null,
            controller: _totalDoseController,
            focusNode: _totalDoseFocus,
            readOnly: readOnly,
            canDecrease: logic.canAdjustTotal(
              -logic.doseStep,
              rawText: _totalDoseController.text,
            ),
            canIncrease: logic.canAdjustTotal(
              logic.doseStep,
              rawText: _totalDoseController.text,
            ),
            onDecrease: () => _stepTotalDose(-logic.doseStep),
            onIncrease: () => _stepTotalDose(logic.doseStep),
            onCommit: logic.applyTotalInput,
            inputFormatters: [
              MaxDecimalInputFormatter(
                maxValue: logic.maxTotalDose,
                onExceedMax: logic.toastMaxTotalDose,
              ),
            ],
          ),
          if (meal.type == PumpBolusPresetType.dual) ...[
            SizedBox(height: 16.w),
            _labeledDoseStepper(
              label: '方波剂量 (U)',
              fieldKey: _squareDoseFieldKey,
              controller: _squareDoseController,
              focusNode: _squareDoseFocus,
              readOnly: readOnly,
              canDecrease: logic.canAdjustSquare(
                -logic.doseStep,
                rawText: _squareDoseController.text,
              ),
              canIncrease: logic.canAdjustSquare(
                logic.doseStep,
                rawText: _squareDoseController.text,
              ),
              onDecrease: () => _stepSquareDose(-logic.doseStep),
              onIncrease: () => _stepSquareDose(logic.doseStep),
              onCommit: logic.applySquareInput,
              inputFormatters: [
                MaxDecimalInputFormatter(
                  maxValue: meal.totalUnits,
                  onExceedMax: () => logic.toastMaxSquareDose(meal.totalUnits),
                ),
              ],
            ),
          ],
          if (meal.type != PumpBolusPresetType.normal) ...[
            SizedBox(height: 16.w),
            _labeledStepper(
              label: '持续时间 (h)',
              value: _formatDuration(meal.durationHours),
              readOnly: readOnly,
              canDecrease: logic.canAdjustDuration(-logic.durationStep),
              canIncrease: logic.canAdjustDuration(logic.durationStep),
              onDecrease: () => logic.adjustDuration(-logic.durationStep),
              onIncrease: () => logic.adjustDuration(logic.durationStep),
            ),
          ],
        ],
      ),
    );
  }

  void _selectPreset(int index) {
    _closePresetTypeDropdown();
    logic.selectMeal(index);
  }

  void _selectTemp(int visibleIndex) {
    _closePresetTypeDropdown();
    logic.selectTemp(visibleIndex);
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

  void _togglePresetTypeDropdown(PumpBolusMealSetting meal, {required bool readOnly}) {
    if (readOnly) return;
    if (_presetTypeDropdownExpanded) {
      _closePresetTypeDropdown();
      return;
    }
    setState(() => _presetTypeDropdownExpanded = true);
    _showPresetTypeOverlay(meal);
  }

  void _showPresetTypeOverlay(PumpBolusMealSetting meal) {
    _removePresetTypeOverlay();
    final overlay = Overlay.of(context);
    _presetTypeOverlayEntry = OverlayEntry(
      builder: (overlayContext) {
        double menuWidth = MediaQuery.sizeOf(overlayContext).width;
        final RenderBox? anchorBox =
            _presetTypeAnchorKey.currentContext?.findRenderObject() as RenderBox?;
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
                child: _buildPresetTypeDropdownList(meal),
              ),
            ),
          ],
        );
      },
    );
    overlay.insert(_presetTypeOverlayEntry!);
  }

  Widget _presetTypeDropdown(PumpBolusMealSetting meal, {required bool readOnly}) {
    return CompositedTransformTarget(
      link: _presetTypeLayerLink,
      child: GestureDetector(
        onTap: () => _togglePresetTypeDropdown(meal, readOnly: readOnly),
        child: Container(
          key: _presetTypeAnchorKey,
          height: 44.w,
          padding: EdgeInsets.symmetric(horizontal: 12.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.all(Radius.circular(8.w)),
            color: readOnly ? COLOR_F6F7FB.withValues(alpha: 0.6) : COLOR_F6F7FB,
            border: Border.all(
              color: _presetTypeDropdownExpanded ? COLOR_PRIMARY : Colors.transparent,
              width: 1.w,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  meal.type.label,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: readOnly ? COLOR_999999 : COLOR_242424,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!readOnly)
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

  Widget _buildPresetTypeDropdownList(PumpBolusMealSetting meal) {
    final options = logic.presetTypeOptions;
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
          final selected = meal.type == type;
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
                        fontWeight: selected ? FontWeight.w500 : FontWeight.normal,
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
    logic.selectPresetType(type);
  }

  Widget _labeledDoseStepper({
    required String label,
    GlobalKey? fieldKey,
    required TextEditingController controller,
    required FocusNode focusNode,
    required bool readOnly,
    required bool canDecrease,
    required bool canIncrease,
    required bool Function() onDecrease,
    required bool Function() onIncrease,
    required void Function(String) onCommit,
    required List<TextInputFormatter> inputFormatters,
    String? trailing,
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
            readOnly: readOnly,
            canDecrease: canDecrease,
            canIncrease: canIncrease,
            onDecrease: onDecrease,
            onIncrease: onIncrease,
            onCommit: onCommit,
            inputFormatters: inputFormatters,
          ),
        ),
      ],
    );
  }

  Widget _editableDoseStepper({
    required TextEditingController controller,
    required FocusNode focusNode,
    required bool readOnly,
    required bool canDecrease,
    required bool canIncrease,
    required bool Function() onDecrease,
    required bool Function() onIncrease,
    required void Function(String) onCommit,
    required List<TextInputFormatter> inputFormatters,
  }) {
    return Container(
      height: 46.w,
      decoration: BoxDecoration(
        color: readOnly ? COLOR_F6F7FB.withValues(alpha: 0.6) : Colors.white,
        borderRadius: BorderRadius.circular(10.w),
        border: Border.all(color: COLOR_DCDEE0),
      ),
      child: Row(
        children: [
          StepperRepeatButton(
            asset: ImageConfig.imgTimeReduce,
            enabled: !readOnly && canDecrease,
            onStep: onDecrease,
          ),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              readOnly: readOnly,
              enabled: !readOnly,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_18,
                color: readOnly ? COLOR_999999 : COLOR_333333,
                fontWeight: FontWeight.w500,
              ),
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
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
          StepperRepeatButton(
            asset: ImageConfig.imgTimeAdd,
            enabled: !readOnly && canIncrease,
            onStep: onIncrease,
          ),
        ],
      ),
    );
  }

  Widget _labeledStepper({
    required String label,
    required String value,
    required bool readOnly,
    required bool canDecrease,
    required bool canIncrease,
    required bool Function() onDecrease,
    required bool Function() onIncrease,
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
        _stepper(
          value: value,
          readOnly: readOnly,
          canDecrease: canDecrease,
          canIncrease: canIncrease,
          onDecrease: onDecrease,
          onIncrease: onIncrease,
        ),
      ],
    );
  }

  Widget _stepper({
    required String value,
    required bool readOnly,
    required bool canDecrease,
    required bool canIncrease,
    required bool Function() onDecrease,
    required bool Function() onIncrease,
  }) {
    return Container(
      height: 46.w,
      decoration: BoxDecoration(
        color: readOnly ? COLOR_F6F7FB.withValues(alpha: 0.6) : COLOR_F6F7FB,
        borderRadius: BorderRadius.circular(10.w),
      ),
      child: Row(
        children: [
          StepperRepeatButton(
            asset: ImageConfig.imgTimeReduce,
            enabled: !readOnly && canDecrease,
            onStep: onDecrease,
          ),
          Expanded(
            child: Center(
              child: Text(
                value,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_18,
                  color: readOnly ? COLOR_999999 : Colors.black,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          StepperRepeatButton(
            asset: ImageConfig.imgTimeAdd,
            enabled: !readOnly && canIncrease,
            onStep: onIncrease,
          ),
        ],
      ),
    );
  }

  String _formatDose(double dose) {
    return InsulinDosageFormat.forDoseDisplay(dose);
  }

  String _formatDuration(double hours) {
    if (hours == hours.roundToDouble()) {
      return hours.toStringAsFixed(0);
    }
    return hours.toStringAsFixed(1);
  }
}

class _BolusChartLayout {
  const _BolusChartLayout({
    required this.usesChartPager,
    required this.pageRows,
    required this.pageMetas,
    required this.pageWidth,
  });

  final bool usesChartPager;
  final List<List<Widget>> pageRows;
  final List<_BolusChartPageMeta> pageMetas;
  final double pageWidth;

  int get pageCount => pageRows.length;

  int pageIndexForTempVisibleIndex(int visibleIndex) {
    if (visibleIndex <= 1) {
      return 0;
    }
    return 1 + (visibleIndex - 2) ~/ 5;
  }
}

class _BolusChartPageMeta {
  const _BolusChartPageMeta({
    required this.isFirstPage,
    required this.tempStart,
  });

  final bool isFirstPage;
  final int tempStart;
}
