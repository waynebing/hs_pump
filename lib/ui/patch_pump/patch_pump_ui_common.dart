import 'dart:async';
import 'dart:math' as math;

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/common_widget/custom_dialog.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_alarm_popup.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_proto_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

const LinearGradient patchPumpSelectedGradient = LinearGradient(
  colors: [patchPumpHomePrimary, patchPumpHomePrimary],
);

/// 贴敷泵首页 / 底栏对照原型 `prototype.css` tokens，不改全局 [COLOR_PRIMARY]。
const Color patchPumpHomeBg = Color(0xFFF5F6FA);

/// 标题栏与系统状态栏跟页面背景同色，避免顶部出现分层色块。
const Color patchPumpTitleBarBg = patchPumpHomeBg;

const SystemUiOverlayStyle patchPumpHomeOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: patchPumpHomeBg,
  systemNavigationBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarIconBrightness: Brightness.dark,
);

const Color patchPumpHomePrimary = Color(0xFF2E7CF6);
const Color patchPumpHomePrimaryLight = Color(0xFFEAF2FF);
const Color patchPumpHomePrimaryLight2 = Color(0xFFDCEBFF);
const Color patchPumpHomeGreen = Color(0xFF3DBE8B);
const Color patchPumpHomeGreenLight = Color(0xFFE7F8EF);
const Color patchPumpHomeOrange = Color(0xFFFF9F40);
const Color patchPumpHomeOrangeLight = Color(0xFFFFF2E3);
const Color patchPumpHomeYellow = Color(0xFFFFC542);
const Color patchPumpHomeYellowLight = Color(0xFFFFF7E3);
const Color patchPumpHomeRed = Color(0xFFFF5C5C);
const Color patchPumpHomeRedLight = Color(0xFFFFEAEA);
const Color patchPumpHomeTextMain = Color(0xFF1A1D26);
const Color patchPumpHomeTextSub = Color(0xFF8A8F9C);
const Color patchPumpHomeTextWeak = Color(0xFFB7BBC6);
const Color patchPumpHomeBorder = Color(0xFFEEF0F4);

List<BoxShadow> patchPumpHomeCardShadows() => [
      BoxShadow(
        color: const Color.fromRGBO(30, 50, 90, 0.06),
        blurRadius: 24.w,
        offset: Offset(0, 8.w),
      ),
    ];

class PatchPumpScaffold extends StatelessWidget {
  const PatchPumpScaffold({
    super.key,
    required this.title,
    required this.body,
    this.rightWidgets,
    this.pageBackgroundColor,
    this.navBackgroundColor,
    this.bottomBar,
  });

  final String title;
  final Widget body;
  final List<Widget>? rightWidgets;
  final Color? pageBackgroundColor;
  final Color? navBackgroundColor;
  final Widget? bottomBar;

  @override
  Widget build(BuildContext context) {
    final pageBg = pageBackgroundColor ?? patchPumpHomeBg;
    final navBg = navBackgroundColor ?? pageBg;
    final overlay = patchPumpHomeOverlayStyle.copyWith(statusBarColor: navBg);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: pageBg,
        appBar: AppBar(
          backgroundColor: navBg,
          systemOverlayStyle: overlay,
          foregroundColor: patchPumpHomeTextMain,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          toolbarHeight: 50.w,
          centerTitle: true,
          leadingWidth: 46.w,
          leading: IconButton(
            tooltip: '返回',
            icon: Icon(Icons.chevron_left, size: 24.w),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: Text(title,
              style: TextStyle(fontSize: 17.w, fontWeight: FontWeight.w600)),
          actions: rightWidgets,
        ),
        body: SafeArea(top: false, bottom: false, child: body),
        bottomNavigationBar:
            bottomBar == null ? null : SafeArea(top: false, child: bottomBar!),
      ),
    );
  }
}

