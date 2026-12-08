import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'patch_pump_ui_common.dart';

/// Presentation-only elapsed time. Never used to control pump delivery.
double patchPumpElapsedProgress(DateTime start, DateTime end, DateTime now) {
  final duration = end.difference(start).inMilliseconds;
  if (duration <= 0) return 0;
  return (now.difference(start).inMilliseconds / duration).clamp(0.0, 1.0);
}

class PatchPumpRunProgress extends StatefulWidget {
  const PatchPumpRunProgress({
    super.key,
    required this.startedAt,
    required this.endsAt,
    this.showTimes = false,
    this.color = patchPumpHomePrimary,
    this.titleBuilder,
  });

  final DateTime startedAt;
  final DateTime endsAt;
  final bool showTimes;
  final Color color;
  final String Function(double progress)? titleBuilder;

  @override
  State<PatchPumpRunProgress> createState() => _PatchPumpRunProgressState();
}

class _PatchPumpRunProgressState extends State<PatchPumpRunProgress> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    if (DateTime.now().isBefore(widget.endsAt)) {
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!DateTime.now().isBefore(widget.endsAt)) timer.cancel();
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void didUpdateWidget(covariant PatchPumpRunProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.startedAt != widget.startedAt ||
        oldWidget.endsAt != widget.endsAt) {
      _startTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _clock(DateTime time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final progress = patchPumpElapsedProgress(
        widget.startedAt, widget.endsAt, DateTime.now());
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.titleBuilder != null) ...[
          Text(widget.titleBuilder!(progress),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.w, color: patchPumpHomeTextMain)),
          SizedBox(height: 6.w),
        ],
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: progress, end: progress),
          duration: const Duration(milliseconds: 900),
          builder: (context, value, _) => LinearProgressIndicator(
            value: value,
            minHeight: 6.w,
            borderRadius: BorderRadius.circular(99),
            color: widget.color,
            backgroundColor: widget.color.withValues(alpha: 0.12),
            semanticsLabel: '输注时间进度',
          ),
        ),
        if (widget.showTimes) ...[
          SizedBox(height: 5.w),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(_clock(widget.startedAt),
                style: TextStyle(fontSize: 12.w, color: patchPumpHomeTextSub)),
            Text(_clock(widget.endsAt),
                style: TextStyle(fontSize: 12.w, color: patchPumpHomeTextSub)),
          ]),
        ],
      ],
    );
  }
}

/// Rebuilds [builder] every second until [endsAt]，用于首页已输注剂量等展示。
class PatchPumpTickingBuilder extends StatefulWidget {
  const PatchPumpTickingBuilder({
    super.key,
    required this.endsAt,
    required this.builder,
  });

  final DateTime endsAt;
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<PatchPumpTickingBuilder> createState() => _PatchPumpTickingBuilderState();
}

class _PatchPumpTickingBuilderState extends State<PatchPumpTickingBuilder> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    if (DateTime.now().isBefore(widget.endsAt)) {
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!DateTime.now().isBefore(widget.endsAt)) timer.cancel();
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void didUpdateWidget(covariant PatchPumpTickingBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.endsAt != widget.endsAt) {
      _startTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, DateTime.now());
}

class PatchPumpRunFooter extends StatelessWidget {
  const PatchPumpRunFooter(
      {super.key,
      required this.progress,
      required this.onCancel,
      this.busy = false});
  final Widget progress;
  final VoidCallback? onCancel;
  final bool busy;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: progress),
        SizedBox(width: 12.w),
        FilledButton(
          onPressed: busy ? null : onCancel,
          style: FilledButton.styleFrom(
              backgroundColor: patchPumpHomeRed,
              minimumSize: Size(0, 45.w),
              padding: EdgeInsets.symmetric(horizontal: 16.w)),
          child: Text(busy ? '处理中…' : '取消输注'),
        ),
      ]);
}
