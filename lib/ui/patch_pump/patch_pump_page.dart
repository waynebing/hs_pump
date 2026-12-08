import 'dart:async';

import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/pump/patch/application/patch_pump_connection_coordinator.dart';
import 'package:ecare_health_flutter/pump/patch/application/patch_pump_service.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/patch/presentation/patch_pump_view_model.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_alarm_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_basal_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_bolus_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_chart.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_device_tab.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_drawer.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_history_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_home_action.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_home_setup.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_live_alarm_dialog.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_pause_dialog.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_safety_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_safety_code_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_firmware_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_wear_flow.dart';
import 'package:fl_chart/fl_chart.dart';
import 'patch_pump_run_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 贴敷泵数据页（V1.3）：未佩戴时按生命周期推进；输注中暂停/恢复在设备详情。
class PatchPumpPage extends StatefulWidget {
  const PatchPumpPage({
    super.key,
    this.tabIndex = 0,
    this.onShowData,
    this.onBleMaskChanged,
  });

  final int tabIndex;
  final VoidCallback? onShowData;
  final ValueChanged<bool>? onBleMaskChanged;

  @override
  State<PatchPumpPage> createState() => _PatchPumpPageState();
}

class _PatchPumpPageState extends State<PatchPumpPage> {
  PatchPumpService? _service;
  PatchPumpViewModel? _viewModel;
  String? _initError;

  @override
  void initState() {
    super.initState();
    unawaited(_initService());
  }

  @override
  void didUpdateWidget(covariant PatchPumpPage oldWidget) {
    super.didUpdateWidget(oldWidget);
  }

  Future<void> _initService() async {
    try {
      final service = await PatchPumpService.createDefault(
        safetyPolicy: PatchPumpSafetyPolicy.defaults,
      );
      PatchPumpConnectionCoordinator.instance.attach(service);
      final viewModel = PatchPumpViewModel(service: service);
      if (!mounted) {
        PatchPumpConnectionCoordinator.instance.detach(service);
        await service.dispose();
        viewModel.dispose();
        return;
      }
      setState(() {
        _service = service;
        _viewModel = viewModel;
      });
    } catch (error) {
      if (mounted) setState(() => _initError = error.toString());
    }
  }

  @override
  void dispose() {
    final viewModel = _viewModel;
    final service = _service;
    viewModel?.dispose();
    if (service != null) {
      PatchPumpConnectionCoordinator.instance.detach(service);
      unawaited(service.dispose());
    }
    super.dispose();
  }

  Future<void> _onDrawerNewWear(PatchPumpViewModel viewModel) async {
    final confirmed = await confirmPatchPumpAction(
      context,
      title: '新佩戴',
      message: '本次佩戴的信息将被清除，是否继续？',
      confirmLabel: '继续',
    );
    if (!confirmed || !mounted) return;
    final result = await viewModel.unbind();
    if (!mounted) return;
    if (!result.isSuccess) {
      showPatchPumpResult(context, result);
    }
  }