class PatchPumpGradientChip extends StatelessWidget {
  const PatchPumpGradientChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.width,
    this.height,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        height: height ?? 32.w,
        padding: width == null
            ? EdgeInsets.symmetric(horizontal: 12.w)
            : EdgeInsets.zero,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? null : Colors.white,
          gradient: selected ? patchPumpSelectedGradient : null,
          borderRadius: BorderRadius.circular(8.w),
          border: selected
              ? null
              : Border.all(
                  color: COLOR_0267F3.withValues(alpha: 0.4),
                  width: 1,
                ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_14,
            color: selected ? Colors.white : COLOR_PRIMARY,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class PatchPumpSchemeChip extends StatelessWidget {
  const PatchPumpSchemeChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.onEdit,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.w),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? null : Colors.white,
          gradient: selected ? patchPumpSelectedGradient : null,
          borderRadius: BorderRadius.circular(18.w),
          border: Border.all(
            color: selected ? patchPumpHomePrimary : patchPumpHomePrimaryLight2,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_12,
                color: selected ? Colors.white : patchPumpHomePrimary,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
            if (onEdit != null) ...[
              SizedBox(width: 4.w),
              GestureDetector(
                onTap: onEdit,
                child: Icon(
                  Icons.edit_outlined,
                  size: 12.w,
                  color: selected ? Colors.white : patchPumpHomePrimary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class PatchPumpAddSchemeButton extends StatelessWidget {
  const PatchPumpAddSchemeButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: CustomPaint(
        foregroundPainter: _PatchPumpDashedCirclePainter(
          color: patchPumpHomePrimary,
          strokeWidth: 1.5,
        ),
        child: Container(
          width: 32.w,
          height: 32.w,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: patchPumpHomePrimaryLight,
            shape: BoxShape.circle,
          ),
          child: Text(
            '+',
            style: TextStyle(
              fontSize: 22.w,
              color: patchPumpHomePrimary,
              fontWeight: FontWeight.w500,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}

class _PatchPumpDashedCirclePainter extends CustomPainter {
  const _PatchPumpDashedCirclePainter({
    required this.color,
    required this.strokeWidth,
  });

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: radius,
    );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    const dash = 3.0;
    const gap = 2.0;
    final path = Path()..addOval(rect);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PatchPumpDashedCirclePainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}

/// 贴敷泵剂量/基础率圆形 ± 步进，对照原型 `.stepctrl`。
class PatchPumpCircleStepButton extends StatefulWidget {
  const PatchPumpCircleStepButton({
    super.key,
    required this.label,
    required this.onStep,
    required this.enabled,
  });

  final String label;
  final bool Function() onStep;
  final bool enabled;

  @override
  State<PatchPumpCircleStepButton> createState() =>
      _PatchPumpCircleStepButtonState();
}

class _PatchPumpCircleStepButtonState extends State<PatchPumpCircleStepButton> {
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
  void didUpdateWidget(covariant PatchPumpCircleStepButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _cancelRepeat();
      if (_pressed) {
        setState(() => _pressed = false);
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

  bool _handleStep({bool haptic = false}) {
    if (!widget.enabled) return false;
    final changed = widget.onStep();
    if (haptic && changed) {
      HapticFeedback.selectionClick();
    }
    if (!changed) {
      _cancelRepeat();
      if (_pressed) {
        setState(() => _pressed = false);
      }
    }
    return changed;
  }

  void _onTapDown(TapDownDetails _) {
    if (!widget.enabled) return;
    setState(() => _pressed = true);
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
    if (_pressed) {
      setState(() => _pressed = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? _onTapDown : null,
      onTapUp: enabled ? (_) => _onTapEnd() : null,
      onTapCancel: enabled ? _onTapEnd : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 100),
        opacity: enabled ? 1 : 0.35,
        child: Container(
          width: 40.w,
          height: 40.w,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _pressed ? patchPumpHomePrimaryLight : Colors.white,
            shape: BoxShape.circle,
            border: Border.all(
              color: patchPumpHomePrimaryLight2,
              width: 1.5,
            ),
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_20,
              color: patchPumpHomePrimary,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}

/// 对照原型 `.basal-rate-max-hint`：剂量 / 基础率下方的「最大可设置」提示。
class PatchPumpMaxSettableHint extends StatelessWidget {
  const PatchPumpMaxSettableHint({
    super.key,
    required this.label,
    required this.tipMessage,
    required this.questionSemanticLabel,
  });

  final String label;
  final String tipMessage;
  final String questionSemanticLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: 2.w),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.w,
                fontWeight: FontWeight.w400,
                height: 1.4,
                color: patchPumpHomeYellow,
              ),
            ),
            SizedBox(width: 4.w),
            PatchPumpQuestionHintButton(
              message: tipMessage,
              semanticLabel: questionSemanticLabel,
              color: patchPumpHomeYellow,
            ),
          ],
        ),
      ),
    );
  }
}

/// 对照原型 `.dose-max-hint-q` + `showProtoFeatureTip`。
/// 不用 Material [Tooltip]：它的 overlay 会铺满全屏并吞掉点击，页面刷新时可能关不掉。
class PatchPumpQuestionHintButton extends StatefulWidget {
  const PatchPumpQuestionHintButton({
    super.key,
    required this.message,
    required this.semanticLabel,
    required this.color,
  });

  final String message;
  final String semanticLabel;
  final Color color;

  @override
  State<PatchPumpQuestionHintButton> createState() =>
      _PatchPumpQuestionHintButtonState();
}

class _PatchPumpQuestionHintButtonState
    extends State<PatchPumpQuestionHintButton> {
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  Timer? _hideTimer;

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _toggleTip() {
    if (_portal.isShowing) {
      _hideTip();
      return;
    }
    _portal.show();
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(milliseconds: 2800), _hideTip);
  }

  void _hideTip() {
    _hideTimer?.cancel();
    _hideTimer = null;
    if (!mounted) return;
    if (_portal.isShowing) {
      _portal.hide();
    }
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: (context) {
        return IgnorePointer(
          child: Stack(
            children: [
              CompositedTransformFollower(
                link: _link,
                showWhenUnlinked: false,
                targetAnchor: Alignment.topCenter,
                followerAnchor: Alignment.bottomCenter,
                offset: Offset(0, -8.w),
                child: Material(
                  color: Colors.transparent,
                  child: _PatchPumpFeatureTipBubble(message: widget.message),
                ),
              ),
            ],
          ),
        );
      },
      child: CompositedTransformTarget(
        link: _link,
        child: Semantics(
          button: true,
          label: widget.semanticLabel,
          child: GestureDetector(
            onTap: _toggleTip,
            behavior: HitTestBehavior.opaque,
            child: SizedBox(
              width: 28.w,
              height: 28.w,
              child: Center(
                child: Container(
                  width: 12.w,
                  height: 12.w,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: widget.color, width: 1),
                  ),
                  child: Text(
                    '?',
                    style: TextStyle(
                      fontSize: 8.w,
                      fontWeight: FontWeight.w700,
                      height: 1,
                      color: widget.color,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PatchPumpFeatureTipBubble extends StatelessWidget {
  const _PatchPumpFeatureTipBubble({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width - 16.w,
          ),
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.w),
          decoration: BoxDecoration(
            color: patchPumpHomeTextMain,
            borderRadius: BorderRadius.circular(8.w),
            boxShadow: [
              BoxShadow(
                color: const Color.fromRGBO(0, 0, 0, 0.18),
                blurRadius: 20.w,
                offset: Offset(0, 8.w),
              ),
            ],
          ),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 12.w,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
        ),
        CustomPaint(
          size: Size(10.w, 5.w),
          painter: const _PatchPumpFeatureTipArrowPainter(),
        ),
      ],
    );
  }
}

class _PatchPumpFeatureTipArrowPainter extends CustomPainter {
  const _PatchPumpFeatureTipArrowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = patchPumpHomeTextMain;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 仅用于贴敷泵，避免其它泵沿用的渐变按钮影响原型样式。
class PatchPumpButtonStyles {
  static ButtonStyle get mainButtonStyle =>
      _style(patchPumpHomePrimary, Colors.white);
  static ButtonStyle get mainButtonPositiveStyle => mainButtonStyle;
  static ButtonStyle get mainButtonUnableStyle =>
      _style(const Color(0xFFC5C9D2), Colors.white);
  static ButtonStyle get mainButtonNegativeStyle =>
      _style(Colors.white, patchPumpHomeTextSub).copyWith(
        side: const WidgetStatePropertyAll(
            BorderSide(color: patchPumpHomeBorder)),
      );
  static ButtonStyle get mainButtonWarnStyle =>
      _style(patchPumpHomeOrange, Colors.white);
  static ButtonStyle get mainButtonDangerStyle =>
      _style(patchPumpHomeRed, Colors.white).copyWith(
        elevation: const WidgetStatePropertyAll(10),
        shadowColor: WidgetStatePropertyAll(
          patchPumpHomeRed.withValues(alpha: 0.3),
        ),
      );

  static ButtonStyle _style(Color background, Color foreground) =>
      TextButton.styleFrom(
        minimumSize: Size(0, 52.w),
        padding: EdgeInsets.symmetric(horizontal: 16.w),
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: const Color(0xFFC5C9D2),
        disabledForegroundColor: Colors.white,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(26.w)),
        textStyle: TextStyle(fontSize: 16.w, fontWeight: FontWeight.w600),
      );
}

class PatchPumpOutlineButton extends StatelessWidget {
  const PatchPumpOutlineButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.foregroundColor = patchPumpHomeTextSub,
    this.borderColor = patchPumpHomeBorder,
  });
  final String label;
  final VoidCallback? onPressed;
  final Color foregroundColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: Size(0, 52.w),
        padding: EdgeInsets.symmetric(horizontal: 12.w),
        backgroundColor: Colors.white,
        foregroundColor: foregroundColor,
        side: BorderSide(color: borderColor),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(26.w)),
        textStyle: TextStyle(fontSize: 16.w, fontWeight: FontWeight.w600),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, maxLines: 1, softWrap: false),
      ),
    );
  }
}

class PatchPumpMainButton extends StatelessWidget {
  const PatchPumpMainButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.busyLabel = '处理中…',
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final String busyLabel;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: patchPumpHomePrimary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFC5C9D2),
          disabledForegroundColor: Colors.white,
          minimumSize: Size(0, 52.w),
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(26.w)),
          textStyle: TextStyle(fontSize: 16.w, fontWeight: FontWeight.w600),
        ),
        onPressed: enabled ? onPressed : null,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            busy ? busyLabel : label,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

