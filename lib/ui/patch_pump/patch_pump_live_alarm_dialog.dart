import 'dart:async';

import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/pump/patch/application/patch_pump_live_alarm_presenter.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_alarm_popup.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/patch/presentation/patch_pump_view_model.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

class PatchPumpLiveAlarmContent {
  const PatchPumpLiveAlarmContent({
    required this.title,
    required this.message,
    this.code,
    this.severity = PatchPumpAlarmSeverity.advisory,
  });

  factory PatchPumpLiveAlarmContent.fromAlarm(PatchPumpAlarm alarm) {
    final String title;
    final String message;
    if ((alarm.code & 0x8000) != 0) {
      final copy = patchPumpStoppedAlertCopy([alarm]);
      title = copy.title;
      message = copy.message;
    } else {
      final copy = patchPumpAlarmCopyForCode(alarm.code, name: alarm.name);
      title = copy.title;
      message = copy.message;
    }
    return PatchPumpLiveAlarmContent(
      title: title,
      message: message,
      code: alarm.code,
      severity: alarm.severity,
    );
  }

  final String title;
  final String message;
  final int? code;
  final PatchPumpAlarmSeverity severity;
}

/// 0x20 实时告警弹窗：全局只保留一条，新内容覆盖当前展示。
class PatchPumpLiveAlarmDialog {
  PatchPumpLiveAlarmDialog._();

  static const String routeName = 'patch_pump_live_alarm';

  static final ValueNotifier<PatchPumpLiveAlarmContent?> content =
      ValueNotifier<PatchPumpLiveAlarmContent?>(null);

  static bool _open = false;
  static VoidCallback? onUserClosed;

  static bool get isOpen => _open;

  static bool get isCurrentRoute =>
      Get.routing.route?.settings.name == routeName;

  static void show(PatchPumpLiveAlarmContent next) {
    content.value = next;
    if (_open) return;
    _open = true;
    Get.dialog(
      const _PatchPumpLiveAlarmDialogView(),
      barrierDismissible: false,
      name: routeName,
    ).whenComplete(() {
      final closedByUser = _open && content.value != null;
      _open = false;
      if (closedByUser) {
        content.value = null;
        onUserClosed?.call();
      }
    });
  }

  static void dismiss() {
    content.value = null;
    if (_open && isCurrentRoute) {
      Get.back();
    }
    _open = false;
  }
}

class _PatchPumpLiveAlarmDialogView extends StatelessWidget {
  const _PatchPumpLiveAlarmDialogView();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PatchPumpLiveAlarmContent?>(
      valueListenable: PatchPumpLiveAlarmDialog.content,
      builder: (context, data, _) {
        final title = data?.title ?? '';
        final message = data?.message ?? '';
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8.w),
          ),
          title: Text(
            title,
            style: TextStyle(
              color: COLOR_333333,
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: COLOR_333333,
              fontSize: CommonTextStyles.TEXT_SIZE_14,
            ),
          ),
          actionsPadding: EdgeInsets.zero,
          actions: [
            Column(
              children: [
                Container(
                  height: 1.w,
                  width: double.infinity,
                  color: COLOR_CDCDCD,
                ),
                InkWell(
                  splashColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                  onTap: () => Get.back(),
                  child: Container(
                    height: 55.w,
                    alignment: Alignment.center,
                    child: Text(
                      '我知道了',
                      style: TextStyle(
                        color: COLOR_PRIMARY,
                        fontSize: CommonTextStyles.TEXT_SIZE_15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// 监听 0x20 实时事件，把弹窗决策接到 [PatchPumpLiveAlarmDialog]。
class PatchPumpLiveAlarmHost extends StatefulWidget {
  const PatchPumpLiveAlarmHost({
    super.key,
    required this.viewModel,
    required this.child,
  });

  final PatchPumpViewModel viewModel;
  final Widget child;

  @override
  State<PatchPumpLiveAlarmHost> createState() => _PatchPumpLiveAlarmHostState();
}

class _PatchPumpLiveAlarmHostState extends State<PatchPumpLiveAlarmHost> {
  final PatchPumpLiveAlarmPresenter _presenter = PatchPumpLiveAlarmPresenter();
  StreamSubscription<PatchPumpAlarmSignal>? _subscription;
  bool _stoppedShown = false;

  PatchPumpViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    PatchPumpLiveAlarmDialog.onUserClosed = _presenter.acknowledge;
    _subscription = _viewModel.alarmSignals.listen(_onSignal);
    _viewModel.addListener(_onViewModel);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncDialog(_presenter.seed(_viewModel.state.snapshot.activeAlarms));
      _maybeShowStopped();
    });
  }

  @override
  void didUpdateWidget(covariant PatchPumpLiveAlarmHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel == widget.viewModel) return;
    _subscription?.cancel();
    oldWidget.viewModel.removeListener(_onViewModel);
    _presenter.reset();
    PatchPumpLiveAlarmDialog.dismiss();
    _stoppedShown = false;
    PatchPumpLiveAlarmDialog.onUserClosed = _presenter.acknowledge;
    _subscription = _viewModel.alarmSignals.listen(_onSignal);
    _viewModel.addListener(_onViewModel);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _viewModel.removeListener(_onViewModel);
    if (PatchPumpLiveAlarmDialog.onUserClosed == _presenter.acknowledge) {
      PatchPumpLiveAlarmDialog.onUserClosed = null;
    }
    PatchPumpLiveAlarmDialog.dismiss();
    super.dispose();
  }

  void _onSignal(PatchPumpAlarmSignal signal) {
    _syncDialog(_presenter.apply(signal));
  }

  void _onViewModel() {
    final snapshot = _viewModel.state.snapshot;
    if (!snapshot.isBound) {
      _presenter.reset();
      PatchPumpLiveAlarmDialog.dismiss();
      _stoppedShown = false;
      return;
    }
    _maybeShowStopped();
  }

  void _maybeShowStopped() {
    final snapshot = _viewModel.state.snapshot;
    if (snapshot.lifecycleStage != PatchPumpLifecycleStage.stopped) {
      _stoppedShown = false;
      return;
    }
    if (_stoppedShown) return;
    _stoppedShown = true;
    if (_presenter.showing != null || PatchPumpLiveAlarmDialog.isOpen) return;
    final copy = patchPumpStoppedAlertCopy(snapshot.activeAlarms);
    PatchPumpLiveAlarmDialog.show(
      PatchPumpLiveAlarmContent(
        title: copy.title,
        message: copy.message,
        severity: PatchPumpAlarmSeverity.critical,
      ),
    );
  }

  void _syncDialog(PatchPumpAlarm? alarm) {
    if (alarm == null) {
      PatchPumpLiveAlarmDialog.dismiss();
      return;
    }
    PatchPumpLiveAlarmDialog.show(
      PatchPumpLiveAlarmContent.fromAlarm(alarm),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