  Future<void> _openDrawer(PatchPumpViewModel viewModel) {
    return showPatchPumpAppDrawer(
      context: context,
      snapshot: viewModel.state.snapshot,
      onNewWear: () => unawaited(_onDrawerNewWear(viewModel)),
      onEndWear: () => unawaited(
        runPatchPumpEndWearFlow(
          context: context,
          viewModel: viewModel,
        ),
      ),
      onSafety: () {
        unawaited(
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => PatchPumpSafetyPage(viewModel: viewModel),
            ),
          ),
        );
      },
      onSafetyCode: () {
        unawaited(
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const PatchPumpSafetyCodePage(),
            ),
          ),
        );
      },
      onFirmware: () {
        unawaited(
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => PatchPumpFirmwarePage(
                firmwareVersion: viewModel.state.snapshot.firmwareVersion,
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_initError != null) {
      return PatchPumpPageMessage(
        icon: Icons.error_outline,
        title: '贴敷泵服务初始化失败',
        message: _initError!,
        action: TextButton(onPressed: _initService, child: const Text('重新初始化')),
      );
    }
    final viewModel = _viewModel;
    if (viewModel == null) {
      return const ColoredBox(
        color: patchPumpHomeBg,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return AnimatedBuilder(
      animation: viewModel,
      builder: (context, _) {
        final snapshot = viewModel.state.snapshot;
        final showBleMask = patchPumpShowsHomeBleMask(snapshot);
        final parentHandlesMask = widget.onBleMaskChanged != null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          widget.onBleMaskChanged?.call(showBleMask);
        });
        return PatchPumpLiveAlarmHost(
          viewModel: viewModel,
          child: Stack(
            children: [
              ColoredBox(
                color: patchPumpHomeBg,
                child: IndexedStack(
                  index: widget.tabIndex,
                  children: [
                    _HomeContent(
                      viewModel: viewModel,
                      onOpenDrawer: () => unawaited(_openDrawer(viewModel)),
                    ),
                    PatchPumpMineTab(
                      snapshot: snapshot,
                      onStartWear: () => unawaited(() async {
                        final wasBound = viewModel.state.snapshot.isBound;
                        await bindPatchPumpFromScan(
                          context: context,
                          viewModel: viewModel,
                        );
                        if (mounted &&
                            !wasBound &&
                            viewModel.state.snapshot.isBound) {
                          widget.onShowData?.call();
                        }
                      }()),
                      onEndWear: () => unawaited(() async {
                        await runPatchPumpEndWearFlow(
                          context: context,
                          viewModel: viewModel,
                        );
                        if (mounted && !viewModel.state.snapshot.isBound) {
                          widget.onShowData?.call();
                        }
                      }()),
                    ),
                  ],
                ),
              ),
              if (!parentHandlesMask && showBleMask)
                const Positioned.fill(
                  child: PatchPumpHomeBleDisconnectMask(),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _HomeContent extends StatefulWidget {
  const _HomeContent({
    required this.viewModel,
    required this.onOpenDrawer,
  });

  final PatchPumpViewModel viewModel;
  final VoidCallback onOpenDrawer;

  @override
  State<_HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends State<_HomeContent> {
  PatchPumpViewModel get viewModel => widget.viewModel;
  PatchPumpSnapshot get snapshot => viewModel.state.snapshot;
  Timer? _pauseTicker;
  bool _showingInsertPrep = false;
  bool _awaitingCannulaConfirm = false;
  bool _autoPriming = false;
  bool _autoPrimeAttempted = false;

  @override
  void initState() {
    super.initState();
    viewModel.addListener(_onViewModel);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncPauseTicker();
    });
  }

  @override
  void dispose() {
    _pauseTicker?.cancel();
    viewModel.removeListener(_onViewModel);
    super.dispose();
  }

  void _onViewModel() {
    _syncPauseTicker();
    unawaited(_maybeAutoPrime());
    final current = viewModel.state.snapshot;
    final stage = current.lifecycleStage;
    if (!patchPumpShowsHomeSetup(current) &&
        stage != PatchPumpLifecycleStage.inserted) {
      _showingInsertPrep = false;
      _awaitingCannulaConfirm = false;
    }
    if (mounted) setState(() {});
  }

  Future<void> _maybeAutoPrime() async {
    final stage = viewModel.state.snapshot.lifecycleStage;
    if (stage != PatchPumpLifecycleStage.filled) {
      _autoPrimeAttempted = false;
      return;
    }
    if (_autoPriming || _autoPrimeAttempted || viewModel.state.isBusy) return;
    _autoPrimeAttempted = true;
    _autoPriming = true;
    final result = await viewModel.confirmFillCompleted();
    _autoPriming = false;
    if (mounted && !result.isSuccess) {
      showPatchPumpResult(context, result);
    }
  }

  void _syncPauseTicker() {
    final snapshot = viewModel.state.snapshot;
    final now = DateTime.now();
    final needFast =
        snapshot.lifecycleStage == PatchPumpLifecycleStage.paused ||
            snapshot.isBolusInfusingAt(now) ||
            snapshot.isTempBasalActiveAt(now);
    final needTick = snapshot.isBound;
    _pauseTicker?.cancel();
    _pauseTicker = null;
    if (!needTick) return;
    final interval =
        needFast ? const Duration(seconds: 1) : const Duration(seconds: 30);
    _pauseTicker = Timer.periodic(interval, (_) {
      if (mounted) setState(() {});
    });
  }

  void _showStoppedAlert(PatchPumpSnapshot current) {
    final copy = patchPumpStoppedAlertCopy(current.activeAlarms);
    PatchPumpLiveAlarmDialog.show(
      PatchPumpLiveAlarmContent(
        title: copy.title,
        message: copy.message,
        severity: PatchPumpAlarmSeverity.critical,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final action = resolvePatchPumpHomeAction(snapshot);
    final showSetup = patchPumpShowsHomeSetup(snapshot) ||
        _awaitingCannulaConfirm ||
        (_showingInsertPrep &&
            snapshot.lifecycleStage == PatchPumpLifecycleStage.inserted);
    return Column(
      children: [
        _HomeTitleBar(
          onMenu: widget.onOpenDrawer,
          onAlarms: () => _openAlarms(context),
          showAlarmDot: patchPumpShowsHomeAlarms(snapshot) &&
              snapshot.activeAlarms.isNotEmpty,
        ),
        Expanded(
          child: ColoredBox(
            color: patchPumpHomeBg,
            child: Column(
              children: [
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(16.w, 4.w, 16.w, 24.w),
                        sliver: SliverToBoxAdapter(
                          child: showSetup
                              ? PatchPumpHomeSetupCard(
                                  snapshot: snapshot,
                                  showingInsertPrep: _showingInsertPrep ||
                                      _awaitingCannulaConfirm,
                                  insertSucceeded: snapshot.lifecycleStage ==
                                      PatchPumpLifecycleStage.inserted,
                                  busy: viewModel.state.isBusy,
                                  onBind: () => unawaited(_openBind(context)),
                                  onNext: () => _onSetupNext(),
                                  onCancel: () => setState(() {
                                    _showingInsertPrep = false;
                                  }),
                                  onStartInsert: () =>
                                      unawaited(_startHomeInsert(context)),
                                  onMarkFilled: () =>
                                      unawaited(_markFilledForDebug()),
                                )
                              : Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    PatchPumpHomeDeviceCard(
                                      snapshot: snapshot,
                                      onTap: patchPumpHomeDeviceHeaderOnTap(
                                        isBound: snapshot.isBound,
                                        openDetail: () => _openDetail(context),
                                        openBind: () =>
                                            unawaited(_openBind(context)),
                                      ),
                                      onAlarmChipTap: () =>
                                          _showStoppedAlert(snapshot),
                                    ),
                                    _HomeHintBanner(
                                      action: action,
                                      snapshot: snapshot,
                                      onFillGuide: () =>
                                          _openFillGuide(context),
                                      onWearGuide: () => unawaited(
                                        _openPage(
                                          context,
                                          PatchPumpInsertPage(
                                              viewModel: viewModel),
                                        ),
                                      ),
                                      onSetBasal: () => unawaited(
                                          _onHomeAction(context, action)),
                                      onStatusTap: () {
                                        if (patchPumpShouldOpenStoppedAlert(
                                          snapshot,
                                        )) {
                                          _showStoppedAlert(snapshot);
                                          return;
                                        }
                                        if (snapshot.lifecycleStage ==
                                            PatchPumpLifecycleStage
                                                .reconciliationRequired) {
                                          unawaited(_refresh(context));
                                          return;
                                        }
                                        if (snapshot.lifecycleStage ==
                                            PatchPumpLifecycleStage.paused) {
                                          unawaited(
                                            runPatchPumpResumeFlow(
                                              context: context,
                                              viewModel: viewModel,
                                            ),
                                          );
                                          return;
                                        }
                                        _openAlarms(context);
                                      },
                                      onCancelBolus: () =>
                                          unawaited(_cancelBolus(context)),
                                      onCancelTempBasal: () =>
                                          unawaited(_cancelTempBasal(context)),
                                    ),
                                    _HomeStatsStack(
                                      snapshot: snapshot,
                                      onBasalTap: () => unawaited(
                                        _openBasal(context, wearMode: false),
                                      ),
                                      onBolusTap: () =>
                                          unawaited(_openBolus(context)),
                                    ),
                                    if (!snapshot.isStopped)
                                      _ActionRow(
                                        snapshot: snapshot,
                                        enabled: snapshot.therapyPillsEnabled,
                                        onBasal: () => _openBasal(context,
                                            wearMode: false),
                                        onBolus: () => _openBolus(context),
                                        onPause: () => unawaited(
                                          runPatchPumpPauseFlow(
                                            context: context,
                                            viewModel: viewModel,
                                          ),
                                        ),
                                        onResume: () => unawaited(
                                          runPatchPumpResumeFlow(
                                            context: context,
                                            viewModel: viewModel,
                                          ),
                                        ),
                                      ),
                                    if (patchPumpShowsHomeChartCard(snapshot))
                                      PatchPumpTrendCard(
                                        snapshot: snapshot,
                                        onMore: () => _openHistory(context),
                                      ),
                                  ],
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
                _HomeFooter(
                  action: action,
                  busy: viewModel.state.isBusy,
                  onAction: () => unawaited(_onHomeAction(context, action)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _onSetupNext() {
    setState(() {
      _showingInsertPrep = true;
    });
    unawaited(_maybeAutoPrime());
  }

  Future<void> _markFilledForDebug() async {
    final result = await viewModel.debugMarkFillCompleted();
    if (!mounted) return;
    if (!result.isSuccess) {
      showPatchPumpResult(context, result);
      return;
    }
    unawaited(_maybeAutoPrime());
  }

  Future<void> _startHomeInsert(BuildContext context) async {
    if (snapshot.lifecycleStage == PatchPumpLifecycleStage.inserted) {
      final yes = await showPatchPumpCannulaCheck();
      if (yes == true && mounted) {
        setState(() {
          _awaitingCannulaConfirm = false;
          _showingInsertPrep = false;
        });
      }
      return;
    }
    final result = await showPatchPumpInsertProgress(
      onInsert: viewModel.startInsert,
    );
    if (!context.mounted) return;
    if (result == null) return;
    if (!result.isSuccess) {
      showPatchPumpResult(context, result);
      return;
    }
    setState(() => _awaitingCannulaConfirm = true);
    final yes = await showPatchPumpCannulaCheck();
    if (!mounted) return;
    if (yes == true) {
      setState(() {
        _awaitingCannulaConfirm = false;
        _showingInsertPrep = false;
      });
    }
  }

  Future<void> _onHomeAction(
    BuildContext context,
    PatchPumpHomeAction action,
  ) async {
    switch (action.kind) {
      case PatchPumpHomeActionKind.bind:
        await _openBind(context);
        break;
      case PatchPumpHomeActionKind.connecting:
        return;
      case PatchPumpHomeActionKind.waitFill:
        await _openFillGuide(context);
        break;
      case PatchPumpHomeActionKind.confirmFill:
        final confirmed = await showPatchPumpFillConfirm();
        if (confirmed != true || !context.mounted) break;
        final result = await viewModel.confirmFillCompleted();
        if (context.mounted && !result.isSuccess) {
          showPatchPumpResult(context, result);
        }
        break;
      case PatchPumpHomeActionKind.prime:
        await _openPage(context, PatchPumpPrimePage(viewModel: viewModel));
        break;
      case PatchPumpHomeActionKind.insert:
        await _startHomeInsert(context);
        break;
      case PatchPumpHomeActionKind.setBasal:
        await _openBasal(context, wearMode: true);
        break;
      case PatchPumpHomeActionKind.startInfusion:
        await _openWearConfirm(context);
        break;
      case PatchPumpHomeActionKind.hidden:
        return;
      case PatchPumpHomeActionKind.stopped:
        return;
      case PatchPumpHomeActionKind.reconcile:
        await _refresh(context);
        break;
    }
  }

  Future<void> _cancelBolus(BuildContext context) async {
    final confirmed = await confirmPatchPumpAction(
      context,
      title: '确认取消大剂量',
      message: '确认后将停止本次大剂量输注，已输注部分无法撤回。',
      confirmLabel: '确认取消',
      danger: true,
    );
    if (!confirmed || !context.mounted) return;
    final result = await viewModel.cancelActiveBolus();
    if (context.mounted && !result.isSuccess) {
      showPatchPumpResult(context, result);
    }
  }

  Future<void> _cancelTempBasal(BuildContext context) async {
    final confirmed = await confirmPatchPumpAction(
      context,
      title: '确认取消临时基础率',
      message: '取消后将恢复标准基础率。是否确认取消？',
      confirmLabel: '确认取消',
    );
    if (!confirmed || !context.mounted) return;
    final result = await viewModel.cancelTempBasal();
    if (context.mounted && !result.isSuccess) {
      showPatchPumpResult(context, result);
    }
  }

  Future<void> _openBind(BuildContext context) {
    return bindPatchPumpFromScan(context: context, viewModel: viewModel);
  }

  Future<bool?> _openBasal(BuildContext context, {required bool wearMode}) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PatchPumpBasalPage(
          viewModel: viewModel,
          wearMode: wearMode,
        ),
      ),
    );
  }

  Future<void> _openBolus(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PatchPumpBolusPage(viewModel: viewModel),
      ),
    );
  }

  /// 设备详情页仍保留；数据页蓝牙区暂不跳转，见 [patchPumpHomeOpensDeviceDetail]。
  Future<void> _openDetail(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PatchPumpDetailPage(viewModel: viewModel),
      ),
    );
  }

  Future<void> _openAlarms(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PatchPumpAlarmPage(viewModel: viewModel),
      ),
    );
  }

  Future<void> _openHistory(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PatchPumpHistoryPage(viewModel: viewModel),
      ),
    );
  }

  Future<void> _openFillGuide(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const PatchPumpFillGuidePage(),
      ),
    );
  }

  Future<void> _openWearConfirm(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PatchPumpWearConfirmPage(viewModel: viewModel),
      ),
    );
  }

  Future<void> _openPage(BuildContext context, Widget page) {
    return Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  Future<void> _refresh(BuildContext context) async {
    final result = await viewModel.refresh();
    if (context.mounted && !result.isSuccess) {
      showPatchPumpResult(context, result);
    }
  }
}

class _HomeFooter extends StatelessWidget {
  const _HomeFooter({
    required this.action,
    required this.busy,
    required this.onAction,
  });

  final PatchPumpHomeAction action;
  final bool busy;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    if (action.kind == PatchPumpHomeActionKind.hidden) {
      return const SizedBox.shrink();
    }
    final enabled = action.enabled && !busy;
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(26.w),
    );
    final buttonStyle = (enabled
            ? PatchPumpButtonStyles.mainButtonStyle
            : PatchPumpButtonStyles.mainButtonUnableStyle)
        .copyWith(
      minimumSize: WidgetStateProperty.all(Size(0, 50.w)),
      padding: WidgetStateProperty.all(
        EdgeInsets.symmetric(vertical: 15.w),
      ),
      shape: WidgetStateProperty.all(buttonShape),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 10.w, 20.w, 20.w),
      child: SizedBox(
        width: double.infinity,
        child: TextButton(
          onPressed: enabled ? onAction : null,
          style: buttonStyle,
          child: Text(
            action.label,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              fontWeight: FontWeight.w600,
              color: enabled ? Colors.white : COLOR_666666,
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeTitleBar extends StatelessWidget {
  const _HomeTitleBar({
    required this.onMenu,
    required this.onAlarms,
    this.showAlarmDot = false,
  });

  final VoidCallback onMenu;
  final VoidCallback onAlarms;
  final bool showAlarmDot;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: patchPumpTitleBarBg,
      child: SafeArea(
        bottom: false,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: patchPumpHomeBorder),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(12.w, 8.w, 12.w, 8.w),
            child: SizedBox(
              height: 34.w,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: GestureDetector(
                      onTap: onMenu,
                      behavior: HitTestBehavior.opaque,
                      child: SizedBox(
                        width: 34.w,
                        height: 34.w,
                        child: Icon(
                          Icons.menu,
                          size: 24.w,
                          color: patchPumpHomePrimary,
                        ),
                      ),
                    ),
                  ),
                  Text(
                    '胰岛素泵',
                    style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_17,
                      fontWeight: FontWeight.w600,
                      color: patchPumpHomeTextMain,
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: GestureDetector(
                      onTap: onAlarms,
                      behavior: HitTestBehavior.opaque,
                      child: SizedBox(
                        width: 34.w,
                        height: 34.w,
                        child: Stack(
                          alignment: Alignment.center,
                          clipBehavior: Clip.none,
                          children: [
                            Icon(
                              Icons.notifications_none,
                              size: 19.w,
                              color: patchPumpHomeTextMain,
                            ),
                            if (showAlarmDot)
                              Positioned(
                                right: 6.w,
                                top: 6.w,
                                child: Container(
                                  width: 8.w,
                                  height: 8.w,
                                  decoration: BoxDecoration(
                                    color: patchPumpHomeRed,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 1.5.w,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PatchPumpHomeDeviceCard extends StatelessWidget {
  const PatchPumpHomeDeviceCard({
    super.key,
    required this.snapshot,
    this.onTap,
    this.onAlarmChipTap,
  });

  final PatchPumpSnapshot snapshot;
  final VoidCallback? onTap;
  final VoidCallback? onAlarmChipTap;

  @override
  Widget build(BuildContext context) {
    final bound = snapshot.isBound;
    final bleOn = snapshot.isBleConnected;
    final name = bound ? 'HesiPod 100' : '暂无设备，请先绑定设备';
    final reservoir = patchPumpHomeReservoirText(snapshot);
    final reservoirText = reservoir == '--'
        ? '剩余药量: --'
        : reservoir.startsWith('>')
            ? '剩余药量: $reservoir'
            : '剩余药量: ${reservoir}U';
    final battery = snapshot.batteryPercent;
    final batteryText = battery == null ? '--' : '$battery%';
    final showWear = bound && patchPumpShowsHomeWearDuration(snapshot);
    final chip = bound ? patchPumpHomeDeviceChip(snapshot) : null;
    final hPad =
        patchPumpHomeDeviceCardHPadding(MediaQuery.sizeOf(context).width);
    final metaStyle = TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_12,
      color: patchPumpHomeTextMain,
    );
    final content = Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: 14.w, top: 10.w),
      padding: EdgeInsets.fromLTRB(hPad, 12.w, hPad, 12.w),
      constraints: BoxConstraints(minHeight: 72.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.w),
        boxShadow: patchPumpHomeCardShadows(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                width: 24.w,
                height: 24.w,
                decoration: BoxDecoration(
                  color: bleOn ? patchPumpHomePrimary : patchPumpHomeTextWeak,
                  borderRadius: BorderRadius.circular(7.w),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.bluetooth,
                  size: 13.w,
                  color: Colors.white,
                ),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_15,
                          fontWeight: FontWeight.w600,
                          color: bound
                              ? patchPumpHomeTextMain
                              : patchPumpHomeTextWeak,
                        ),
                      ),
                    ),
                    if (patchPumpHomeShowsDeviceDetailChevron(bound)) ...[
                      SizedBox(width: 2.w),
                      Icon(
                        Icons.chevron_right,
                        size: 12.w,
                        color: patchPumpHomePrimary,
                      ),
                    ],
                  ],
                ),
              ),
              if (showWear) ...[
                SizedBox(width: 8.w),
                Text(
                  patchPumpHomeWearDurationText(snapshot),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_12,
                    fontWeight: FontWeight.w500,
                    color: patchPumpHomeTextSub,
                  ),
                ),
              ],
            ],
          ),
          if (bound) ...[
            SizedBox(height: 8.w),
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(reservoirText, style: metaStyle),
                        SizedBox(width: 14.w),
                        Image.asset(
                          patchPumpBatteryIconAsset(battery),
                          width: 12.w,
                          height: 16.w,
                          color: patchPumpHomeTextMain,
                        ),
                        SizedBox(width: 4.w),
                        Text('电量 $batteryText', style: metaStyle),
                      ],
                    ),
                  ),
                ),
                if (chip != null) ...[
                  SizedBox(width: 8.w),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: GestureDetector(
                      onTap: patchPumpHomeDeviceChipClickable(snapshot)
                          ? onAlarmChipTap
                          : null,
                      child: _HomeDeviceStatusChip(chip: chip),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
    return onTap == null ? content : InkWell(onTap: onTap, child: content);
  }
}

class _HomeDeviceStatusChip extends StatefulWidget {
  const _HomeDeviceStatusChip({required this.chip});

  final PatchPumpHomeDeviceChip chip;

  @override
  State<_HomeDeviceStatusChip> createState() => _HomeDeviceStatusChipState();
}

class _HomeDeviceStatusChipState extends State<_HomeDeviceStatusChip>
    with SingleTickerProviderStateMixin {
  AnimationController? _blink;

  @override
  void initState() {
    super.initState();
    _syncBlink();
  }

  @override
  void didUpdateWidget(covariant _HomeDeviceStatusChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.chip.kind != widget.chip.kind) {
      _syncBlink();
      setState(() {});
    }
  }

  @override
  void dispose() {
    _blink?.dispose();
    super.dispose();
  }

  void _syncBlink() {
    final need = widget.chip.kind == PatchPumpHomeDeviceChipKind.danger;
    if (need && _blink == null) {
      _blink = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 500),
      )..repeat(reverse: true);
    } else if (!need && _blink != null) {
      _blink!.dispose();
      _blink = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final chip = widget.chip;
    final palette = patchPumpHomeDeviceChipPalette(chip.kind);
    final color = palette.foreground;
    final background = palette.background;
    final showBell = chip.kind == PatchPumpHomeDeviceChipKind.warn ||
        chip.kind == PatchPumpHomeDeviceChipKind.danger;
    final child = Container(
      padding: EdgeInsets.fromLTRB(6.w, 2.w, 8.w, 2.w),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showBell) ...[
            Icon(
              Icons.notifications_outlined,
              size: 11.w,
              color: color,
            ),
            SizedBox(width: 3.w),
          ],
          Text(
            chip.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_11,
              fontWeight: FontWeight.w600,
              height: 1.3,
              color: color,
            ),
          ),
        ],
      ),
    );
    final blink = _blink;
    if (blink == null) return child;
    return FadeTransition(
      // prototype.css: alarmBlink 1s ease-in-out, 50% opacity .28.
      opacity: Tween<double>(begin: 1, end: 0.28).animate(
        blink.drive(CurveTween(curve: const Cubic(0.42, 0, 0.58, 1))),
      ),
      child: child,
    );
  }
}