/// 对照原型 `.modal-card`：圆角居中弹窗，底部并排描边/主按钮。
class PatchPumpCenterDialog extends StatelessWidget {
  const PatchPumpCenterDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.cancelLabel,
    this.body,
    this.warnConfirm = false,
    this.dangerConfirm = false,
    this.messageAlign = TextAlign.center,
    this.insetHorizontal = 36,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String? cancelLabel;
  final Widget? body;
  final bool warnConfirm;
  final bool dangerConfirm;
  final TextAlign messageAlign;
  final double insetHorizontal;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: EdgeInsets.symmetric(horizontal: insetHorizontal.w),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20.w),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(22.w, 26.w, 22.w, 22.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                fontWeight: FontWeight.w700,
                color: patchPumpHomeTextMain,
              ),
            ),
            SizedBox(height: 8.w),
            Text(
              message,
              textAlign: messageAlign,
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_13,
                height: 1.6,
                color: patchPumpHomeTextSub,
              ),
            ),
            if (body != null) ...[
              SizedBox(height: 16.w),
              body!,
            ],
            SizedBox(height: 20.w),
            if (cancelLabel == null)
              SizedBox(
                width: double.infinity,
                height: 54.w,
                child: ElevatedButton(
                  style: PatchPumpButtonStyles.mainButtonStyle,
                  onPressed: () => Navigator.of(context).pop(true),
                  child: Text(confirmLabel),
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 54.w,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: patchPumpHomeTextSub,
                          side: const BorderSide(color: patchPumpHomeBorder),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26.w),
                          ),
                          textStyle: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: Text(cancelLabel!),
                      ),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: SizedBox(
                      height: 54.w,
                      child: ElevatedButton(
                        style: dangerConfirm
                            ? PatchPumpButtonStyles.mainButtonDangerStyle
                            : warnConfirm
                                ? PatchPumpButtonStyles.mainButtonWarnStyle
                                : PatchPumpButtonStyles.mainButtonStyle,
                        onPressed: () => Navigator.of(context).pop(true),
                        child: Text(confirmLabel),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

Future<bool> confirmPatchPumpPrototypeAction({
  BuildContext? context,
  required String title,
  required String message,
  String confirmLabel = '确认',
  bool warn = false,
  bool danger = false,
  double insetHorizontal = 36,
}) async {
  final dialog = PatchPumpCenterDialog(
    title: title,
    message: message,
    cancelLabel: '取消',
    confirmLabel: confirmLabel,
    warnConfirm: warn,
    dangerConfirm: danger,
    insetHorizontal: insetHorizontal,
  );
  if (context != null) {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (_) => dialog,
        ) ==
        true;
  }
  return await Get.dialog<bool>(dialog, barrierDismissible: false) == true;
}

String patchPumpBatteryIconAsset(int? percent) {
  if (percent == null || percent < 0) return ImageConfig.imgPumpBattery25;
  if (percent > 75) return ImageConfig.imgPumpBattery100;
  if (percent > 50) return ImageConfig.imgPumpBattery75;
  if (percent > 25) return ImageConfig.imgPumpBattery50;
  return ImageConfig.imgPumpBattery25;
}

String patchPumpStageText(PatchPumpLifecycleStage stage) {
  switch (stage) {
    case PatchPumpLifecycleStage.infusing:
      return '输注中';
    case PatchPumpLifecycleStage.paused:
      return '已暂停';
    case PatchPumpLifecycleStage.awaitingFill:
      return '待灌药';
    case PatchPumpLifecycleStage.filled:
      return '已灌药';
    case PatchPumpLifecycleStage.priming:
      return '充盈排气中';
    case PatchPumpLifecycleStage.primed:
      return '待植入';
    case PatchPumpLifecycleStage.inserting:
      return '植入中';
    case PatchPumpLifecycleStage.inserted:
      return '待启动';
    case PatchPumpLifecycleStage.reconciliationRequired:
      return '需确认状态';
    case PatchPumpLifecycleStage.stopped:
      return '已停止';
    case PatchPumpLifecycleStage.initializing:
      return '初始化中';
    case PatchPumpLifecycleStage.disconnected:
      return '未连接';
  }
}

/// 首页设备条状态文案，对照原型 `homePumpStatusLabel`。
String patchPumpHomeStatusLabel(PatchPumpLifecycleStage stage) {
  switch (stage) {
    case PatchPumpLifecycleStage.awaitingFill:
    case PatchPumpLifecycleStage.initializing:
      return '连接成功';
    case PatchPumpLifecycleStage.filled:
      return '已灌药';
    case PatchPumpLifecycleStage.priming:
      return '正在充盈';
    case PatchPumpLifecycleStage.primed:
      return '待植入';
    case PatchPumpLifecycleStage.inserting:
      return '植入中';
    case PatchPumpLifecycleStage.inserted:
      return '待输注';
    case PatchPumpLifecycleStage.infusing:
      return '输注中';
    case PatchPumpLifecycleStage.paused:
      return '输注暂停';
    case PatchPumpLifecycleStage.stopped:
      return '已停止运行';
    case PatchPumpLifecycleStage.reconciliationRequired:
      return '需确认状态';
    case PatchPumpLifecycleStage.disconnected:
      return '未连接';
  }
}

/// 首页剩余药量：未灌药显示 `--`，>50U 用未知标志显示 `>50`。
String patchPumpHomeReservoirText(PatchPumpSnapshot snapshot) {
  final stage = snapshot.lifecycleStage;
  final showAmount = snapshot.filled == true ||
      stage == PatchPumpLifecycleStage.filled ||
      stage == PatchPumpLifecycleStage.priming ||
      stage == PatchPumpLifecycleStage.primed ||
      stage == PatchPumpLifecycleStage.inserting ||
      stage == PatchPumpLifecycleStage.inserted ||
      snapshot.isWearing ||
      snapshot.isStopped;
  if (!showAmount) return '--';
  return formatPatchPumpReservoirAmount(
    unknown: snapshot.reservoirUnknown,
    amountX100: snapshot.reservoirX100,
  );
}

String formatPatchPumpAmount(int? amountX100) =>
    amountX100 == null ? '--' : (amountX100 / 100).toStringAsFixed(1);

/// ≤50U 显示确定数字；>50U 只根据未知标志显示 `>50`，不解析哨兵值。
String formatPatchPumpReservoirAmount({
  required bool unknown,
  int? amountX100,
}) {
  if (unknown) {
    return '>${PatchPumpProtocolConstants.reservoirPreciseMaxUnits}';
  }
  return formatPatchPumpAmount(amountX100);
}

String formatPatchPumpBolusTime(DateTime? time) {
  if (time == null) return '';
  final month = time.month.toString().padLeft(2, '0');
  final day = time.day.toString().padLeft(2, '0');
  return '$month-$day ${formatPatchPumpClock(time)}';
}

/// 对照原型 `formatLastBolusTime`：当天只显示时分，非当天显示 `MM-DD HH:mm`。
String formatPatchPumpLastBolusTime(DateTime? time, {DateTime? now}) {
  if (time == null) return '';
  final clock = formatPatchPumpClock(time);
  final today = now ?? DateTime.now();
  if (isSamePatchPumpCalendarDay(time, today)) return clock;
  return formatPatchPumpBolusTime(time);
}

bool isSamePatchPumpCalendarDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String formatPatchPumpClock(DateTime time) {
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

/// 对照原型 `formatWearHoursText`。起点为植入成功时刻，只展示整小时。
String formatPatchPumpWearDuration(DateTime? start, {DateTime? now}) {
  final from = start ?? now ?? DateTime.now();
  final to = now ?? DateTime.now();
  var minutes = to.difference(from).inMinutes;
  if (minutes < 0) minutes = 0;
  final hours = minutes ~/ 60;
  return '已佩戴$hours小时';
}

bool patchPumpShowsHomeWearDuration(PatchPumpSnapshot snapshot) =>
    snapshot.lifecycleStage.showsWearDuration;

/// 首页佩戴时长：从植入成功时刻起算。
String patchPumpHomeWearDurationText(
  PatchPumpSnapshot snapshot, {
  DateTime? now,
}) {
  return formatPatchPumpWearDuration(snapshot.insertedAt, now: now);
}

/// 胰岛素图谱：05 输注中、06 暂停、07 已停止展示趋势。
/// 以生命周期为准，避免泵状态码仍停留在 04 时把输注中误判成空图谱。
bool patchPumpShowsHomeInsulinChart(PatchPumpSnapshot snapshot) {
  if (!snapshot.isBound) return false;
  switch (snapshot.lifecycleStage) {
    case PatchPumpLifecycleStage.infusing:
    case PatchPumpLifecycleStage.paused:
    case PatchPumpLifecycleStage.stopped:
      return true;
    case PatchPumpLifecycleStage.inserted:
      return false;
    default:
      return snapshot.deviceStatusCode ==
              PatchPumpProtocolConstants.deviceStatusInfusing ||
          snapshot.deviceStatusCode ==
              PatchPumpProtocolConstants.deviceStatusInfusionPaused ||
          snapshot.deviceStatusCode ==
              PatchPumpProtocolConstants.deviceStatusStopped;
  }
}

/// 04 已植入展示空图谱卡片；05/06/07 展示趋势数据。
bool patchPumpShowsHomeChartCard(PatchPumpSnapshot snapshot) {
  if (!snapshot.isBound) return false;
  if (snapshot.lifecycleStage == PatchPumpLifecycleStage.inserted) {
    return true;
  }
  return patchPumpShowsHomeInsulinChart(snapshot);
}

/// 抽屉运行状态：对照原型 `syncAppDrawer`。
String patchPumpDrawerStatusText(PatchPumpSnapshot snapshot) {
  if (!snapshot.isBound) return '未连接';
  if (snapshot.lifecycleStage == PatchPumpLifecycleStage.paused) {
    return '暂停中';
  }
  if (snapshot.isStopped) return '已结束';
  if (!snapshot.isBleConnected) return '未连接';
  return '运行中';
}

enum PatchPumpDrawerStatusTone { idle, run, pause, stop }

PatchPumpDrawerStatusTone patchPumpDrawerStatusTone(
    PatchPumpSnapshot snapshot) {
  switch (patchPumpDrawerStatusText(snapshot)) {
    case '运行中':
      return PatchPumpDrawerStatusTone.run;
    case '暂停中':
      return PatchPumpDrawerStatusTone.pause;
    case '已结束':
      return PatchPumpDrawerStatusTone.stop;
    default:
      return PatchPumpDrawerStatusTone.idle;
  }
}

/// 对照原型 `#homeTherapyStatRow` 最小高度。
const double patchPumpHomeTherapyStatMinHeight = 108;

String patchPumpDrawerFirmwareText(String? firmware) {
  final value = firmware?.trim() ?? '';
  return value.isEmpty ? '--' : value;
}

bool patchPumpShowsDrawerDeviceExtras(PatchPumpSnapshot snapshot) =>
    snapshot.isBound && snapshot.isBleConnected;

/// 新佩戴始终可点，对照原型 `drawerNewWear` 从不 disabled。
bool patchPumpDrawerNewWearEnabled(PatchPumpSnapshot snapshot) => true;

/// 结束佩戴：未绑定或 07 已停止时禁用；其余状态可点。
bool patchPumpDrawerEndWearEnabled(PatchPumpSnapshot snapshot) {
  if (!snapshot.isBound) return false;
  return snapshot.lifecycleStage != PatchPumpLifecycleStage.stopped;
}

/// 蓝牙已连接，或输注中 / 暂停 / 已停止时，允许展示首页报警胶囊与铃铛红点。
bool patchPumpShowsHomeAlarms(PatchPumpSnapshot snapshot) {
  if (patchPumpBleConnectionSucceeded(snapshot)) return true;
  return snapshot.lifecycleStage == PatchPumpLifecycleStage.infusing ||
      snapshot.lifecycleStage == PatchPumpLifecycleStage.paused ||
      snapshot.lifecycleStage == PatchPumpLifecycleStage.stopped;
}

String patchPumpHomeBolusTypeLabel(PatchPumpBolusMode mode) => switch (mode) {
      PatchPumpBolusMode.square => '方波大剂量',
      PatchPumpBolusMode.dual => '双波大剂量',
      PatchPumpBolusMode.regular => '常规大剂量',
    };

/// 常规大剂量：数据页显示「正在输注」徽章。
bool patchPumpShowsHomeBolusInfusingBadge(
  PatchPumpSnapshot snapshot,
  DateTime now,
) {
  final bolus = snapshot.activeBolus;
  return snapshot.lifecycleStage == PatchPumpLifecycleStage.infusing &&
      snapshot.isBleConnected &&
      bolus != null &&
      bolus.isActiveAt(now) &&
      !bolus.isExtended;
}

/// 方波 / 双波：数据页显示输注进度条。
bool patchPumpShowsHomeBolusRunProgress(
  PatchPumpSnapshot snapshot,
  DateTime now,
) {
  final bolus = snapshot.activeBolus;
  return snapshot.lifecycleStage == PatchPumpLifecycleStage.infusing &&
      snapshot.isBleConnected &&
      bolus != null &&
      bolus.isExtended &&
      bolus.isActiveAt(now);
}

bool patchPumpShowsHomeTempBasalRunProgress(
  PatchPumpSnapshot snapshot,
  DateTime now,
) {
  return snapshot.lifecycleStage == PatchPumpLifecycleStage.infusing &&
      snapshot.isBleConnected &&
      snapshot.isTempBasalActiveAt(now);
}

bool patchPumpHomeBolusStatTappable(
  PatchPumpSnapshot snapshot,
  DateTime now,
) =>
    snapshot.isBolusInfusingAt(now);

bool patchPumpHomeBasalStatTappable(
  PatchPumpSnapshot snapshot,
  DateTime now,
) =>
    patchPumpShowsHomeTempBasalRunProgress(snapshot, now);

PatchPumpAlarmGlyph patchPumpAlarmGlyphForName(String name) {
  return switch (name) {
    'reservoirLow' ||
    'reservoirLowWarning' ||
    'reservoirEmpty' =>
      PatchPumpAlarmGlyph.syringe,
    'lowBatteryWarning' || 'batteryDepleted' => PatchPumpAlarmGlyph.battery,
    _ => PatchPumpAlarmGlyph.warning,
  };
}

String patchPumpAlertTypeLabel(int alertType) =>
    patchPumpAlarmCopyForCode(alertType).title;

/// 弹窗文案以事件码为准，避免 name 缺失或同类告警共用一句。
String patchPumpResolvedAlarmName({required int code, String name = ''}) {
  final fromCode = PatchPumpProtocolConstants.eventName(code);
  if (fromCode != 'unknown') return fromCode;
  return name;
}

class PatchPumpAlarmCopy {
  const PatchPumpAlarmCopy({
    required this.title,
    required this.message,
  });

  final String title;
  final String message;
}

/// 实时弹窗 / 详情 / 07 拦截都走这里，按 0x20 事件码取文案。
PatchPumpAlarmCopy patchPumpAlarmCopyForCode(int code, {String name = ''}) {
  return switch (code) {
    PatchPumpProtocolConstants.eventLowBatteryWarning =>
      const PatchPumpAlarmCopy(
        title: '电量不足',
        message: '剩余电量低于 20%，请尽快准备更换新泵。',
      ),
    PatchPumpProtocolConstants.eventTemperatureHigh => const PatchPumpAlarmCopy(
        title: '温度过高',
        message: '温度高于设定阈值',
      ),
    PatchPumpProtocolConstants.eventTemperatureLow => const PatchPumpAlarmCopy(
        title: '温度过低',
        message: '温度低于设定阈值',
      ),
    PatchPumpProtocolConstants.eventReservoirLowWarning =>
      const PatchPumpAlarmCopy(
        title: '药量不足',
        message: '检测到达低液位或剩余药量低于预设阈值（默认50U）',
      ),
    PatchPumpProtocolConstants.eventBatteryDepleted => const PatchPumpAlarmCopy(
        title: '电量耗尽',
        message: '电池电量不足，失去驱动能力，低于5%',
      ),
    PatchPumpProtocolConstants.eventReservoirEmpty => const PatchPumpAlarmCopy(
        title: '药量耗尽',
        message: '药量为0U',
      ),
    PatchPumpProtocolConstants.eventDeviceChipAbnormal =>
      const PatchPumpAlarmCopy(
        title: '设备异常',
        message: '摆片无反馈',
      ),
    PatchPumpProtocolConstants.eventDriveCumulativeAbnormal =>
      const PatchPumpAlarmCopy(
        title: '管路堵塞',
        message: '驱动次数、累计剂量异常',
      ),
    PatchPumpProtocolConstants.eventDriveDoseOutOfRange =>
      const PatchPumpAlarmCopy(
        title: '管路堵塞',
        message: '驱动误差过大告警，低剂量或大剂量误差超过允许范围',
      ),
    _ => PatchPumpAlarmCopy(
        title: patchPumpAlarmTitle(
          patchPumpResolvedAlarmName(code: code, name: name),
        ),
        message: patchPumpAlarmDetail(
          patchPumpResolvedAlarmName(code: code, name: name),
        ),
      ),
  };
}

String patchPumpBolusTypeLabel(int? bolusType) => switch (bolusType) {
      2 => '方波',
      3 => '双波',
      _ => '常规',
    };

String patchPumpAlarmTitle(String name) => switch (name) {
      'reservoirLow' || 'reservoirLowWarning' => '药量不足',
      'reservoirEmpty' => '药量耗尽',
      'batteryDepleted' => '电量耗尽',
      'lowBatteryWarning' => '电量不足',
      'temperatureHigh' => '温度过高',
      'temperatureLow' => '温度过低',
      'deviceChipAbnormal' => '设备异常',
      'driveCumulativeAbnormal' || 'driveDoseOutOfRange' => '管路堵塞',
      'driveNoFeedback' => '驱动无反馈',
      'driveDoseCountMismatch' => '驱动剂量计数不符',
      'driveDoseError' => '驱动剂量错误',
      'fillCompleted' => '灌药完成',
      'timeSyncCommand' => '时间同步',
      'primeCommand' => '下发充盈',
      'primeExecute' => '执行充盈',
      'insertCommand' => '下发植入',
      'insertExecute' => '执行植入',
      'stopDeviceHistory' => '停止设备',
      'infusionControl' => '输注控制',
      'bolusInfusion' => '大剂量输注',
      'tempBasalInfusion' => '临时基础率输注',
      'regularBolusRateLimit' => '常规大剂量速率限制',
      _ => name,
    };

String patchPumpAlarmDetail(String name) => switch (name) {
      'reservoirLow' || 'reservoirLowWarning' => '检测到达低液位或剩余药量低于预设阈值（默认50U）',
      'reservoirEmpty' => '药量为0U',
      'batteryDepleted' => '电池电量不足，失去驱动能力，低于5%',
      'lowBatteryWarning' => '剩余电量低于 20%，请尽快准备更换新泵。',
      'temperatureHigh' => '温度高于设定阈值',
      'temperatureLow' => '温度低于设定阈值',
      'deviceChipAbnormal' => '摆片无反馈',
      'driveCumulativeAbnormal' => '驱动次数、累计剂量异常',
      'driveDoseOutOfRange' => '驱动误差过大告警，低剂量或大剂量误差超过允许范围',
      'driveNoFeedback' => '泵驱动无反馈，输注可能已中断。请尽快检查设备或更换新泵。',
      'driveDoseCountMismatch' => '泵驱动剂量计数不符，请停止使用并联系售后。',
      'driveDoseError' => '泵驱动剂量错误，请停止使用并联系售后。',
      'fillCompleted' => '泵已完成灌药。',
      'timeSyncCommand' => 'APP 已向泵下发时间同步指令。',
      'primeCommand' => 'APP 已向泵下发充盈指令。',
      'primeExecute' => '泵执行充盈操作。',
      'insertCommand' => 'APP 已向泵下发植入指令。',
      'insertExecute' => '泵执行植入操作。',
      'stopDeviceHistory' => '泵执行停止设备操作。',
      'infusionControl' => 'APP 已向泵下发输注控制指令。',
      'bolusInfusion' => '泵执行大剂量输注操作。',
      'tempBasalInfusion' => '泵执行临时基础率输注操作。',
      'regularBolusRateLimit' => 'APP 已设置常规大剂量速率限制。',
      _ => '暂无报警详情',
    };

/// 首页胶囊优先展示紧急报警。
PatchPumpAlarm? patchPumpPrimaryDisplayAlarm(List<PatchPumpAlarm> alarms) =>
    patchPumpPrimaryAlarm(alarms);

/// 首页设备卡右下角报警胶囊：药量不足 / 药量耗尽 / 电量耗尽 / 设备异常。
({String label, PatchPumpHomeAlarmTone tone})? patchPumpHomeAlarmBadge(
  PatchPumpSnapshot snapshot,
) {
  if (!patchPumpShowsHomeAlarms(snapshot)) return null;
  final alarm = patchPumpPrimaryDisplayAlarm(snapshot.activeAlarms);
  if (alarm == null) return null;
  return (
    label: patchPumpAlarmCopyForCode(alarm.code, name: alarm.name).title,
    tone: alarm.severity == PatchPumpAlarmSeverity.critical
        ? PatchPumpHomeAlarmTone.danger
        : PatchPumpHomeAlarmTone.warn,
  );
}

enum PatchPumpHomeDeviceChipKind { ok, idle, pause, warn, danger, ended }

class PatchPumpHomeDeviceChip {
  const PatchPumpHomeDeviceChip({
    required this.label,
    required this.kind,
  });

  final String label;
  final PatchPumpHomeDeviceChipKind kind;
}

/// 对照原型 `applyAlarmUI` / `setHomeAlarmBadge`。
///
/// 07 紧急报警用「药量耗尽，已停止输注」；其余报警用「已结束 药量不足」；
/// 07 且无报警时隐藏胶囊。输注中只展示报警名，不再提前写成「已结束」。
PatchPumpHomeDeviceChip? patchPumpHomeDeviceChip(PatchPumpSnapshot snapshot) {
  final alarm = patchPumpHomeAlarmBadge(snapshot);
  final stage = snapshot.lifecycleStage;
  final extra = alarm?.label;
  if (stage == PatchPumpLifecycleStage.stopped) {
    if (extra == null) return null;
    if (patchPumpHasReplacementAlarm(snapshot.activeAlarms)) {
      return PatchPumpHomeDeviceChip(
        label: '$extra，已停止输注',
        kind: PatchPumpHomeDeviceChipKind.danger,
      );
    }
    return PatchPumpHomeDeviceChip(
      label: '已结束 $extra',
      kind: PatchPumpHomeDeviceChipKind.danger,
    );
  }
  if (stage == PatchPumpLifecycleStage.inserted) {
    return const PatchPumpHomeDeviceChip(
      label: '未启动输注',
      kind: PatchPumpHomeDeviceChipKind.idle,
    );
  }
  if (alarm != null) {
    return PatchPumpHomeDeviceChip(
      label: alarm.label,
      kind: alarm.tone == PatchPumpHomeAlarmTone.danger
          ? PatchPumpHomeDeviceChipKind.danger
          : PatchPumpHomeDeviceChipKind.warn,
    );
  }
  if (stage == PatchPumpLifecycleStage.paused) {
    return const PatchPumpHomeDeviceChip(
      label: '输注暂停',
      kind: PatchPumpHomeDeviceChipKind.pause,
    );
  }
  return const PatchPumpHomeDeviceChip(
    label: '正常',
    kind: PatchPumpHomeDeviceChipKind.ok,
  );
}

/// 对照原型 `setHomeAlarmBadge(..., clickable)`：已进入 07 的紧急报警可点开停止弹窗。
/// 未进入 07 时只在胶囊上展示报警名。
bool patchPumpHomeDeviceChipClickable(PatchPumpSnapshot snapshot) {
  if (!patchPumpHasReplacementAlarm(snapshot.activeAlarms)) return false;
  return snapshot.lifecycleStage == PatchPumpLifecycleStage.stopped;
}

/// 首页点胶囊 / 状态条是否按 07 换泵弹窗处理。
bool patchPumpShouldOpenStoppedAlert(PatchPumpSnapshot snapshot) =>
    snapshot.lifecycleStage == PatchPumpLifecycleStage.stopped;

/// 对照原型 `#homeStopErrorBanner { display:none !important }`：
/// 数据页不再在蓝牙卡下方展示停止/换泵报警条。
bool patchPumpShowsHomeStopErrorBanner(PatchPumpSnapshot snapshot) => false;

/// 数据页蓝牙卡下方不再展示 0x20 报警详情条，只保留卡片右下角胶囊。
bool patchPumpShowsHomeEventBanner(PatchPumpSnapshot snapshot) => false;

/// 对照原型 `.device-alarm.idle`：未启动输注用橙色底/字，不再用黄色。
({Color foreground, Color background}) patchPumpHomeDeviceChipPalette(
  PatchPumpHomeDeviceChipKind kind,
) {
  switch (kind) {
    case PatchPumpHomeDeviceChipKind.ok:
      return (
        foreground: patchPumpHomeGreen,
        background: patchPumpHomeGreenLight,
      );
    case PatchPumpHomeDeviceChipKind.idle:
    case PatchPumpHomeDeviceChipKind.pause:
    case PatchPumpHomeDeviceChipKind.warn:
      return (
        foreground: patchPumpHomeOrange,
        background: patchPumpHomeOrangeLight,
      );
    case PatchPumpHomeDeviceChipKind.danger:
    case PatchPumpHomeDeviceChipKind.ended:
      return (
        foreground: patchPumpHomeRed,
        background: patchPumpHomeRedLight,
      );
  }
}

/// 蓝牙卡左右内边距：375 用 14，窄到 320 收到 8，给药量/电量留在一行。
double patchPumpHomeDeviceCardHPadding(double width) {
  const wide = 375.0;
  const narrow = 320.0;
  const maxPad = 14.0;
  const minPad = 8.0;
  if (width >= wide) return maxPad;
  if (width <= narrow) return minPad;
  return minPad + (width - narrow) * (maxPad - minPad) / (wide - narrow);
}

/// 原型 bound 设备卡暂不进入详情；数据页跳转方法先关掉、不要删。
const bool patchPumpHomeOpensDeviceDetail = false;

bool patchPumpHomeShowsDeviceDetailChevron(bool isBound) =>
    isBound && patchPumpHomeOpensDeviceDetail;

VoidCallback? patchPumpHomeDeviceHeaderOnTap({
  required bool isBound,
  required VoidCallback openDetail,
  required VoidCallback openBind,
}) {
  if (!isBound) return openBind;
  if (!patchPumpHomeOpensDeviceDetail) return null;
  return openDetail;
}

bool patchPumpBasalProfilesEquivalent(
  PatchPumpBasalProfile left,
  PatchPumpBasalProfile right,
) {
  if (left.segments.length != right.segments.length) return false;
  for (var i = 0; i < left.segments.length; i++) {
    final a = left.segments[i];
    final b = right.segments[i];
    if (a.startSecond != b.startSecond ||
        a.endSecond != b.endSecond ||
        a.rateX100 != b.rateX100) {
      return false;
    }
  }
  return true;
}

bool patchPumpShowsBasalTemplateInfusing({
  required PatchPumpSnapshot snapshot,
  required PatchPumpBasalProfile templateProfile,
  int? templateIndex,
  int? infusingIndex,
}) {
  if (!snapshot.isBleConnected) return false;
  if (snapshot.lifecycleStage != PatchPumpLifecycleStage.infusing) {
    return false;
  }
  if (templateIndex != null && infusingIndex != null) {
    return templateIndex == infusingIndex;
  }
  final applied = snapshot.appliedBasalProfile;
  if (applied == null || applied.segments.isEmpty) return false;
  return patchPumpBasalProfilesEquivalent(applied, templateProfile);
}

bool patchPumpHasMultipleNearbyPumps(int nearbyCount) => nearbyCount > 1;

String patchPumpMultiplePumpsFoundMessage({String name = 'HesiPod 100'}) =>
    '发现多台$name型号胰岛素泵，请移开其他泵并重试';

/// 对照原型 `syncHomeBleDisconnectMask`：04/05/06 且会话未就绪时全屏遮罩。
/// 重连中（connecting/connected）仍展示「正在连接泵」，避免一启动连接就闪没。
bool patchPumpShowsHomeBleMask(PatchPumpSnapshot snapshot) {
  if (!snapshot.isBound) return false;
  if (snapshot.connectionState == PatchPumpConnectionState.ready) return false;
  switch (snapshot.lifecycleStage) {
    case PatchPumpLifecycleStage.inserted:
    case PatchPumpLifecycleStage.infusing:
    case PatchPumpLifecycleStage.paused:
      return true;
    default:
      return false;
  }
}

/// 对照原型 `#homeBleDisconnectMask`：半透明遮罩 + `ble-disconnect.png` 卡片。
class PatchPumpHomeBleDisconnectMask extends StatelessWidget {
  const PatchPumpHomeBleDisconnectMask({super.key});

  static const semanticLabel = '正在连接泵。手机与泵之间的蓝牙已断开，请确保两者在合适的距离（5米以内）';

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color.fromRGBO(10, 15, 30, 0.45),
      child: Center(
        child: Container(
          width: 315.w,
          margin: EdgeInsets.symmetric(horizontal: 30.w),
          padding: EdgeInsets.fromLTRB(18.w, 22.w, 18.w, 18.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20.w),
          ),
          child: Image.asset(
            ImageConfig.patchPumpBleDisconnect,
            fit: BoxFit.contain,
            semanticLabel: semanticLabel,
          ),
        ),
      ),
    );
  }
}

