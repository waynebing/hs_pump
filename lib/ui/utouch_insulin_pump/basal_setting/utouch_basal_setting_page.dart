import 'dart:math' as math;

import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/common_widget/app_page_scroll_physics.dart';
import 'package:ecare_health_flutter/common_widget/bottom_sheet_picker.dart';
import 'package:ecare_health_flutter/common_widget/stepper_repeat_button.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/basal_setting/utouch_basal_chart_layout.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/basal_setting/utouch_basal_setting_logic.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_setting_state.dart';
import 'package:ecare_health_flutter/utils/input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// 联影泵基础率设置页。
class UtouchBasalSettingPage extends StatefulWidget {
  const UtouchBasalSettingPage({super.key});

  @override
  State<UtouchBasalSettingPage> createState() => _UtouchBasalSettingPageState();
}

class _UtouchBasalSettingPageState extends State<UtouchBasalSettingPage>
    with HorizontalPageDragGuard {
  final UtouchBasalSettingLogic logic = Get.put(UtouchBasalSettingLogic());
  final PumpBasalSettingState state = Get.find<UtouchBasalSettingLogic>().state;

  PageController? _chartPageController;
  int? _lastSyncedChartPage;
  int? _lastChartPageCount;
  int? _boundChartPagerEpoch;
  bool _programmaticChartPageChange = false;
  bool _ignoreChartPageCallbacks = false;
  bool _chartPageSyncScheduled = false;

  final TextEditingController _rateController = TextEditingController();
  final FocusNode _rateFocus = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _rateFieldKey = GlobalKey();

  static const Color _chartGreen = Color(0xFF8FD9A8);
  static const Color _chartGreenDeep = Color(0xFF8FD9A8);
  /// 柱图单段最小宽度：窄于此时长比例宽度则固定为该值，以便显示起止时间。
  static const double _chartSegmentMinWidth = 54;
  static const LinearGradient _selectedSegmentGradient = LinearGradient(
    begin: Alignment.centerRight,
    end: Alignment.centerLeft,
    colors: [COLOR_PRIMARY, Color(0xFF6AA5FF)],
  );

  @override
  void initState() {
    super.initState();
    _rateFocus.addListener(_scrollRateFieldIntoView);
  }

  @override
  void dispose() {
    _rateFocus.removeListener(_scrollRateFieldIntoView);
    _chartPageController?.dispose();
    _scrollController.dispose();
    _rateController.dispose();
    _rateFocus.dispose();
    super.dispose();
  }

  void _scrollRateFieldIntoView() {
    if (!_rateFocus.hasFocus) {
      return;
    }
    _scrollFieldIntoView(_rateFieldKey);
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

  void _syncRateFieldController(double rate) {
    if (!_rateFocus.hasFocus) {
      final text = _formatRate(rate);
      if (_rateController.text != text) {
        _rateController.text = text;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    return CommonCustomScaffold(
      context: context,
      title: '基础率',
      navBackgroundColor: Colors.white,
      pageBackgroundColor: Colors.white,
      titleColor: Colors.black,
      leftImage: Image.asset(ImageConfig.pageBack, height: 18.w, width: 18.w),
      leftImageColor: Colors.black,
      needSafeArea: false,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        bottom: false,
        child: GetBuilder<UtouchBasalSettingLogic>(
          builder: (_) {
            _syncChartPageController();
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
                  _modeHeader(),
                  SizedBox(height: 22.w),
                  _chartCard(),
                  SizedBox(height: 22.w),
                  _segmentEditorCard(),
                  SizedBox(height: 32.w),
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
    return Align(
      alignment: Alignment.center,
      child: CommonStyleButton(
        style: CommonButtonStyles.mainButtonStyle,
        onPressed: state.saving ? null : logic.save,
        child: Text(
          '下发',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            color: state.saving ? COLOR_666666 : Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _modeHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(width: 12.w),
        Text(
          '日总量: ',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_14,
            color: COLOR_666666,
          ),
        ),
        Text(
          logic.dailyTotalText(),
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_14,
            color: Colors.black,
          ),
        ),
        Spacer(),
        _modeSelector()
      ],
    );
  }

  Widget _modeSelector() {
    final options = PumpBasalSettingState.segmentModeOptions;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6.w),
        border: Border.all(color: COLOR_9BC3FA),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5.w),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          child: IntrinsicHeight(
            child: Row(
              children: List.generate(options.length, (index) {
                final count = options[index];
                final selected = logic.isModeSelected(count);
                final isLast = index == options.length - 1;
                return GestureDetector(
                  onTap: () => logic.selectMode(count),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 45.w,
                    height: 30.w,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: selected ? _selectedSegmentGradient : null,
                      border: isLast
                          ? null
                          : Border(
                              right: BorderSide(
                                color: COLOR_0267F3.withValues(alpha: 0.4),
                              ),
                            ),
                    ),
                    child: Text(
                      logic.modeLabel(count),
                      style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_12,
                        color: selected ? Colors.white : COLOR_PRIMARY.withValues(alpha: 0.73),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chartCard() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(0.w, 14.w, 0.w, 10.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.w),
        border: Border.all(color: COLOR_E5E5E5),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 200.w,
            child: logic.usesChartPager
                ? _pagedChart()
                : _chartRowForRange(0, state.segments.length),
          ),
          if (logic.usesChartPager) ...[
            SizedBox(height: 8.w),
            Center(child: _chartPageIndicator()),
          ],
        ],
      ),
    );
  }

  Widget _pagedChart() {
    final pageCount = logic.chartPageCount;
    return wrapHorizontalPageView(
      PageView.builder(
        key: ValueKey('basal-pager-${state.chartPagerEpoch}-$pageCount'),
        controller: _chartPageController,
        physics: AppPageScrollPhysics.horizontal(),
        itemCount: pageCount,
        onPageChanged: _onChartPageChanged,
        itemBuilder: (context, pageIndex) {
          final start = logic.chartPageStart(pageIndex);
          final end = logic.chartPageEnd(pageIndex);
          return _chartRowForRange(start, end);
        },
      ),
    );
  }

  void _onChartPageChanged(int page) {
    if (_programmaticChartPageChange || _ignoreChartPageCallbacks) return;
    _lastSyncedChartPage = page;
    logic.onChartPageChanged(page);
  }

  Widget _chartPageIndicator() {
    final pageCount = logic.chartPageCount;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(pageCount, (index) {
        final active = state.chartPageIndex == index;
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

  void _syncChartPageController() {
    if (!logic.usesChartPager) {
      if (_chartPageController != null) {
        _chartPageController!.dispose();
        _chartPageController = null;
        _lastSyncedChartPage = null;
        _lastChartPageCount = null;
        _boundChartPagerEpoch = null;
      }
      return;
    }

    final targetPage =
        state.chartPageIndex.clamp(0, logic.chartPageCount - 1).toInt();
    final pageCount = logic.chartPageCount;
    final pagerEpoch = state.chartPagerEpoch;

    final shouldRecreateController = _chartPageController == null ||
        _lastChartPageCount != pageCount ||
        _boundChartPagerEpoch != pagerEpoch;

    if (shouldRecreateController) {
      _ignoreChartPageCallbacks = true;
      _chartPageController?.dispose();
      _chartPageController = PageController(initialPage: targetPage);
      _lastChartPageCount = pageCount;
      _boundChartPagerEpoch = pagerEpoch;
      _lastSyncedChartPage = targetPage;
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
      if (!mounted || _chartPageController == null) return;
      final latestTarget =
          state.chartPageIndex.clamp(0, logic.chartPageCount - 1).toInt();
      if (!_chartPageController!.hasClients) {
        _lastSyncedChartPage = latestTarget;
        return;
      }
      final current = _chartPageController!.page?.round() ?? latestTarget;
      if (current != latestTarget) {
        _programmaticChartPageChange = true;
        _chartPageController!.jumpToPage(latestTarget);
        _programmaticChartPageChange = false;
      }
      _lastSyncedChartPage = latestTarget;
    });
  }

  Widget _chartRowForRange(int start, int endExclusive) {
    if (start >= endExclusive || start >= state.segments.length) {
      return const SizedBox.shrink();
    }
    final end = math.min(endExclusive, state.segments.length);
    final count = end - start;
    final flexMinutes = List<int>.generate(
      count,
      (offset) => math.max(1, state.segments[start + offset].flexMinutes),
    );
    final minWidth = _chartSegmentMinWidth.w;

    return LayoutBuilder(
      builder: (context, constraints) {
        final widths = UtouchBasalChartLayout.segmentDisplayWidths(
          totalWidth: constraints.maxWidth,
          flexMinutes: flexMinutes,
          minSegmentWidth: minWidth,
        );
        final contentWidth = UtouchBasalChartLayout.contentWidth(widths);
        final chartBody = _chartRowContent(
          start: start,
          endExclusive: end,
          widths: widths,
          contentWidth: contentWidth,
        );

        if (contentWidth > constraints.maxWidth + 0.5) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: contentWidth,
              child: chartBody,
            ),
          );
        }
        return chartBody;
      },
    );
  }

  static const double _chartTimeRowHeight = 14;

  Widget _chartRowContent({
    required int start,
    required int endExclusive,
    required List<double> widths,
    required double contentWidth,
  }) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(endExclusive - start, (offset) {
            final index = start + offset;
            return SizedBox(
              width: widths[offset],
              child: _chartBar(index),
            );
          }),
        ),
        SizedBox(height: 4.w),
        SizedBox(
          height: _chartTimeRowHeight.w,
          width: contentWidth,
          child: Stack(
            clipBehavior: Clip.none,
            children: _boundaryTimeLabels(
              start: start,
              endExclusive: endExclusive,
              widths: widths,
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _boundaryTimeLabels({
    required int start,
    required int endExclusive,
    required List<double> widths,
  }) {
    if (state.segments.isEmpty || widths.isEmpty) {
      return const [];
    }
    final labels = <Widget>[];
    final count = endExclusive - start;

    // 左端：文字从交界点向右延伸（00:00 / 分页左缘）。
    labels.add(
      _edgeTimeLabel(state.segments[start].startLabel, alignRight: false),
    );

    // 页内段间交界：中心对齐交界点。
    var junctionX = 0.0;
    for (var offset = 0; offset < count - 1; offset++) {
      junctionX += widths[offset];
      final boundaryIndex = start + offset;
      labels.add(
        _centeredTimeLabel(
          state.segments[boundaryIndex].endLabel,
          left: junctionX,
        ),
      );
    }

    // 右端：文字从交界点向左延伸（24:00 / 分页右缘）。
    final lastEndLabel = state.segments[endExclusive - 1].endLabel;
    labels.add(
      _edgeTimeLabel(lastEndLabel, alignRight: true),
    );

    return labels;
  }

  TextStyle get _chartTimeTextStyle => TextStyle(
        fontSize: CommonTextStyles.TEXT_SIZE_10,
        color: COLOR_999999,
      );

  Widget _centeredTimeLabel(String text, {required double left}) {
    return Positioned(
      left: left,
      top: 0,
      child: FractionalTranslation(
        translation: const Offset(-0.5, 0),
        child: Text(text, maxLines: 1, style: _chartTimeTextStyle),
      ),
    );
  }

  Widget _edgeTimeLabel(
    String text, {
    required bool alignRight,
  }) {
    return Positioned(
      left: alignRight ? null : 0,
      right: alignRight ? 0 : null,
      top: 0,
      child: Text(
        text,
        maxLines: 1,
        textAlign: alignRight ? TextAlign.right : TextAlign.left,
        style: _chartTimeTextStyle,
      ),
    );
  }

  Widget _chartBar(int index) {
    final seg = state.segments[index];
    final selected = state.selectedSegmentIndex == index;
    final maxRate = state.segments
        .map((e) => e.rateUph)
        .fold<double>(0, (a, b) => a > b ? a : b);
    final ratio =
        maxRate <= 0 ? 0.0 : (seg.rateUph / maxRate).clamp(0.08, 1.0);
    final barHeight = 150.w * ratio;

    return GestureDetector(
      onTap: () => logic.selectSegment(index),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 0.5.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            SizedBox(
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: Text(
                  _formatRate(seg.rateUph),
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: selected
                        ? CommonTextStyles.TEXT_SIZE_14
                        : CommonTextStyles.TEXT_SIZE_11,
                    color: selected ? COLOR_63AE88 : COLOR_666666,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            SizedBox(height: 6.w),
            Container(
              height: barHeight,
              decoration: BoxDecoration(
                color: selected ? _chartGreenDeep.withValues(alpha: 0.65) : Colors.white,
                border: Border.all(
                  color: COLOR_63AE88,
                  width: 1.w,
                ),
                gradient: selected
                    ? null
                    : LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          _chartGreen.withValues(alpha: 0.25),
                          _chartGreen.withValues(alpha: 0.05),
                          Colors.transparent,
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _segmentEditorCard() {
    final seg = logic.selectedSegment;
    if (seg == null) return const SizedBox.shrink();

    _syncRateFieldController(seg.rateUph);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(15.w, 15.w, 15.w, 32.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.w),
        boxShadow: cardBoxShadows(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '第${logic.selectedLogicalIndex + 1}段',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              fontWeight: FontWeight.w600,
              color: Colors.black,
            ),
          ),
          SizedBox(height: 12.w),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _timeBlock(
                  label: '开始时间',
                  value: seg.startLabel,
                  enabled: false,
                ),
              ),
              SizedBox(width: 33.w),
              Expanded(
                child: _timeBlock(
                  label: '结束时间',
                  value: seg.endLabel,
                  enabled: logic.canEditEndTime,
                  onPick: logic.canEditEndTime ? _pickEndTime : null,
                ),
              ),
            ],
          ),
          SizedBox(height: 20.w),
          Text(
            '基础率 (U/h)',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_14,
              color: COLOR_666666,
            ),
          ),
          SizedBox(height: 4.w),
          KeyedSubtree(
            key: _rateFieldKey,
            child: _rateStepper(),
          ),
        ],
      ),
    );
  }

  Widget _rateStepper() {
    final canDecrease = logic.canAdjustSelectedRate(
      -logic.rateStep,
      rawText: _rateController.text,
    );
    final canIncrease = logic.canAdjustSelectedRate(
      logic.rateStep,
      rawText: _rateController.text,
    );

    return Container(
      height: 46.w,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10.w),
        border: Border.all(
          color: COLOR_DCDEE0,
          width: 1.w,
        ),
      ),
      child: Row(
        children: [
          StepperRepeatButton(
            asset: ImageConfig.imgTimeReduce,
            enabled: canDecrease,
            onStep: () => _stepSelectedRate(-logic.rateStep),
          ),
          Expanded(
            child: TextField(
              controller: _rateController,
              focusNode: _rateFocus,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_18,
                color: COLOR_333333,
                fontWeight: FontWeight.w600,
              ),
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
              inputFormatters: [
                MaxDecimalInputFormatter(
                  maxValue: logic.effectiveMaxRate,
                  onExceedMax: logic.toastMaxBasalLimit,
                ),
              ],
              onSubmitted: logic.applySelectedRateInput,
              onEditingComplete: () {
                logic.applySelectedRateInput(_rateController.text);
                _rateFocus.unfocus();
              },
              onTapOutside: (_) {
                if (_rateFocus.hasFocus) {
                  logic.applySelectedRateInput(_rateController.text);
                  _rateFocus.unfocus();
                }
              },
            ),
          ),
          StepperRepeatButton(
            asset: ImageConfig.imgTimeAdd,
            enabled: canIncrease,
            onStep: () => _stepSelectedRate(logic.rateStep),
          ),
        ],
      ),
    );
  }

  Widget _timeBlock({
    required String label,
    required String value,
    required bool enabled,
    VoidCallback? onPick,
  }) {
    final box = _timeValueBox(
      value: value,
      enabled: enabled,
      showArrow: enabled && onPick != null,
    );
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
        if (onPick != null)
          GestureDetector(onTap: onPick, child: box)
        else
          box,
      ],
    );
  }

  Widget _timeValueBox({
    required String value,
    required bool enabled,
    bool showArrow = false,
  }) {
    return Container(
      height: 36.w,
      padding: EdgeInsets.symmetric(horizontal: 12.w),
      decoration: BoxDecoration(
        color: enabled ? Colors.white : COLOR_F8F9FB,
        borderRadius: BorderRadius.circular(10.w),
        border: Border.all(
          color: COLOR_DCDEE0,
          width: 1.w,
        ),
      ),
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_14,
              color: enabled ? Colors.black : COLOR_C8C9CC,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (showArrow) ...[
            SizedBox(width: 4.w),
            Icon(Icons.keyboard_arrow_down, size: 18.w, color: COLOR_666666),
          ],
        ],
      ),
    );
  }

  String _formatRate(double rate) {
    return InsulinDosageFormat.forDoseDisplay(rate);
  }

  bool _stepSelectedRate(double delta) {
    if (!logic.adjustSelectedRate(delta, rawText: _rateController.text)) {
      return false;
    }
    final index = logic.selectedLogicalIndex;
    if (index < 0 || index >= logic.state.logicalRates.length) {
      return false;
    }
    _rateController.text = _formatRate(logic.state.logicalRates[index]);
    return true;
  }

  void _pickEndTime() {
    final seg = logic.selectedSegment;
    if (seg == null) return;
    final options = logic.endTimeOptions();
    if (options.isEmpty) return;
    var initial = logic.endTimePickerInitialIndex();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12.w)),
      ),
      builder: (ctx) {
        return BottomSheetPicker(
          initialIndex: initial,
          items: options,
          onItemSelected: (index) {
            logic.updateSelectedEndTime(options[index]);
          },
        );
      },
    );
  }
}