class _HomeHintBanner extends StatelessWidget {
  const _HomeHintBanner({
    required this.action,
    required this.snapshot,
    required this.onFillGuide,
    required this.onWearGuide,
    required this.onSetBasal,
    required this.onStatusTap,
    required this.onCancelBolus,
    required this.onCancelTempBasal,
  });

  final PatchPumpHomeAction action;
  final PatchPumpSnapshot snapshot;
  final VoidCallback onFillGuide;
  final VoidCallback onWearGuide;
  final VoidCallback onSetBasal;
  final VoidCallback onStatusTap;
  final VoidCallback onCancelBolus;
  final VoidCallback onCancelTempBasal;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    // 对照原型 #homeStopErrorBanner 已隐藏：停止/换泵与 0x20 详情只留在蓝牙卡胶囊。
    if (snapshot.isStopped) {
      return const SizedBox.shrink();
    }

    final paused = snapshot.lifecycleStage == PatchPumpLifecycleStage.paused;
    if (paused) {
      return const SizedBox.shrink();
    }

    final bolus = snapshot.activeBolus;
    final temp = snapshot.activeTempBasal;
    final showBolus = bolus != null && bolus.isActiveAt(now);
    final showTemp = temp != null && temp.isActiveAt(now);
    if (showBolus || showTemp) {
      return Padding(
        padding: EdgeInsets.only(bottom: 14.w),
        child: Column(
          children: [
            if (showBolus)
              _TherapyBanner(
                title: patchPumpHomeBolusTypeLabel(bolus.mode),
                detail: _bolusTherapyDetail(bolus, now),
                onCancel: onCancelBolus,
              ),
            if (showBolus && showTemp) SizedBox(height: 8.w),
            if (showTemp)
              _TherapyBanner(
                title: '临时基础率',
                detail: _tempBasalTherapyDetail(temp),
                onCancel: onCancelTempBasal,
              ),
          ],
        ),
      );
    }