class PatchPumpStoppedAlertCopy {
  const PatchPumpStoppedAlertCopy({
    required this.title,
    required this.message,
  });

  final String title;
  final String message;
}

bool _alarmMatches(PatchPumpAlarm alarm, int code, String name) =>
    alarm.code == code || alarm.name == name;

/// V1.4 中 0x8000 段为导致泵停止/失效、需要换泵处理的错误。
bool patchPumpHasReplacementAlarm(List<PatchPumpAlarm> alarms) =>
    alarms.any((alarm) => (alarm.code & 0x8000) != 0);

/// 首页换泵报警条 / 弹窗：电量耗尽 → 药量耗尽 → 设备失效 → 其他异常。
///
/// 文案按产品原型收口，不直接复用协议详情文案；协议详情仍用于报警列表。
PatchPumpStoppedAlertCopy patchPumpStoppedAlertCopy(
  List<PatchPumpAlarm> alarms,
) {
  bool has(int code, String name) =>
      alarms.any((alarm) => _alarmMatches(alarm, code, name));

  if (has(
    PatchPumpProtocolConstants.eventBatteryDepleted,
    'batteryDepleted',
  )) {
    return const PatchPumpStoppedAlertCopy(
      title: '电量耗尽',
      message: '电量耗尽，请摘除或更换新泵',
    );
  }
  if (has(
    PatchPumpProtocolConstants.eventReservoirEmpty,
    'reservoirEmpty',
  )) {
    return const PatchPumpStoppedAlertCopy(
      title: '药量耗尽',
      message: '药量已耗尽，请摘除或更换新泵',
    );
  }
  if (has(
    PatchPumpProtocolConstants.eventDeviceChipAbnormal,
    'deviceChipAbnormal',
  )) {
    return const PatchPumpStoppedAlertCopy(
      title: '设备异常',
      message: '泵已失效，请摘除或更换新泵',
    );
  }
  return const PatchPumpStoppedAlertCopy(
    title: '设备异常',
    message: '泵设备异常，请摘除或更换新泵',
  );
}

