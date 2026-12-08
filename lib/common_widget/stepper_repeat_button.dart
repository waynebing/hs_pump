import 'dart:async';

import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 支持单击与长按连续触发的步进按钮，带按压视觉反馈。
class StepperRepeatButton extends StatefulWidget {
  const StepperRepeatButton({
    super.key,
    required this.asset,
    required this.onStep,
    this.enabled = true,
  });

  final String asset;

  /// 执行一次步进；返回 false 表示已到边界，长按会自动停止。
  final bool Function() onStep;
  final bool enabled;

  @override
  State<StepperRepeatButton> createState() => _StepperRepeatButtonState();
}

class _StepperRepeatButtonState extends State<StepperRepeatButton> {
  Timer? _holdDelayTimer;
  Timer? _repeatTimer;
  bool _pressed = false;
  int _repeatTicks = 0;

  static const _initialHoldDelay = Duration(milliseconds: 400);
  static const _slowInterval = Duration(milliseconds: 120);
  static const _fastInterval = Duration(milliseconds: 50);
  static const _accelerateAfterTicks = 12;

  @override
  void dispose() {
    _cancelRepeat();
    super.dispose();
  }

  @override
  void didUpdateWidget(StepperRepeatButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _cancelRepeat();
      if (_pressed) {
        _setPressed(false);
      }
    }
  }

  void _cancelRepeat() {
    _holdDelayTimer?.cancel();
    _repeatTimer?.cancel();
    _holdDelayTimer = null;
    _repeatTimer = null;
    _repeatTicks = 0;
  }

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  bool _handleStep({bool haptic = false}) {
    if (!widget.enabled) return false;
    final changed = widget.onStep();
    if (haptic && changed) {
      HapticFeedback.selectionClick();
    }
    if (!changed) {
      _cancelRepeat();
      _setPressed(false);
    }
    return changed;
  }

  void _onTapDown(TapDownDetails _) {
    if (!widget.enabled) return;
    _setPressed(true);
    _handleStep(haptic: true);
    _holdDelayTimer?.cancel();
    _holdDelayTimer = Timer(_initialHoldDelay, _startRepeat);
  }

  void _startRepeat() {
    _repeatTimer?.cancel();
    _repeatTicks = 0;
    _scheduleNextTick();
  }

  void _scheduleNextTick() {
    if (!mounted || !widget.enabled) return;
    final interval =
        _repeatTicks >= _accelerateAfterTicks ? _fastInterval : _slowInterval;
    _repeatTimer = Timer(interval, () {
      if (!mounted || !widget.enabled) return;
      _repeatTicks++;
      _handleStep();
      if (widget.enabled && _repeatTimer != null) {
        _scheduleNextTick();
      }
    });
  }

  void _onTapEnd() {
    _cancelRepeat();
    _setPressed(false);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled;
    final showPressed = enabled && _pressed;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 7.w),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? _onTapDown : null,
        onTapUp: enabled ? (_) => _onTapEnd() : null,
        onTapCancel: enabled ? _onTapEnd : null,
        child: AnimatedScale(
          scale: showPressed ? 0.9 : 1.0,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 100),
            width: 32.w,
            height: 32.w,
            decoration: BoxDecoration(
              color: showPressed
                  ? COLOR_PRIMARY.withValues(alpha: 0.14)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8.w),
              border: showPressed
                  ? Border.all(
                      color: COLOR_PRIMARY.withValues(alpha: 0.25),
                      width: 1.w,
                    )
                  : null,
            ),
            alignment: Alignment.center,
            child: Opacity(
              opacity: enabled ? 1.0 : 0.35,
              child: Image.asset(
                widget.asset,
                width: 32.w,
                height: 32.w,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