    final needsReconcile = snapshot.lifecycleStage ==
        PatchPumpLifecycleStage.reconciliationRequired;
    if (needsReconcile) {
      return _banner(
        background: patchPumpHomeOrangeLight,
        foreground: patchPumpHomeOrange,
        message: '设备状态需要重新确认',
        onTap: onStatusTap,
      );
    }

    final text = action.bannerText;
    if (text == null || text.isEmpty) {
      return const SizedBox.shrink();
    }
    final ok = action.bannerTone == PatchPumpHomeBannerTone.ok;
    final background = ok ? patchPumpHomeGreenLight : patchPumpHomeRedLight;
    final foreground = ok ? patchPumpHomeGreen : patchPumpHomeRed;
    final icon = action.bannerIcon == PatchPumpHomeBannerIcon.check
        ? Icons.check
        : Icons.info_outline;
    VoidCallback? onTap;
    if (action.bannerActionLabel == '灌药指引') {
      onTap = onFillGuide;
    } else if (action.bannerActionLabel == '佩戴指引') {
      onTap = onWearGuide;
    } else if (action.bannerActionLabel == '去设置基础率') {
      onTap = onSetBasal;
    }
    return _banner(
      background: background,
      foreground: foreground,
      message: text,
      actionLabel: action.bannerActionLabel,
      onTap: onTap,
      icon: icon,
    );
  }

  String _bolusTherapyDetail(PatchPumpActiveBolus bolus, DateTime now) {
    var injected = bolus.units;
    if (bolus.durationMin > 0) {
      final elapsed = now.difference(bolus.startedAt).inMilliseconds;
      final totalMs = bolus.durationMin * 60 * 1000;
      final pct = (elapsed / totalMs).clamp(0.0, 1.0);
      injected = (bolus.units * pct * 10).round() / 10;
    }
    final dose =
        '${injected.toStringAsFixed(1)} U / ${bolus.units.toStringAsFixed(1)}U';
    if (!bolus.isExtended) return dose;
    return '$dose  ${formatPatchPumpClock(bolus.startedAt)} - ${formatPatchPumpClock(bolus.endsAt)}';
  }

  String _tempBasalTherapyDetail(PatchPumpActiveTempBasal temp) {
    final rate = (temp.rateX100 / 100.0).toStringAsFixed(1);
    return '$rate U/h  ${formatPatchPumpClock(temp.startedAt)} - ${formatPatchPumpClock(temp.endsAt)}';
  }

  Widget _banner({
    required Color background,
    required Color foreground,
    required String message,
    String? actionLabel,
    VoidCallback? onTap,
    IconData icon = Icons.info_outline,
    Widget? leading,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        margin: EdgeInsets.only(bottom: 14.w),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.w),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(16.w),
        ),
        child: Row(
          children: [
            leading ?? Icon(icon, color: foreground, size: 16.w),
            SizedBox(width: 10.w),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_13,
                  fontWeight: FontWeight.w600,
                  color: foreground,
                ),
              ),
            ),
            if (actionLabel != null)
              Text(
                actionLabel,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_13,
                  fontWeight: FontWeight.w600,
                  color: foreground,
                  decoration: TextDecoration.underline,
                  decorationColor: foreground,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TherapyBanner extends StatelessWidget {
  const _TherapyBanner({
    required this.title,
    required this.detail,
    required this.onCancel,
  });

  final String title;
  final String detail;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(14.w, 12.w, 12.w, 12.w),
      decoration: BoxDecoration(
        color: patchPumpHomePrimaryLight,
        borderRadius: BorderRadius.circular(10.w),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_14,
                          fontWeight: FontWeight.w700,
                          color: patchPumpHomeTextMain,
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 8.w,
                        vertical: 2.w,
                      ),
                      decoration: BoxDecoration(
                        color: patchPumpHomePrimary,
                        borderRadius: BorderRadius.circular(6.w),
                      ),
                      child: Text(
                        '输注中',
                        style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 4.w),
                Text(
                  detail,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_13,
                    fontWeight: FontWeight.w500,
                    color: patchPumpHomeTextSub,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 12.w),
          GestureDetector(
            onTap: onCancel,
            child: Container(
              height: 36.w,
              alignment: Alignment.center,
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8.w),
              ),
              child: Text(
                '取消',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_13,
                  fontWeight: FontWeight.w600,
                  color: patchPumpHomePrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeStatsStack extends StatelessWidget {
  const _HomeStatsStack({
    required this.snapshot,
    this.onBasalTap,
    this.onBolusTap,
  });

  final PatchPumpSnapshot snapshot;
  final VoidCallback? onBasalTap;
  final VoidCallback? onBolusTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 14.w),
      child: Column(
        children: [
          PatchPumpTherapyStats(
            snapshot: snapshot,
            onBasalTap: onBasalTap,
            onBolusTap: onBolusTap,
          ),
          if (snapshot.isBound) ...[
            SizedBox(height: 14.w),
            const _GlucoseRow(),
          ],
        ],
      ),
    );
  }
}