void showPatchPumpAlarmDetail(
  BuildContext context,
  String name, {
  int? code,
}) {
  final copy = code != null
      ? patchPumpAlarmCopyForCode(code, name: name)
      : PatchPumpAlarmCopy(
          title: patchPumpAlarmTitle(name),
          message: patchPumpAlarmDetail(name),
        );
  showPatchPumpMessage(
    context,
    title: copy.title,
    message: copy.message,
  );
}

double currentPatchPumpRate(PatchPumpBasalProfile profile) {
  if (profile.segments.isEmpty) return 0;
  final second = DateTime.now().hour * 3600 + DateTime.now().minute * 60;
  for (final segment in profile.segments) {
    if (second >= segment.startSecond && second < segment.endSecond) {
      return segment.unitsPerHour;
    }
  }
  return profile.segments.last.unitsPerHour;
}

/// 首页展示用基础率方案：临时基础率生效时用临时 profile，否则用标准。
PatchPumpBasalProfile? patchPumpDisplayBasalProfile(
    PatchPumpSnapshot snapshot) {
  // 设计方案仅要求 04/05/06 阶段读取并展示泵当前执行的基础率。
  // 01/02/03 尚处于初始化、灌药、充盈或植入流程，即使连接时读到了
  // 泵端默认 profile，也不能把它当作已配置基础率展示在首页。
  final canShowForStage = switch (snapshot.lifecycleStage) {
    PatchPumpLifecycleStage.inserted ||
    PatchPumpLifecycleStage.infusing ||
    PatchPumpLifecycleStage.paused ||
    PatchPumpLifecycleStage.stopped =>
      true,
    _ => false,
  };
  if (!canShowForStage) return null;

  final now = DateTime.now();
  final temp = snapshot.activeTempBasal;
  if (temp != null &&
      temp.isActiveAt(now) &&
      temp.appliedProfile.segments.isNotEmpty) {
    return temp.appliedProfile;
  }
  final applied = snapshot.appliedBasalProfile;
  if (applied != null && applied.segments.isNotEmpty) return applied;
  final preset = snapshot.basalPreset;
  if (preset != null && preset.segments.isNotEmpty) return preset;
  return null;
}

