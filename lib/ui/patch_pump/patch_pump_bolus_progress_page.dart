import 'dart:async';

import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/patch/presentation/patch_pump_view_model.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class PatchPumpBolusProgressPage extends StatefulWidget {
  const PatchPumpBolusProgressPage({
    super.key,
    required this.viewModel,
    required this.amount,
    required this.mode,
    required this.durationMin,
  });

  final PatchPumpViewModel viewModel;
  final double amount;
  final PatchPumpBolusMode mode;
  final int durationMin;

  @override
  State<PatchPumpBolusProgressPage> createState() =>
      _PatchPumpBolusProgressPageState();
}

class _PatchPumpBolusProgressPageState
    extends State<PatchPumpBolusProgressPage> {
  static const _regularProgress = Duration(seconds: 3);

  Timer? _ticker;
  var _progress = 0.0;
  var _done = false;
  var _cancelling = false;
  late final DateTime _startedAt;

  bool get _extended =>
      widget.mode == PatchPumpBolusMode.square ||
      widget.mode == PatchPumpBolusMode.dual;

  Duration get _totalDuration {
    if (_extended && widget.durationMin > 0) {
      return Duration(minutes: widget.durationMin);
    }
    return _regularProgress;
  }

  @override
  void initState() {
    super.initState();
    _startedAt = DateTime.now();
    widget.viewModel.addListener(_onViewModel);
    _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) {
      _tick();
    });
    _tick();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    widget.viewModel.removeListener(_onViewModel);
    super.dispose();
  }

  void _onViewModel() {
    if (!mounted) return;
    final active = widget.viewModel.state.snapshot.activeBolus;
    if (_extended && active == null && !_done) {
      setState(() {
        _done = true;
        _progress = 1;
      });
    }
  }

  void _tick() {
    if (!mounted || _done) return;
    final elapsed = DateTime.now().difference(_startedAt);
    final totalMs = _totalDuration.inMilliseconds;
    final next =
        totalMs <= 0 ? 1.0 : (elapsed.inMilliseconds / totalMs).clamp(0.0, 1.0);
    setState(() {
      _progress = next;
      if (next >= 1) _done = true;
    });
  }

  void _backHome() {
    final nav = Navigator.of(context);
    nav.pop();
    if (nav.canPop()) nav.pop();
  }

  Future<void> _cancel() async {
    if (_cancelling || _done) return;
    final confirmed = await confirmPatchPumpAction(
      context,
      title: '确认取消大剂量',
      message: '确认后将停止本次大剂量输注，已输注部分无法撤回。',
      confirmLabel: '确认取消',
      danger: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _cancelling = true);
    final result = await widget.viewModel.cancelActiveBolus();
    if (!mounted) return;
    setState(() => _cancelling = false);
    if (!result.isSuccess) {
      showPatchPumpResult(context, result);
      return;
    }
    _backHome();
  }

  @override
  Widget build(BuildContext context) {
    final percent = (_progress * 100).round();
    return PatchPumpScaffold(
      title: '大剂量输注',
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(24.w, 36.w, 24.w, 24.w),
          child: Column(
            children: [
              const Spacer(),
              Icon(
                _done ? Icons.check_circle_outline : Icons.opacity,
                size: 56.w,
                color: _done ? COLOR_00AE67 : COLOR_PRIMARY,
              ),
              SizedBox(height: 16.w),
              Text(
                _done ? '输注完成' : '正在输注大剂量',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_18,
                  fontWeight: FontWeight.w600,
                  color: Colors.black,
                ),
              ),
              SizedBox(height: 8.w),
              Text(
                _done
                    ? '本次大剂量已输注完成，请留意后续血糖变化'
                    : '剂量 ${widget.amount.toStringAsFixed(1)} U 正在输注中，请勿远离泵',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                  color: COLOR_666666,
                ),
              ),
              if (!_done) ...[
                SizedBox(height: 24.w),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4.w),
                  child: LinearProgressIndicator(
                    value: _progress,
                    minHeight: 8.w,
                    backgroundColor: COLOR_F6F7FB,
                    color: COLOR_PRIMARY,
                  ),
                ),
                SizedBox(height: 8.w),
                Text(
                  '$percent%',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_14,
                    color: COLOR_666666,
                  ),
                ),
              ],
              const Spacer(),
              TextButton(
                style: PatchPumpButtonStyles.mainButtonPositiveStyle.copyWith(
                  minimumSize:
                      WidgetStateProperty.all(Size(double.infinity, 45.w)),
                ),
                onPressed: _backHome,
                child: Text(
                  '返回首页',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: Colors.white,
                  ),
                ),
              ),
              if (!_done) ...[
                SizedBox(height: 12.w),
                TextButton(
                  style: PatchPumpButtonStyles.mainButtonNegativeStyle.copyWith(
                    minimumSize:
                        WidgetStateProperty.all(Size(double.infinity, 45.w)),
                  ),
                  onPressed: _cancelling ? null : () => unawaited(_cancel()),
                  child: Text(
                    _cancelling ? '取消中…' : '取消大剂量',
                    style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_16,
                      color: COLOR_PRIMARY,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