class PatchPumpTherapyStats extends StatelessWidget {
  const PatchPumpTherapyStats({
    super.key,
    required this.snapshot,
    this.onBasalTap,
    this.onBolusTap,
  });

  final PatchPumpSnapshot snapshot;
  final VoidCallback? onBasalTap;
  final VoidCallback? onBolusTap;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final paused = snapshot.lifecycleStage == PatchPumpLifecycleStage.paused;
    final inserted =
        snapshot.lifecycleStage == PatchPumpLifecycleStage.inserted;
    final hideRate =
        inserted || paused || (!snapshot.isStopped && !snapshot.isBleConnected);
    final tempActive = patchPumpShowsHomeTempBasalRunProgress(snapshot, now);
    final basal = hideRate ? null : patchPumpDisplayBasalRate(snapshot);
    final activeBolus = snapshot.activeBolus;
    final bolusProgress = patchPumpShowsHomeBolusRunProgress(snapshot, now);
    final bolusBadge = patchPumpShowsHomeBolusInfusingBadge(snapshot, now);
    final bolusOn = bolusProgress || bolusBadge;
    final lastBolus = snapshot.lastBolus;
    final hideBolus = inserted;
    final bolusUnits = hideBolus
        ? null
        : bolusOn
            ? (activeBolus?.units ?? lastBolus?.units)
            : lastBolus?.units;
    final bolusTime = lastBolus?.startedAt ?? lastBolus?.finishedAt;
    return _StatCard(
      minHeight: patchPumpHomeTherapyStatMinHeight.w,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _StatCell(
                value: basal == null ? '--' : basal.toStringAsFixed(1),
                unit: 'U/h',
                label: (!hideRate && tempActive) ? '临时基础率' : '标准基础率',
                showInfusingBadge: false,
                progress: tempActive ? snapshot.activeTempBasal : null,
                onTap: patchPumpHomeBasalStatTappable(snapshot, now)
                    ? onBasalTap
                    : null,
              ),
            ),
            Container(width: 1.w, color: const Color(0xFFC5DBFF)),
            Expanded(
              child: _StatCell(
                value:
                    bolusUnits == null ? '--' : bolusUnits.toStringAsFixed(1),
                unit: 'U',
                label: bolusOn && activeBolus != null
                    ? patchPumpHomeBolusTypeLabel(activeBolus.mode)
                    : '最近大剂量',
                hint: (bolusOn || hideBolus)
                    ? ''
                    : formatPatchPumpLastBolusTime(bolusTime),
                showInfusingBadge: bolusBadge,
                bolus: bolusProgress ? activeBolus : null,
                onTap: bolusOn ? onBolusTap : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.child, this.minHeight});