double? patchPumpDisplayBasalRate(PatchPumpSnapshot snapshot) {
  final profile = patchPumpDisplayBasalProfile(snapshot);
  if (profile == null) return null;
  return currentPatchPumpRate(profile);
}

String patchPumpOperationTitle(PatchPumpOperationCode code) {
  switch (code) {
    case PatchPumpOperationCode.success:
      return '操作完成';
    case PatchPumpOperationCode.protocolGap:
      return '功能暂不可用';
    case PatchPumpOperationCode.notConnected:
      return '设备未连接';
    case PatchPumpOperationCode.confirmationRequired:
      return '需要确认';
    case PatchPumpOperationCode.invalidInput:
      return '参数不合法';
    case PatchPumpOperationCode.invalidState:
      return '当前状态不允许';
    case PatchPumpOperationCode.missingConfiguration:
      return '缺少设备配置';
    case PatchPumpOperationCode.timeout:
      return '设备响应超时';
    case PatchPumpOperationCode.deviceRejected:
      return '设备拒绝操作';
    case PatchPumpOperationCode.transportError:
      return '蓝牙通信失败';
  }
}

void showPatchPumpMessage(
  BuildContext context, {
  required String title,
  required String message,
  VoidCallback? onClose,
}) {
  Get.dialog(
    AlertDialog(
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
              onTap: () {
                Get.back();
                onClose?.call();
              },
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
    ),
    barrierDismissible: false,
  );
}

void showPatchPumpResult(
  BuildContext context,
  PatchPumpOperationResult<dynamic> result,
) {
  showPatchPumpMessage(
    context,
    title: patchPumpOperationTitle(result.code),
    message: result.message.isEmpty ? '操作未完成' : result.message,
  );
}

