import 'dart:async';
import 'patch_pump_run_progress.dart';
import 'dart:math' as math;

import 'package:ecare_health_flutter/common_widget/app_page_scroll_physics.dart';
import 'package:ecare_health_flutter/common_widget/bottom_sheet_picker.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_basal_template_store.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_safety_feature_store.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_temp_basal_preview.dart';
import 'package:ecare_health_flutter/pump/patch/presentation/patch_pump_view_model.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_basal_editor.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_basal_overlay_chart.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_temp_basal_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_wear_flow.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/basal_setting/utouch_basal_chart_layout.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_setting_state.dart';
import 'package:ecare_health_flutter/utils/input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 贴敷泵基础率页：样式对照原型 `basal-home`。
class PatchPumpBasalPage extends StatefulWidget {
  const PatchPumpBasalPage({
    super.key,
    required this.viewModel,
    this.wearMode = false,
  });

  final PatchPumpViewModel viewModel;
  final bool wearMode;

  @override
  State<PatchPumpBasalPage> createState() => _PatchPumpBasalPageState();
}

class _PatchPumpBasalPageState extends State<PatchPumpBasalPage>
    with HorizontalPageDragGuard {
  late final PatchPumpBasalEditor logic;
  late final PumpBasalSettingState state;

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
  final OverlayPortalController _templateMenu = OverlayPortalController();
  final LayerLink _templateLayerLink = LayerLink();
  final GlobalKey _templateDropdownKey = GlobalKey();

  List<PatchPumpBasalTemplate> _templates =
      PatchPumpBasalTemplateStore.defaults();
  int _activeTemplateIndex = 0;
  int? _infusingIndex;
  var _tempBasalFeatureOn = false;

  static const double _chartSegmentMinWidth = 54;
  static const double _pageRateStep = 0.1;

  @override
  void initState() {
    super.initState();
    logic = PatchPumpBasalEditor();
    state = logic.state;
    _rateFocus.addListener(_scrollRateFieldIntoView);
    unawaited(_restoreTemplates());
    unawaited(_loadTempBasalFeature());
  }

  Future<void> _loadTempBasalFeature() async {
    final enabled = await PatchPumpSafetyFeatureStore.isTempBasalEnabled();
    if (!mounted) return;
    setState(() => _tempBasalFeatureOn = enabled);
  }

  @override
  void dispose() {
    _rateFocus.removeListener(_scrollRateFieldIntoView);
    _chartPageController?.dispose();
    _scrollController.dispose();
    _rateController.dispose();
    _rateFocus.dispose();
    logic.dispose();
    super.dispose();
  }

  void _scrollRateFieldIntoView() {
    if (!_rateFocus.hasFocus) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_rateFocus.hasFocus) return;
        scrollPatchPumpFieldAboveKeyboard(
          pageContext: context,
          fieldKey: _rateFieldKey,
          controller: _scrollController,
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
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final footerHeight = 10.w + 45.w + bottomSafe + 12.w;
    final formOverlap = patchPumpFormKeyboardOverlap(
      keyboardInset: keyboardInset,
      footerHeight: footerHeight,
    );
    if (keyboardInset > 0 && _rateFocus.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        scrollPatchPumpFieldAboveKeyboard(
          pageContext: context,
          fieldKey: _rateFieldKey,
          controller: _scrollController,
        );
      });
    }
    return ListenableBuilder(
      listenable: Listenable.merge([logic, widget.viewModel]),
      builder: (context, _) {
        _syncChartPageController();
        final snapshot = widget.viewModel.state.snapshot;
        final canSend = snapshot.canSendTherapy;
        final temp = snapshot.activeTempBasal;
        final tempRunning = !widget.wearMode &&
            temp != null &&
            temp.isActiveAt(DateTime.now()) &&
            snapshot.lifecycleStage == PatchPumpLifecycleStage.infusing;
        final showTempBasal = patchPumpShowsTempBasalNavLink(
          featureEnabled: _tempBasalFeatureOn,
          wearMode: widget.wearMode,
          snapshot: snapshot,
        );
        final overlayBars = _tempOverlayBars(snapshot, tempRunning);
        return PatchPumpScaffold(
          title: widget.wearMode ? '设置基础率' : '基础率设置',
          pageBackgroundColor: patchPumpHomeBg,
          navBackgroundColor: patchPumpHomeBg,
          rightWidgets: [
            if (showTempBasal)
              TextButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PatchPumpTempBasalPage(
                        viewModel: widget.viewModel,
                      ),
                    ),
                  );
                },
                child: Text(
                  '临时基础率',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_14,
                    fontWeight: FontWeight.w500,
                    color: patchPumpHomePrimary,
                  ),
                ),
              ),
          ],
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: formOverlap),
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(16.w, 4.w, 16.w, 16.w),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!canSend)
                            PatchPumpTherapyRestrictBanner(
                              reason: snapshot.therapyTemplateOnlyReason,
                            ),
                          _schemeRow(),
                          SizedBox(height: 12.w),
                          _modeHeader(locked: overlayBars != null),
                          SizedBox(height: 12.w),
                          _chartCard(overlayBars: overlayBars),
                          SizedBox(height: 14.w),
                          _segmentEditorCard(locked: overlayBars != null),
                        ],
                      ),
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
                  child: tempRunning
                      ? PatchPumpRunFooter(
                          busy: state.saving || widget.viewModel.state.isBusy,
                          onCancel: snapshot.isReady
                              ? () => unawaited(_cancelTempInfusion())
                              : null,
                          progress: PatchPumpRunProgress(
                            startedAt: temp.startedAt,
                            endsAt: temp.endsAt,
                            showTimes: true,
                            titleBuilder: (_) =>
                                '临时基础率 ${patchPumpDisplayBasalRate(snapshot)?.toStringAsFixed(1) ?? '--'} U/h',
                          ),
                        )
                      : PatchPumpTherapyFooter(
                          canSend: canSend,
                          showDisconnectedHint:
                              snapshot.showTherapyDisconnectedHint,
                          onSave: () => unawaited(_saveConfig()),
                          saveLabel: '保存',
                          onDelete: widget.wearMode ||
                                  patchPumpIsDefaultBasalTemplate(
                                    name: _activeTemplateName,
                                    locked: _activeTemplate.locked,
                                  )
                              ? null
                              : () => unawaited(_deleteTemplate()),
                          onDispatch: () => unawaited(_dispatch()),
                          dispatchLabel: '开始输注',
                          dispatchBusy: state.saving,
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _cancelTempInfusion() async {
    if (widget.viewModel.state.isBusy) return;
    final confirmed = await confirmPatchPumpAction(
      context,
      title: '确认取消临时基础率',
      message: '取消后将恢复标准基础率。是否确认取消？',
      confirmLabel: '确认取消',
    );
    if (!confirmed || !mounted) return;
    final result = await widget.viewModel.cancelTempBasal();
    if (!mounted) return;
    showPatchPumpResult(context, result);
  }

  List<PatchPumpTempBasalBar>? _tempOverlayBars(
    PatchPumpSnapshot snapshot,
    bool tempRunning,
  ) {
    if (!tempRunning) return null;
    final temp = snapshot.activeTempBasal;
    if (temp == null) return null;
    final infusingThis = patchPumpShowsBasalTemplateInfusing(
      snapshot: snapshot,
      templateProfile: _activeTemplate.profile,
      templateIndex: _activeTemplateIndex,
      infusingIndex: _infusingIndex,
    );
    if (!infusingThis) return null;
    return patchPumpTempBasalPreviewBars(
      base: state.segments,
      windowStartMinutes: temp.startedAt.hour * 60 + temp.startedAt.minute,
      durationMinutes: temp.durationMinutes,
      kind: temp.kind,
      percentDelta: temp.percentDelta,
      fixedRateUph: temp.rateX100 / 100.0,
    );
  }

  PatchPumpBasalTemplate get _activeTemplate =>
      _templates[_activeTemplateIndex.clamp(0, _templates.length - 1)];

  String get _activeTemplateName => _activeTemplate.name;

  Future<void> _restoreTemplates() async {
    final bundle = await PatchPumpBasalTemplateStore.load();
    if (!mounted) return;
    final snapshot = widget.viewModel.state.snapshot;
    var activeIndex = bundle.activeIndex;
    var infusingIndex = bundle.infusingIndex;
    if (snapshot.lifecycleStage == PatchPumpLifecycleStage.infusing) {
      final applied = snapshot.appliedBasalProfile;
      if (infusingIndex == null &&
          applied != null &&
          applied.segments.isNotEmpty) {
        final match = bundle.templates.indexWhere(
          (template) =>
              patchPumpBasalProfilesEquivalent(template.profile, applied),
        );
        if (match >= 0) infusingIndex = match;
      }
      if (infusingIndex != null &&
          infusingIndex >= 0 &&
          infusingIndex < bundle.templates.length) {
        activeIndex = infusingIndex;
      }
    }
    setState(() {
      _templates = bundle.templates;
      _activeTemplateIndex = activeIndex;
      _infusingIndex = infusingIndex;
    });
    final pumpProfile = snapshot.appliedBasalProfile ?? snapshot.basalPreset;
    final active = _activeTemplate;
    final usePump = pumpProfile != null &&
        pumpProfile.segments.isNotEmpty &&
        active.profile.segments.isEmpty;
    logic.loadFromProfile(
      usePump ? pumpProfile : active.profile,
      preferredModeCount: active.segmentCount,
    );
  }

  void _syncActiveFromEditor() {
    if (_templates.isEmpty) return;
    final active = _activeTemplate;
    active.profile = logic.toProfile();
    active.segmentCount = state.selectedModeCount ?? active.segmentCount;
  }

  Future<void> _persistTemplates() {
    _syncActiveFromEditor();
    return PatchPumpBasalTemplateStore.save(
      PatchPumpBasalTemplateBundle(
        templates: _templates,
        activeIndex: _activeTemplateIndex,
        infusingIndex: _infusingIndex,
      ),
    );
  }

  void _hideTemplateMenu() {
    if (_templateMenu.isShowing) {
      _templateMenu.hide();
    }
  }

  Widget _schemeRow() {
    final canAdd = _templates.length < PatchPumpBasalTemplateStore.maxCount;
    final snapshot = widget.viewModel.state.snapshot;
    final infusing = patchPumpShowsBasalTemplateInfusing(
      snapshot: snapshot,
      templateProfile: _activeTemplate.profile,
      templateIndex: _activeTemplateIndex,
      infusingIndex: _infusingIndex,
    );
    return Row(
      children: [
        GestureDetector(
          onTap: () {
            _hideTemplateMenu();
            unawaited(_renameTemplate(_activeTemplateIndex));
          },
          child: Container(
            width: 32.w,
            height: 32.w,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: patchPumpHomeCardShadows(),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.edit_outlined,
              size: 14.w,
              color: patchPumpHomePrimary,
            ),
          ),
        ),
        SizedBox(width: 8.w),
        Expanded(child: _templateDropdown(infusing: infusing)),
        if (canAdd) ...[
          SizedBox(width: 8.w),
          PatchPumpAddSchemeButton(onTap: () {
            _hideTemplateMenu();
            unawaited(_addTemplate());
          }),
        ],
      ],
    );
  }

  Widget _templateDropdown({required bool infusing}) {
    return OverlayPortal(
      controller: _templateMenu,
      overlayChildBuilder: (context) {
        final box = _templateDropdownKey.currentContext?.findRenderObject()
            as RenderBox?;
        final width = box?.size.width ?? 200;
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _hideTemplateMenu,
              ),
            ),
            CompositedTransformFollower(
              link: _templateLayerLink,
              showWhenUnlinked: false,
              targetAnchor: Alignment.bottomLeft,
              followerAnchor: Alignment.topLeft,
              offset: Offset(0, 4.w),
              child: Material(
                color: Colors.white,
                elevation: 8,
                shadowColor: const Color.fromRGBO(30, 50, 90, 0.14),
                borderRadius: BorderRadius.circular(12.w),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: 200.w,
                    minWidth: width,
                    maxWidth: width,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: _templates.length,
                    separatorBuilder: (_, __) => const Divider(
                      height: 1,
                      color: patchPumpHomeBorder,
                    ),
                    itemBuilder: (context, index) {
                      final template = _templates[index];
                      final selected = index == _activeTemplateIndex;
                      final running = patchPumpShowsBasalTemplateInfusing(
                        snapshot: widget.viewModel.state.snapshot,
                        templateProfile: template.profile,
                        templateIndex: index,
                        infusingIndex: _infusingIndex,
                      );
                      return InkWell(
                        onTap: () {
                          _hideTemplateMenu();
                          _selectTemplate(index);
                        },
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 14.w,
                            vertical: 11.w,
                          ),
                          color: selected
                              ? patchPumpHomePrimaryLight
                              : Colors.transparent,
                          child: _templateNameRow(
                            name: template.name,
                            infusing: running,
                            selected: selected,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
      child: CompositedTransformTarget(
        link: _templateLayerLink,
        child: GestureDetector(
          key: _templateDropdownKey,
          onTap: () {
            if (_templateMenu.isShowing) {
              _hideTemplateMenu();
            } else {
              _templateMenu.show();
            }
          },
          child: Container(
            height: 36.w,
            padding: EdgeInsets.symmetric(horizontal: 12.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12.w),
              boxShadow: patchPumpHomeCardShadows(),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _templateNameRow(
                    name: _activeTemplateName,
                    infusing: infusing,
                    selected: false,
                    emphasize: false,
                  ),
                ),
                Icon(
                  Icons.keyboard_arrow_down,
                  size: 14.w,
                  color: patchPumpHomeTextSub,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _templateNameRow({
    required String name,
    required bool infusing,
    required bool selected,
    bool emphasize = true,
  }) {
    return Row(
      children: [
        Flexible(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_14,
              fontWeight: FontWeight.w600,
              color: selected && emphasize
                  ? patchPumpHomePrimary
                  : patchPumpHomeTextMain,
            ),
          ),
        ),
        if (infusing)
          Text(
            '（输注中）',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_14,
              fontWeight: FontWeight.w600,
              color: patchPumpHomePrimary,
            ),
          ),
      ],
    );
  }

  void _selectTemplate(int index) {
    if (index == _activeTemplateIndex ||
        index < 0 ||
        index >= _templates.length) {
      return;
    }
    _syncActiveFromEditor();
    setState(() => _activeTemplateIndex = index);
    _hideTemplateMenu();
    final template = _templates[index];
    logic.loadFromProfile(
      template.profile,
      preferredModeCount: template.segmentCount,
    );
  }

  Future<void> _renameTemplate(int index) async {
    final current = _templates[index];
    final name = await showPatchPumpTextInput(
      context,
      title: '模式名称',
      message: '请输入名称',
      hint: '例如：工作日',
      initial: current.name,
    );
    if (!mounted || name == null) return;
    setState(() => current.name = name);
    await _persistTemplates();
  }

  Future<void> _addTemplate() async {
    if (_templates.length >= PatchPumpBasalTemplateStore.maxCount) return;
    final name = await showPatchPumpTextInput(
      context,
      title: '模式名称',
      message: '请输入名称',
      hint: '例如：工作日',
      initial: patchPumpNextBasalTemplateName(_templates.map((e) => e.name)),
    );
    if (!mounted || name == null) return;
    _syncActiveFromEditor();
    final template = PatchPumpBasalTemplate(
      name: name,
      segmentCount: 1,
      profile: PatchPumpBasalTemplateStore.profileForMode(1),
      locked: false,
    );
    setState(() {
      _templates.add(template);
      _activeTemplateIndex = _templates.length - 1;
    });
    logic.loadFromProfile(
      template.profile,
      preferredModeCount: template.segmentCount,
    );
    await _persistTemplates();
  }

  Future<void> _deleteTemplate() async {
    if (widget.wearMode) return;
    final active = _activeTemplate;
    if (patchPumpIsDefaultBasalTemplate(
      name: active.name,
      locked: active.locked,
    )) {
      return;
    }
    final confirmed = await confirmPatchPumpPrototypeAction(
      context: context,
      title: '确认删除配置',
      message: '确认删除「${active.name}」？删除后无法恢复。',
      confirmLabel: '确认删除',
      danger: true,
      insetHorizontal: 16,
    );
    if (!confirmed || !mounted) return;
    _hideTemplateMenu();
    setState(() {
      _templates.removeAt(_activeTemplateIndex);
      if (_templates.isEmpty) {
        _templates = PatchPumpBasalTemplateStore.defaults();
        _activeTemplateIndex = 0;
      } else if (_activeTemplateIndex >= _templates.length) {
        _activeTemplateIndex = _templates.length - 1;
      }
    });
    final template = _activeTemplate;
    logic.loadFromProfile(
      template.profile,
      preferredModeCount: template.segmentCount,
    );
    await _persistTemplates();
  }

  Future<void> _saveConfig() async {
    await _persistTemplates();
    final result =
        await widget.viewModel.saveBasalPreset(_activeTemplate.profile);
    if (!mounted) return;
    if (result.isSuccess) {
      showPatchPumpMessage(
        context,
        title: '保存模板',
        message: '已成功保存到$_activeTemplateName',
      );
    } else {
      showPatchPumpResult(context, result);
    }
  }

  Future<void> _dispatch() async {
    if (state.saving) return;
    final snapshot = widget.viewModel.state.snapshot;
    if (!snapshot.canSendTherapy) {
      showPatchPumpTherapyGate(
        context,
        reason: snapshot.therapyTemplateOnlyReason,
      );
      return;
    }
    _syncActiveFromEditor();
    final confirmed = await confirmPatchPumpAction(
      context,
      title: '确认输注',
      message:
          '确认将基础率方案（$_activeTemplateName：${logic.dailyTotalUnits.toStringAsFixed(1)}U）下发到泵并开始输注？',
      confirmLabel: '开始输注',
    );
    if (!confirmed || !mounted) return;
    final profile = logic.toProfile();
    final validation = widget.viewModel.validateBasal(profile);
    if (validation.hasBlockers) {
      showPatchPumpMessage(
        context,
        title: '基础率不符合安全限制',
        message: validation.issues.map((e) => e.message).join('\n'),
      );
      return;
    }
    if (validation.warnings.isNotEmpty) {
      final continueDispatch = await confirmPatchPumpAction(
        context,
        title: '请确认基础率',
        message: validation.warnings.map((e) => e.message).join('\n'),
        confirmLabel: '继续下发',
      );
      if (!continueDispatch || !mounted) return;
    }
    logic.setSaving(true);
    final result = await widget.viewModel.applyBasalProfile(profile);
    if (!mounted) return;
    if (!result.isSuccess) {
      logic.setSaving(false);
      showPatchPumpResult(context, result);
      return;
    }
    _infusingIndex = _activeTemplateIndex;
    await _persistTemplates();
    if (!mounted) return;
    final latest = widget.viewModel.state.snapshot;
    if (widget.wearMode &&
        latest.lifecycleStage == PatchPumpLifecycleStage.inserted) {
      logic.setSaving(false);
      await Navigator.of(context).pushReplacement<void, bool>(
        MaterialPageRoute(
            builder: (_) =>
                PatchPumpBasalDispatchDonePage(viewModel: widget.viewModel)),
        result: true,
      );
      return;
    }
    // 对照原型 maybeAutoStartAfterDispatch：04 已植入时下发基础率后自动启动输注。
    if (latest.lifecycleStage == PatchPumpLifecycleStage.inserted) {
      final started = await widget.viewModel.startInfusion();
      if (!mounted) return;
      logic.setSaving(false);
      if (!started.isSuccess) {
        showPatchPumpResult(context, started);
        return;
      }
      Navigator.of(context).pop(true);
      return;
    }
    logic.setSaving(false);
    showPatchPumpMessage(
      context,
      title: '已下发基础率',
      message: '泵已按照新的基础率程序运行。',
      onClose: () => Navigator.of(context).pop(true),
    );
  }

  Widget _modeHeader({required bool locked}) => _modeSelector(locked: locked);

  Widget _modeSelector({required bool locked}) {
    final options = PumpBasalSettingState.segmentModeOptions;
    return Row(
      children: List.generate(options.length, (index) {
        final count = options[index];
        final selected = logic.isModeSelected(count);
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(left: index == 0 ? 0 : 4.w),
            child: GestureDetector(
              onTap: locked
                  ? null
                  : () {
                      logic.selectMode(count);
                      _syncActiveFromEditor();
                    },
              behavior: HitTestBehavior.opaque,
              child: Container(
                height: 26.w,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? null : Colors.white,
                  gradient: selected ? patchPumpSelectedGradient : null,
                  borderRadius: BorderRadius.circular(18.w),
                  border: Border.all(
                    color: selected
                        ? patchPumpHomePrimary
                        : patchPumpHomePrimaryLight2,
                    width: 1.5,
                  ),
                ),
                child: Text(
                  logic.modeLabel(count),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_11,
                    color: selected ? Colors.white : patchPumpHomePrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _chartCard({List<PatchPumpTempBasalBar>? overlayBars}) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(16.w, 14.w, 16.w, 10.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.w),
        boxShadow: patchPumpHomeCardShadows(),
      ),
      child: Column(
        children: [
          Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                  onTap: _openDailyTotalPicker,
                  child: Text.rich(
                    TextSpan(
                      text: '日总量: ',
                      style: TextStyle(
                        fontSize: 12.w,
                        color: patchPumpHomeTextSub,
                      ),
                      children: [
                        TextSpan(
                          text: logic.dailyTotalUnits.toStringAsFixed(1),
                          style: const TextStyle(
                            color: patchPumpHomeTextMain,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const TextSpan(text: 'U'),
                      ],
                    ),
                  ))),
          SizedBox(
            height: 200.w,
            child: overlayBars != null
                ? PatchPumpBasalOverlayChart(bars: overlayBars)
                : logic.usesChartPager
                    ? _pagedChart()
                    : _chartRowForRange(
                        0,
                        state.segments.length,
                        allowOverflowScroll: true,
                      ),
          ),
          if (overlayBars == null && logic.usesChartPager) ...[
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
          return _chartRowForRange(
            start,
            end,
            allowOverflowScroll: false,
          );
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
        return AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: active ? 16.w : 6.w,
          height: 6.w,
          margin: EdgeInsets.symmetric(horizontal: 3.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3.w),
            color: active ? patchPumpHomePrimary : patchPumpHomeBorder,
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

  Widget _chartRowForRange(
    int start,
    int endExclusive, {
    bool allowOverflowScroll = true,
  }) {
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

        if (allowOverflowScroll && contentWidth > constraints.maxWidth + 0.5) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: contentWidth,
              child: chartBody,
            ),
          );
        }
        return ClipRect(child: chartBody);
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
            clipBehavior: Clip.hardEdge,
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

    labels.add(
      _edgeTimeLabel(state.segments[start].startLabel, alignRight: false),
    );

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
    final ratio = maxRate <= 0 ? 0.0 : (seg.rateUph / maxRate).clamp(0.08, 1.0);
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
                    color:
                        selected ? patchPumpHomeTextMain : patchPumpHomeGreen,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            SizedBox(height: 6.w),
            Container(
              height: barHeight,
              decoration: BoxDecoration(
                border: Border.all(
                  color: COLOR_63AE88,
                  width: 1.w,
                ),
                borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(index == 0 ? 6.w : 0),
                    topRight: Radius.circular(
                        index == state.segments.length - 1 ? 6.w : 0)),
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: selected
                        ? [const Color(0xFF94E0B4), const Color(0xFF3DBE8B)]
                        : [const Color(0xFFCDEED9), const Color(0xFF8AD9A9)]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _segmentEditorCard({required bool locked}) {
    final seg = logic.selectedSegment;
    if (seg == null) return const SizedBox.shrink();

    _syncRateFieldController(seg.rateUph);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(16.w, 16.w, 16.w, 16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.w),
        boxShadow: patchPumpHomeCardShadows(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '第${logic.selectedLogicalIndex + 1}段',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              fontWeight: FontWeight.w700,
              color: patchPumpHomeTextMain,
            ),
          ),
          SizedBox(height: 14.w),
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
              SizedBox(width: 12.w),
              Expanded(
                child: _timeBlock(
                  label: '结束时间',
                  value: seg.endLabel,
                  enabled: !locked && logic.canEditEndTime,
                  onPick: !locked && logic.canEditEndTime ? _pickEndTime : null,
                ),
              ),
            ],
          ),
          SizedBox(height: 16.w),
          Text(
            '基础率 (U/h)',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_13,
              color: patchPumpHomeTextSub,
            ),
          ),
          SizedBox(height: 10.w),
          KeyedSubtree(
            key: _rateFieldKey,
            child: _rateStepper(locked: locked),
          ),
        ],
      ),
    );
  }

  Widget _rateStepper({required bool locked}) {
    final canDecrease = !locked &&
        logic.canAdjustSelectedRate(
          -_pageRateStep,
          rawText: _rateController.text,
        );
    final canIncrease = !locked &&
        logic.canAdjustSelectedRate(
          _pageRateStep,
          rawText: _rateController.text,
        );

    final maxBasal = formatPatchPumpAmount(
      widget.viewModel.state.snapshot.safetyPolicy.maxBasalRateX100,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PatchPumpCircleStepButton(
          label: '－',
          enabled: canDecrease,
          onStep: () => _stepSelectedRate(-_pageRateStep),
        ),
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: 40.w,
              child: Center(
                child: TextField(
                  controller: _rateController,
                  focusNode: _rateFocus,
                  readOnly: locked,
                  enabled: !locked,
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
            ),
            PatchPumpMaxSettableHint(
              label: '最大可设置 $maxBasal U/h',
              tipMessage: '如需修改，请在“菜单-参数设置-最大基础率”修改。',
              questionSemanticLabel: '如何修改最大基础率',
            ),
          ]),
        ),
        PatchPumpCircleStepButton(
          label: '＋',
          enabled: canIncrease,
          onStep: () => _stepSelectedRate(_pageRateStep),
        ),
      ],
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
            fontSize: CommonTextStyles.TEXT_SIZE_13,
            color: patchPumpHomeTextSub,
          ),
        ),
        SizedBox(height: 6.w),
        if (onPick != null) GestureDetector(onTap: onPick, child: box) else box,
      ],
    );
  }

  Widget _timeValueBox({
    required String value,
    required bool enabled,
    bool showArrow = false,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.w),
      decoration: BoxDecoration(
        color: patchPumpHomeBg,
        borderRadius: BorderRadius.circular(10.w),
      ),
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: enabled ? patchPumpHomeTextMain : patchPumpHomeTextWeak,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (showArrow) ...[
            SizedBox(width: 4.w),
            Icon(
              Icons.keyboard_arrow_down,
              size: 18.w,
              color: patchPumpHomeTextSub,
            ),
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
    _rateController.text = _formatRate(logic.selectedSegment?.rateUph ?? 0);
    return true;
  }

  void _openDailyTotalPicker() {
    const min = PatchPumpBasalEditor.minDailyTotalUnits;
    const max = PatchPumpBasalEditor.maxDailyTotalUnits;
    const step = PatchPumpBasalEditor.dailyTotalStepUnits;
    final values = [
      for (var n = min.toInt(); n <= max.toInt(); n += step.toInt())
        n.toDouble(),
    ];
    final current = logic.dailyTotalUnits;
    final nearest = (current / step).round() * step;
    final selected = nearest.clamp(min, max);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.w)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20.w, 20.w, 20.w, 16.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '设置基础率日总量',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    fontWeight: FontWeight.w700,
                    color: patchPumpHomeTextMain,
                  ),
                ),
                SizedBox(height: 8.w),
                Text(
                  '可选范围 6 ~ 40 U，步进 2 U',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_13,
                    color: patchPumpHomeTextSub,
                  ),
                ),
                SizedBox(height: 14.w),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: values.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 10.w,
                    crossAxisSpacing: 10.w,
                    childAspectRatio: 2.4,
                  ),
                  itemBuilder: (context, index) {
                    final value = values[index];
                    final active = (value - selected).abs() < 0.01;
                    return GestureDetector(
                      onTap: () {
                        logic.applyDailyTotal(value);
                        _syncActiveFromEditor();
                        Navigator.of(ctx).pop();
                      },
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active
                              ? patchPumpHomePrimaryLight
                              : const Color(0xFFF7F8FB),
                          borderRadius: BorderRadius.circular(12.w),
                          border: Border.all(
                            color: active
                                ? patchPumpHomePrimary
                                : patchPumpHomeBorder,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          value.toStringAsFixed(0),
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_16,
                            fontWeight: FontWeight.w700,
                            color: active
                                ? patchPumpHomePrimary
                                : patchPumpHomeTextMain,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                SizedBox(height: 16.w),
                SizedBox(
                  width: double.infinity,
                  height: 45.w,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: patchPumpHomePrimary,
                        width: 1.5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24.w),
                      ),
                    ),
                    child: Text(
                      '取消',
                      style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_16,
                        fontWeight: FontWeight.w600,
                        color: patchPumpHomePrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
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