  final Widget child;
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints:
          minHeight == null ? null : BoxConstraints(minHeight: minHeight!),
      padding: EdgeInsets.fromLTRB(0, 12.w, 0, 10.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6.w),
        border: Border.all(color: const Color(0xFFC5DBFF)),
      ),
      child: child,
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.value,
    required this.unit,
    required this.label,
    this.hint = '',
    this.showInfusingBadge = false,
    this.progress,
    this.bolus,
    this.onTap,
  });

  final String value;
  final String unit;
  final String label;
  final String hint;
  final bool showInfusingBadge;
  final PatchPumpActiveTempBasal? progress;
  final PatchPumpActiveBolus? bolus;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (bolus != null)
          PatchPumpTickingBuilder(
            endsAt: bolus!.endsAt,
            builder: (context, now) {
              final ratio = patchPumpElapsedProgress(
                bolus!.startedAt,
                bolus!.endsAt,
                now,
              );
              final delivered = bolus!.units * ratio;
              return _statValue(
                value: delivered.toStringAsFixed(1),
                unit: 'U',
                rest: ' / ${bolus!.units.toStringAsFixed(1)} U',
              );
            },
          )
        else
          _statValue(value: value, unit: unit),
        SizedBox(height: 2.w),
        Text(
          label,
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_12,
            color: patchPumpHomeTextSub,
          ),
        ),
        if (progress != null)
          Padding(
            padding: EdgeInsets.fromLTRB(10.w, 6.w, 10.w, 0),
            child: PatchPumpRunProgress(
              startedAt: progress!.startedAt,
              endsAt: progress!.endsAt,
            ),
          ),
        if (bolus != null)
          Padding(
            padding: EdgeInsets.fromLTRB(14.w, 6.w, 14.w, 0),
            child: PatchPumpRunProgress(
              startedAt: bolus!.startedAt,
              endsAt: bolus!.endsAt,
            ),
          ),
        SizedBox(height: 6.w),
        SizedBox(
          height: 22.w,
          child: showInfusingBadge
              ? Center(
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 10.w,
                      vertical: 2.w,
                    ),
                    decoration: BoxDecoration(
                      color: patchPumpHomePrimaryLight,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '正在输注',
                      style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_11,
                        fontWeight: FontWeight.w600,
                        color: patchPumpHomePrimary,
                      ),
                    ),
                  ),
                )
              : (hint.isEmpty
                  ? const SizedBox.shrink()
                  : Center(
                      child: Text(
                        hint,
                        style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_11,
                          fontWeight: FontWeight.w500,
                          color: patchPumpHomeTextSub,
                        ),
                      ),
                    )),
        ),
      ],
    );
    if (onTap == null) return content;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: content,
    );
  }

  Widget _statValue({
    required String value,
    required String unit,
    String rest = '',
  }) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: value,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_28,
              fontWeight: FontWeight.w700,
              color: patchPumpHomeTextMain,
              height: 1.0,
            ),
          ),
          TextSpan(
            text: ' $unit',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_13,
              fontWeight: FontWeight.w500,
              color: patchPumpHomeTextSub,
              height: 1.0,
            ),
          ),
          if (rest.isNotEmpty)
            TextSpan(
              text: rest,
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_12,
                fontWeight: FontWeight.w500,
                color: patchPumpHomeTextSub,
                height: 1.0,
              ),
            ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.snapshot,
    required this.onBasal,
    required this.onBolus,
    required this.onPause,
    required this.onResume,
    this.enabled = true,
  });

  final PatchPumpSnapshot snapshot;
  final VoidCallback onBasal;
  final VoidCallback onBolus;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final paused = snapshot.lifecycleStage == PatchPumpLifecycleStage.paused;
    final inserted =
        snapshot.lifecycleStage == PatchPumpLifecycleStage.inserted;
    final showPause = inserted ||
        snapshot.lifecycleStage == PatchPumpLifecycleStage.infusing ||
        paused;
    final pauseEnabled = enabled && !inserted && snapshot.isBleConnected;
    return Padding(
      padding: EdgeInsets.fromLTRB(0, 6.w, 0, 20.w),
      child: Row(
        children: [
          Expanded(
            child: _ActionButton(
              icon: Icons.water_drop_outlined,
              label: '基础率',
              enabled: enabled,
              onTap: onBasal,
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: _ActionButton(
              icon: Icons.vaccines_outlined,
              image: ImageConfig.imgBolusPump,
              label: '大剂量',
              enabled: enabled,
              onTap: onBolus,
            ),
          ),
          if (showPause) ...[
            SizedBox(width: 10.w),
            Expanded(
              child: _ActionButton(
                icon: paused ? Icons.play_arrow : Icons.pause,
                label: paused ? '恢复泵' : '暂停泵',
                enabled: pauseEnabled,
                danger: !paused,
                onTap: paused ? onResume : onPause,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    this.icon,
    this.image,
    required this.label,
    required this.onTap,
    this.enabled = true,
    this.danger = false,
  });

  final IconData? icon;
  final String? image;
  final String label;
  final VoidCallback onTap;
  final bool enabled;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final Color background;
    final Color foreground;
    final Color border;
    if (danger) {
      background = enabled ? patchPumpHomeOrange : const Color(0xFFC5C9D2);
      foreground = Colors.white;
      border = enabled ? patchPumpHomeOrange : const Color(0xFFC5C9D2);
    } else {
      background = Colors.white;
      foreground = patchPumpHomePrimary;
      border = patchPumpHomePrimaryLight2;
    }
    final leading = image != null
        ? Image.asset(image!, width: 16.w, height: 16.w)
        : Icon(icon, size: 16.w, color: foreground);
    return Opacity(
      opacity: enabled || danger ? 1 : 0.45,
      child: IgnorePointer(
        ignoring: !enabled,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22.w),
          child: Container(
            padding: EdgeInsets.symmetric(vertical: 11.w),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(22.w),
              border: Border.all(color: border, width: 1.5.w),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                leading,
                SizedBox(width: 6.w),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_14,
                    fontWeight: FontWeight.w600,
                    color: foreground,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GlucoseRow extends StatefulWidget {
  const _GlucoseRow();

  @override
  State<_GlucoseRow> createState() => _GlucoseRowState();
}

class _GlucoseRowState extends State<_GlucoseRow> {
  String _value = '--';
  String _time = '';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final patient = await DBUtil().getSinglePatient();
      final patientId = patient?.patientId;
      if (patientId == null) return;
      final records = await DBUtil().getGlucoseRecord(patientId);
      if (records.isEmpty || !mounted) return;
      records.sort((a, b) => b.measureTime.compareTo(a.measureTime));
      final latest = records.first;
      final value = latest.value;
      if (!mounted) return;
      setState(() {
        _value = value == null ? '--' : value.toStringAsFixed(1);
        _time = _clockFromMeasureTime(latest.measureTime);
      });
    } on Object {
      // 血糖为首页辅助展示，读取失败时保持占位。
    }
  }

  String _clockFromMeasureTime(String raw) {
    final parsed = DateTime.tryParse(raw.replaceFirst(' ', 'T'));
    if (parsed == null) {
      if (raw.length >= 16) return raw.substring(11, 16);
      return '';
    }
    return formatPatchPumpClock(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return _StatCard(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.w),
        child: Row(
          children: [
            Text(
              '最近血糖',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_13,
                color: patchPumpHomeTextSub,
              ),
            ),
            const Spacer(),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: _value,
                    style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_24,
                      fontWeight: FontWeight.w700,
                      color: patchPumpHomeTextMain,
                    ),
                  ),
                  TextSpan(
                    text: _value == '--' ? '' : ' mmol/L',
                    style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_12,
                      color: patchPumpHomeTextSub,
                    ),
                  ),
                ],
              ),
            ),
            if (_time.isNotEmpty) ...[
              SizedBox(width: 12.w),
              Text(
                _time,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_12,
                  color: patchPumpHomeTextSub,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HomeEmptyChartHint extends StatelessWidget {
  const _HomeEmptyChartHint();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.bar_chart_rounded,
            size: 26.w,
            color: patchPumpHomeTextWeak,
          ),
          SizedBox(height: 8.w),
          Text(
            '暂无数据',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_14,
              color: patchPumpHomeTextSub,
            ),
          ),
          SizedBox(height: 2.w),
          Text(
            '启动输注后展示胰岛素与血糖图谱',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_12,
              color: patchPumpHomeTextWeak,
            ),
          ),
        ],
      ),
    );
  }
}