Future<bool> confirmPatchPumpAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = '确认',
  bool danger = false,
}) async {
  var confirmed = false;
  await Get.dialog(
    AlertSingleBtnDialog(
      content: message,
      contentTextStyle: TextStyle(
        color: COLOR_333333,
        fontSize: CommonTextStyles.TEXT_SIZE_14,
      ),
      title: title,
      titleTextStyle: TextStyle(
        color: COLOR_333333,
        fontSize: CommonTextStyles.TEXT_SIZE_16,
        fontWeight: FontWeight.bold,
      ),
      ok: confirmLabel,
      okTextStyle: TextStyle(
        color: danger ? COLOR_E93C3C : COLOR_PRIMARY,
        fontSize: CommonTextStyles.TEXT_SIZE_15,
        fontWeight: FontWeight.w600,
      ),
      onOkTap: () => confirmed = true,
      cancel: '取消',
      cancelTextStyle: TextStyle(
        fontSize: CommonTextStyles.TEXT_SIZE_15,
        color: COLOR_999999,
        fontWeight: FontWeight.w600,
      ),
    ),
    barrierDismissible: false,
  );
  return confirmed;
}

Future<String?> showPatchPumpTextInput(
  BuildContext context, {
  required String title,
  required String message,
  String hint = '',
  String initial = '',
  int maxLength = 12,
}) async {
  String? result;
  await Get.dialog<void>(
    _PatchPumpTextInputDialog(
      title: title,
      message: message,
      hint: hint,
      initial: initial,
      maxLength: maxLength,
      onConfirm: (value) => result = value,
    ),
    barrierDismissible: false,
  );
  final name = result?.trim() ?? '';
  if (name.isEmpty) return null;
  return name;
}

class _PatchPumpTextInputDialog extends StatefulWidget {
  const _PatchPumpTextInputDialog({
    required this.title,
    required this.message,
    required this.hint,
    required this.initial,
    required this.maxLength,
    required this.onConfirm,
  });

  final String title;
  final String message;
  final String hint;
  final String initial;
  final int maxLength;
  final ValueChanged<String> onConfirm;

  @override
  State<_PatchPumpTextInputDialog> createState() =>
      _PatchPumpTextInputDialogState();
}

class _PatchPumpTextInputDialogState extends State<_PatchPumpTextInputDialog> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial);
    _focusNode = FocusNode();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    _focusNode.unfocus();
    widget.onConfirm(_controller.text);
  }

  void _cancel() {
    _focusNode.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return AlertSingleBtnDialog(
      title: widget.title,
      titleTextStyle: TextStyle(
        color: COLOR_333333,
        fontSize: CommonTextStyles.TEXT_SIZE_16,
        fontWeight: FontWeight.bold,
      ),
      contentWidget: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: COLOR_333333,
              fontSize: CommonTextStyles.TEXT_SIZE_14,
            ),
          ),
          SizedBox(height: 12.w),
          TextField(
            controller: _controller,
            focusNode: _focusNode,
            autofocus: true,
            maxLength: widget.maxLength,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: widget.hint,
              counterText: '',
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12.w,
                vertical: 10.w,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.w),
                borderSide: const BorderSide(color: COLOR_CDCDCD),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.w),
                borderSide: const BorderSide(color: COLOR_CDCDCD),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.w),
                borderSide: const BorderSide(color: COLOR_PRIMARY),
              ),
            ),
          ),
        ],
      ),
      ok: '确定',
      okTextStyle: TextStyle(
        color: COLOR_PRIMARY,
        fontSize: CommonTextStyles.TEXT_SIZE_15,
        fontWeight: FontWeight.w600,
      ),
      cancel: '取消',
      cancelTextStyle: TextStyle(
        fontSize: CommonTextStyles.TEXT_SIZE_15,
        color: COLOR_999999,
        fontWeight: FontWeight.w600,
      ),
      onOkTap: _submit,
      onCancelTap: _cancel,
    );
  }
}

class PatchPumpCard extends StatelessWidget {
  const PatchPumpCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(top: 8.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.w),
        boxShadow: patchPumpHomeCardShadows(),
      ),
      child: child,
    );
  }
}

class PatchPumpInfoRow extends StatelessWidget {
  const PatchPumpInfoRow(
      {super.key, required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 11.w),
      child: Row(children: [
        Text(label,
            style: TextStyle(fontSize: 13.5.w, color: patchPumpHomeTextSub)),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 13.5.w,
              color: valueColor ?? patchPumpHomeTextMain,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ]),
    );
  }
}

class PatchPumpSettingsRow extends StatelessWidget {
  const PatchPumpSettingsRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 10.w),
        child: Row(children: [
          Icon(icon, color: COLOR_PRIMARY, size: 19.w),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              title,
              style: TextStyle(fontSize: 14.sp, color: COLOR_333333),
            ),
          ),
          Text(value, style: TextStyle(fontSize: 12.sp, color: COLOR_999999)),
          if (onTap != null)
            Icon(Icons.chevron_right, size: 18.w, color: COLOR_999999),
        ]),
      ),
    );
  }
}

/// 对照原型 `.card`：灰底页上的白卡片（16 圆角 + home shadow）。
class PatchPumpHomeStyleCard extends StatelessWidget {
  const PatchPumpHomeStyleCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: margin ?? EdgeInsets.only(bottom: 14.w),
      padding: padding ?? EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.w),
        boxShadow: patchPumpHomeCardShadows(),
      ),
      child: child,
    );
  }
}

/// 对照原型 `.info-list .irow`。
class PatchPumpHomeInfoRow extends StatelessWidget {
  const PatchPumpHomeInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.showDivider = true,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 11.w),
      decoration: showDivider
          ? const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: patchPumpHomeBorder, width: 1),
              ),
            )
          : null,
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_13,
              color: patchPumpHomeTextSub,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_13,
                fontWeight: FontWeight.w600,
                color: valueColor ?? patchPumpHomeTextMain,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 对照原型 `.settings-row`（无左侧 icon）。
class PatchPumpHomeSettingsRow extends StatelessWidget {
  const PatchPumpHomeSettingsRow({
    super.key,
    required this.title,
    this.value = '',
    this.onTap,
    this.showDivider = true,
  });

  final String title;
  final String value;
  final VoidCallback? onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.w),
          decoration: showDivider
              ? const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: patchPumpHomeBorder, width: 1),
                  ),
                )
              : null,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_14,
                    color: patchPumpHomeTextMain,
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (value.isNotEmpty)
                    Text(
                      value,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_13,
                        color: patchPumpHomeTextSub,
                      ),
                    ),
                  if (onTap != null) ...[
                    SizedBox(width: 4.w),
                    Icon(
                      Icons.chevron_right,
                      size: 16.w,
                      color: patchPumpHomeTextSub,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 对照原型设备状态 chip（与首页 `_StageChip` 语义一致）。
class PatchPumpHomeStageChip extends StatelessWidget {
  const PatchPumpHomeStageChip({
    super.key,
    required this.stage,
  });

  final PatchPumpLifecycleStage stage;

  @override
  Widget build(BuildContext context) {
    final warning = stage == PatchPumpLifecycleStage.paused;
    final danger = stage == PatchPumpLifecycleStage.stopped ||
        stage == PatchPumpLifecycleStage.reconciliationRequired;
    final background = danger
        ? patchPumpHomeRedLight
        : warning
            ? patchPumpHomeOrangeLight
            : patchPumpHomePrimaryLight;
    final foreground = danger
        ? patchPumpHomeRed
        : warning
            ? patchPumpHomeOrange
            : patchPumpHomeTextSub;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.w),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8.w),
      ),
      child: Text(
        patchPumpHomeStatusLabel(stage),
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_11,
          fontWeight: FontWeight.w500,
          color: foreground,
        ),
      ),
    );
  }
}

enum PatchPumpHomeAlarmTone { warn, danger }

class PatchPumpHomeEventBanner {
  const PatchPumpHomeEventBanner({
    required this.code,
    required this.title,
    required this.message,
    required this.tone,
  });

  final int code;
  final String title;
  final String message;
  final PatchPumpHomeAlarmTone tone;
}

bool patchPumpBleConnectionSucceeded(PatchPumpSnapshot snapshot) =>
    snapshot.connectionState == PatchPumpConnectionState.connected ||
    snapshot.connectionState == PatchPumpConnectionState.ready;

/// 最近一条 0x20 事件条。数据页蓝牙卡下方不再展示。
List<PatchPumpHomeEventBanner> patchPumpHomeEventBanners(
  PatchPumpSnapshot snapshot,
) {
  if (!patchPumpShowsHomeEventBanner(snapshot)) return const [];
  if (!patchPumpBleConnectionSucceeded(snapshot)) return const [];
  final latest = patchPumpLatestActiveAlarm(snapshot.activeAlarms);
  if (latest == null) return const [];
  return [_homeEventBannerFromAlarm(latest)];
}