class PatchPumpTrendCard extends StatefulWidget {
  const PatchPumpTrendCard(
      {super.key, required this.snapshot, required this.onMore});

  final PatchPumpSnapshot snapshot;
  final VoidCallback onMore;

  @override
  State<PatchPumpTrendCard> createState() => PatchPumpTrendCardState();
}

class PatchPumpTrendCardState extends State<PatchPumpTrendCard> {
  static const _hours = [3, 6, 12, 24];
  int _selectedHours = 24;

  @override
  Widget build(BuildContext context) {
    final snapshot = widget.snapshot;
    final segments = snapshot.isBound
        ? (patchPumpDisplayBasalProfile(snapshot)?.segments ??
            const <PatchPumpBasalSegment>[])
        : const <PatchPumpBasalSegment>[];
    final chart = PatchPumpHomeChart(
      chartHours: _selectedHours,
      segments: segments,
      lastBolus: snapshot.isBound ? snapshot.lastBolus : null,
      boundAt: snapshot.boundAt,
    );
    return Container(
      margin: EdgeInsets.only(bottom: 14.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.w),
        boxShadow: patchPumpHomeCardShadows(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '胰岛素与血糖图谱',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_15,
                  fontWeight: FontWeight.w600,
                  color: patchPumpHomeTextMain,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: widget.onMore,
                behavior: HitTestBehavior.opaque,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '输注记录',
                      style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_12,
                        color: patchPumpHomeTextSub,
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 16.w,
                      color: patchPumpHomeTextSub,
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 10.w),
          Row(
            children: [
              for (var i = 0; i < _hours.length; i++) ...[
                if (i > 0) SizedBox(width: 8.w),
                Expanded(
                  child: _HourChip(
                    hours: _hours[i],
                    selected: _selectedHours == _hours[i],
                    onTap: () => setState(() => _selectedHours = _hours[i]),
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: 16.w),
          if (!patchPumpShowsHomeInsulinChart(snapshot))
            Padding(
              padding: EdgeInsets.fromLTRB(0, 16.w, 0, 12.w),
              child: const _HomeEmptyChartHint(),
            )
          else ...[
            SizedBox(
              height: PatchPumpHomeChart.chartHeight.w,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  LineChart(
                    chart.backgroundChart(),
                    duration: Duration.zero,
                  ),
                  LineChart(
                    chart.basalChart(),
                    duration: Duration.zero,
                  ),
                  LineChart(
                    chart.bolusChart(),
                    duration: Duration.zero,
                  ),
                ],
              ),
            ),
            SizedBox(height: 8.w),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _legendDot(color: patchPumpHomePrimary, label: '基础率'),
                SizedBox(width: 18.w),
                _legendDot(color: patchPumpHomeOrange, label: '大剂量'),
                SizedBox(width: 18.w),
                _legendDot(color: patchPumpHomeGreen, label: '血糖'),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _legendDot({required Color color, required String label}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8.w,
          height: 8.w,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        SizedBox(width: 6.w),
        Text(
          label,
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_12,
            color: patchPumpHomeTextSub,
          ),
        ),
      ],
    );
  }
}

class _HourChip extends StatelessWidget {
  const _HourChip({
    required this.hours,
    required this.selected,
    required this.onTap,
  });

  final int hours;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 9.w),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? patchPumpHomePrimary : Colors.white,
          borderRadius: BorderRadius.circular(18.w),
          border: Border.all(
            color: selected ? patchPumpHomePrimary : patchPumpHomePrimaryLight2,
            width: 1.5.w,
          ),
        ),
        child: Text(
          '$hours小时',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_13,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : patchPumpHomePrimary,
          ),
        ),
      ),
    );
  }
}

class PatchPumpDetailPage extends StatelessWidget {
  const PatchPumpDetailPage({super.key, required this.viewModel});

  final PatchPumpViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: viewModel,
      builder: (context, _) {
        final snapshot = viewModel.state.snapshot;
        final stage = snapshot.lifecycleStage;
        final canPauseOrResume = stage == PatchPumpLifecycleStage.infusing ||
            stage == PatchPumpLifecycleStage.paused;
        final isPaused = stage == PatchPumpLifecycleStage.paused;
        final reservoir = patchPumpHomeReservoirText(snapshot);
        final reservoirText = reservoir == '--' ? '--' : '${reservoir}U';
        final alarmValue = snapshot.activeAlarms.isEmpty
            ? '暂无报警'
            : '${snapshot.activeAlarms.length} 条实时报警';
        final fillDone = snapshot.filled == true;
        final primeText = _primeText(stage);

        return PatchPumpScaffold(
          title: '设备详情',
          pageBackgroundColor: patchPumpHomeBg,
          body: ListView(
            padding: EdgeInsets.fromLTRB(16.w, 12.w, 16.w, 24.w),
            children: [
              PatchPumpHomeStyleCard(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 24.w),
                child: Column(
                  children: [
                    Container(
                      width: 64.w,
                      height: 64.w,
                      decoration: const BoxDecoration(
                        color: patchPumpHomePrimaryLight,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.bluetooth,
                        size: 28.w,
                        color: patchPumpHomePrimary,
                      ),
                    ),
                    SizedBox(height: 10.w),
                    Text(
                      'HesiPod 100',
                      style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_17,
                        fontWeight: FontWeight.w700,
                        color: patchPumpHomeTextMain,
                      ),
                    ),
                    SizedBox(height: 6.w),
                    Text(
                      patchPumpShowsHomeWearDuration(snapshot)
                          ? patchPumpHomeWearDurationText(snapshot)
                          : patchPumpHomeStatusLabel(stage),
                      style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_13,
                        fontWeight: FontWeight.w500,
                        color: patchPumpHomeTextSub,
                      ),
                    ),
                    if (PatchPumpHomeDeviceAlarm.fromSnapshot(snapshot)
                        case final badge?)
                      Padding(
                        padding: EdgeInsets.only(top: 8.w),
                        child: badge,
                      ),
                    if (canPauseOrResume) ...[
                      SizedBox(height: 16.w),
                      FractionallySizedBox(
                        widthFactor: 0.8,
                        child: PatchPumpMainButton(
                          label: isPaused ? '恢复泵' : '暂停泵',
                          busy: viewModel.state.isBusy,
                          onPressed: viewModel.state.isBusy
                              ? null
                              : () {
                                  if (isPaused) {
                                    unawaited(
                                      runPatchPumpResumeFlow(
                                        context: context,
                                        viewModel: viewModel,
                                      ),
                                    );
                                  } else {
                                    unawaited(
                                      runPatchPumpPauseFlow(
                                        context: context,
                                        viewModel: viewModel,
                                      ),
                                    );
                                  }
                                },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              PatchPumpHomeStyleCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '基本信息',
                      style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_15,
                        fontWeight: FontWeight.w600,
                        color: patchPumpHomeTextMain,
                      ),
                    ),
                    SizedBox(height: 10.w),
                    PatchPumpHomeInfoRow(
                      label: 'SN号',
                      value: snapshot.sn.isEmpty ? '--' : snapshot.sn,
                    ),
                    PatchPumpHomeInfoRow(
                      label: '当前电量',
                      value: snapshot.batteryPercent == null
                          ? '--'
                          : '${snapshot.batteryPercent}%',
                    ),
                    PatchPumpHomeInfoRow(
                      label: '剩余药量',
                      value: reservoirText,
                    ),
                    PatchPumpHomeInfoRow(
                      label: '灌药状态',
                      value: fillDone ? '已灌药' : '未灌药',
                      valueColor:
                          fillDone ? patchPumpHomeGreen : patchPumpHomeTextMain,
                    ),
                    PatchPumpHomeInfoRow(
                      label: '排气/充盈',
                      value: primeText,
                      valueColor: primeText == '已完成'
                          ? patchPumpHomeGreen
                          : patchPumpHomeTextMain,
                    ),
                    PatchPumpHomeInfoRow(
                      label: '蓝牙地址',
                      value: snapshot.mac.isEmpty ? '--' : snapshot.mac,
                    ),
                    PatchPumpHomeInfoRow(
                      label: '固件版本',
                      value: snapshot.firmwareVersion ?? '--',
                      showDivider: false,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(4.w, 4.w, 4.w, 10.w),
                child: Text(
                  '泵设置与维护',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_13,
                    fontWeight: FontWeight.w600,
                    color: patchPumpHomeTextSub,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              PatchPumpHomeStyleCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    PatchPumpHomeSettingsRow(
                      title: '安全参数设置',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              PatchPumpSafetyPage(viewModel: viewModel),
                        ),
                      ),
                    ),
                    PatchPumpHomeSettingsRow(
                      title: '泵报警信息',
                      value: alarmValue,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              PatchPumpAlarmPage(viewModel: viewModel),
                        ),
                      ),
                    ),
                    PatchPumpHomeSettingsRow(
                      title: '同步设备状态',
                      value: '重新读取',
                      showDivider: false,
                      onTap: () async {
                        final result = await viewModel.refresh();
                        if (context.mounted && !result.isSuccess) {
                          showPatchPumpResult(context, result);
                        }
                      },
                    ),
                  ],
                ),
              ),
              SizedBox(height: 6.w),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => unawaited(
                    runPatchPumpEndWearFlow(
                      context: context,
                      viewModel: viewModel,
                      replaceCurrentRoute: true,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: patchPumpHomeRed,
                    backgroundColor: Colors.white,
                    side: BorderSide(
                      color: patchPumpHomeRedLight,
                      width: 1.5.w,
                    ),
                    padding: EdgeInsets.symmetric(vertical: 15.w),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26.w),
                    ),
                  ),
                  child: Text(
                    '佩戴新泵',
                    style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_15,
                      fontWeight: FontWeight.w600,
                      color: patchPumpHomeRed,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _primeText(PatchPumpLifecycleStage stage) {
    switch (stage) {
      case PatchPumpLifecycleStage.primed:
      case PatchPumpLifecycleStage.inserting:
      case PatchPumpLifecycleStage.inserted:
      case PatchPumpLifecycleStage.infusing:
      case PatchPumpLifecycleStage.paused:
        return '已完成';
      case PatchPumpLifecycleStage.priming:
        return '进行中';
      default:
        return '未完成';
    }
  }
}