/// 活动告警中发生时间最晚的一条；时间相同则取列表中更靠后的上报。
PatchPumpAlarm? patchPumpLatestActiveAlarm(List<PatchPumpAlarm> alarms) {
  if (alarms.isEmpty) return null;
  var latest = alarms.first;
  for (final alarm in alarms.skip(1)) {
    if (!alarm.occurredAt.isBefore(latest.occurredAt)) {
      latest = alarm;
    }
  }
  return latest;
}

PatchPumpHomeEventBanner _homeEventBannerFromAlarm(PatchPumpAlarm alarm) {
  final copy = patchPumpAlarmCopyForCode(alarm.code, name: alarm.name);
  return PatchPumpHomeEventBanner(
    code: alarm.code,
    title: copy.title,
    message: copy.message,
    tone: alarm.severity == PatchPumpAlarmSeverity.critical
        ? PatchPumpHomeAlarmTone.danger
        : PatchPumpHomeAlarmTone.warn,
  );
}

/// 对照原型 `.device-row .device-alarm`：胶囊报警，不撑高上方状态 chip。
class PatchPumpHomeDeviceAlarm extends StatelessWidget {
  const PatchPumpHomeDeviceAlarm({
    super.key,
    required this.label,
    this.tone = PatchPumpHomeAlarmTone.danger,
    this.glyph = PatchPumpAlarmGlyph.bell,
  });

  final String label;
  final PatchPumpHomeAlarmTone tone;
  final PatchPumpAlarmGlyph glyph;

  static Widget? fromSnapshot(PatchPumpSnapshot snapshot) {
    final badge = patchPumpHomeAlarmBadge(snapshot);
    if (badge == null) return null;
    return PatchPumpHomeDeviceAlarm(
      label: badge.label,
      tone: badge.tone,
      glyph: PatchPumpAlarmGlyph.bell,
    );
  }

  @override
  Widget build(BuildContext context) {
    final danger = tone == PatchPumpHomeAlarmTone.danger;
    final color = danger ? patchPumpHomeRed : patchPumpHomeOrange;
    final background =
        danger ? patchPumpHomeRedLight : patchPumpHomeOrangeLight;
    return Container(
      padding: EdgeInsets.fromLTRB(6.w, 2.w, 8.w, 2.w),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PatchPumpAlarmGlyphIcon(
            glyph: glyph,
            color: color,
            size: 11.w,
          ),
          SizedBox(width: 3.w),
          Text(
            label,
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
  }
}

class PatchPumpPageMessage extends StatelessWidget {
  const PatchPumpPageMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(30.w),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 42.w, color: COLOR_E93C3C),
          SizedBox(height: 12.w),
          Text(
            title,
            style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600),
          ),
          SizedBox(height: 8.w),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.sp, color: COLOR_999999),
          ),
          if (action != null) action!,
        ]),
      ),
    );
  }
}

class PatchPumpChecklist extends StatelessWidget {
  const PatchPumpChecklist({super.key, required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: 10.w),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 22.w,
                  height: 22.w,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: COLOR_PRIMARY.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: COLOR_PRIMARY,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    items[i],
                    style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_14,
                      height: 1.5,
                      color: COLOR_666666,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class PatchPumpProgressView extends StatelessWidget {
  const PatchPumpProgressView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, size: 58.w, color: COLOR_PRIMARY),
        SizedBox(height: 16.w),
        Text(
          title,
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_18,
            fontWeight: FontWeight.w500,
            color: Colors.black,
          ),
        ),
        SizedBox(height: 8.w),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_14,
            height: 1.55,
            color: COLOR_666666,
          ),
        ),
        SizedBox(height: 24.w),
        const CircularProgressIndicator(color: COLOR_PRIMARY),
      ],
    );
  }
}

class PatchPumpDoneView extends StatelessWidget {
  const PatchPumpDoneView({
    super.key,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(Icons.check_circle_outline, size: 58.w, color: COLOR_00AE67),
        SizedBox(height: 16.w),
        Text(
          title,
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_18,
            fontWeight: FontWeight.w500,
            color: Colors.black,
          ),
        ),
        SizedBox(height: 8.w),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_14,
            height: 1.55,
            color: COLOR_666666,
          ),
        ),
        SizedBox(height: 24.w),
        PatchPumpMainButton(label: actionLabel, onPressed: onAction),
      ],
    );
  }
}

/// 底栏固定、键盘覆盖底栏时，列表只需再让出键盘多出来的那一段。
double patchPumpFormKeyboardOverlap({
  required double keyboardInset,
  required double footerHeight,
}) {
  return (keyboardInset - footerHeight).clamp(0.0, double.infinity);
}

void scrollPatchPumpFieldAboveKeyboard({
  required BuildContext pageContext,
  required GlobalKey fieldKey,
  required ScrollController controller,
  double extra = 24,
}) {
  if (Get.isDialogOpen == true) return;
  if (!controller.hasClients) return;
  final fieldContext = fieldKey.currentContext;
  if (fieldContext == null) return;
  final renderObject = fieldContext.findRenderObject();
  if (renderObject is! RenderBox || !renderObject.hasSize) return;

  final keyboard = MediaQuery.viewInsetsOf(pageContext).bottom;
  if (keyboard <= 0) return;

  final fieldBottom =
      renderObject.localToGlobal(Offset(0, renderObject.size.height)).dy;
  final visibleBottom =
      MediaQuery.sizeOf(pageContext).height - keyboard - extra;
  final overlap = fieldBottom - visibleBottom;
  if (overlap <= 1) return;

  final target = (controller.offset + overlap).clamp(
    0.0,
    controller.position.maxScrollExtent,
  );
  if ((target - controller.offset).abs() < 1) return;
  controller.jumpTo(target);
}

void showPatchPumpTherapyGate(
  BuildContext context, {
  required String reason,
}) {
  showPatchPumpMessage(
    context,
    title: '只能预设模版，不能下发',
    message: reason,
  );
}

class PatchPumpTherapyRestrictBanner extends StatelessWidget {
  const PatchPumpTherapyRestrictBanner({super.key, required this.reason});

  final String reason;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: 12.w),
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.w),
      decoration: BoxDecoration(
        color: patchPumpHomeRedLight,
        borderRadius: BorderRadius.circular(16.w),
      ),
      child: Text(
        reason,
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_13,
          fontWeight: FontWeight.w600,
          color: patchPumpHomeRed,
        ),
      ),
    );
  }
}

class PatchPumpTherapyFooter extends StatelessWidget {
  const PatchPumpTherapyFooter({
    super.key,
    required this.canSend,
    required this.onSave,
    required this.saveLabel,
    required this.onDispatch,
    required this.dispatchLabel,
    this.dispatchBusy = false,
    this.onDelete,
    this.deleteLabel = '删除',
    this.showDisconnectedHint = true,
  });

  final bool canSend;
  final VoidCallback onSave;
  final String saveLabel;
  final VoidCallback onDispatch;
  final String dispatchLabel;
  final bool dispatchBusy;
  final VoidCallback? onDelete;
  final String deleteLabel;
  final bool showDisconnectedHint;

  @override
  Widget build(BuildContext context) {
    final hasDelete = onDelete != null;
    final controls = Row(children: [
      if (onDelete != null) ...[
        Expanded(
            flex: 8,
            child: PatchPumpOutlineButton(
                label: deleteLabel,
                onPressed: dispatchBusy ? null : onDelete,
                foregroundColor: patchPumpHomeRed,
                borderColor: patchPumpHomeRedLight)),
        SizedBox(width: 10.w),
      ],
      Expanded(
          flex: hasDelete && canSend ? 8 : 1,
          child: PatchPumpOutlineButton(
              label: saveLabel,
              onPressed: dispatchBusy ? null : onSave,
              foregroundColor: const Color(0xFF333333))),
      if (canSend) ...[
        SizedBox(width: 10.w),
        Expanded(
            flex: hasDelete ? 13 : 1,
            child: PatchPumpMainButton(
                label: dispatchLabel,
                onPressed: onDispatch,
                busy: dispatchBusy)),
      ],
    ]);
    if (canSend || !showDisconnectedHint) return controls;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      controls,
      SizedBox(height: 8.w),
      Text('* 未连接泵，仅支持编辑模板',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 12.w,
              color: patchPumpHomeRed,
              fontWeight: FontWeight.w600)),
    ]);
  }
}
