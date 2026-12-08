import 'dart:async';

import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_safety_feature_store.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_proto_icons.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 对照原型 `safety-code`：查看泵安全码，并开关大剂量校验。
class PatchPumpSafetyCodePage extends StatefulWidget {
  const PatchPumpSafetyCodePage({super.key});

  @override
  State<PatchPumpSafetyCodePage> createState() => _PatchPumpSafetyCodePageState();
}

class _PatchPumpSafetyCodePageState extends State<PatchPumpSafetyCodePage> {
  var _visible = false;
  var _bolusPinEnabled = false;

  @override
  void initState() {
    super.initState();
    unawaited(_restore());
  }

  Future<void> _restore() async {
    final enabled = await PatchPumpSafetyFeatureStore.isBolusPinEnabled();
    if (!mounted) return;
    setState(() => _bolusPinEnabled = enabled);
  }

  Future<void> _setBolusPinEnabled(bool enabled) async {
    setState(() => _bolusPinEnabled = enabled);
    await PatchPumpSafetyFeatureStore.setBolusPinEnabled(enabled);
  }

  @override
  Widget build(BuildContext context) {
    final code = PatchPumpSafetyFeatureStore.safetyCode();
    final chars = _visible ? code.split('') : const ['*', '*', '*', '*'];
    return PatchPumpScaffold(
      title: '安全码',
      pageBackgroundColor: patchPumpHomeBg,
      navBackgroundColor: patchPumpHomeBg,
      body: ListView(
        padding: EdgeInsets.fromLTRB(16.w, 12.w, 16.w, 24.w),
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(16.w, 14.w, 16.w, 16.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.w),
              boxShadow: patchPumpHomeCardShadows(),
            ),
            child: Column(
              children: [
                Text(
                  '泵安全码',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_13,
                    color: patchPumpHomeTextSub,
                    height: 1.45,
                  ),
                ),
                SizedBox(height: 6.w),
                // 对照原型 `.safety-code-fval`：字号 36、padding 6/4/2，
                // 眼睛绝对定位在右侧并相对整块（含 padding）垂直居中。
                Stack(
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(4.w, 6.w, 4.w, 2.w),
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < chars.length; i++) ...[
                              if (i > 0) SizedBox(width: 32.w),
                              Text(
                                chars[i],
                                style: TextStyle(
                                  fontSize: 36.w,
                                  fontWeight: FontWeight.w700,
                                  height: 1.2,
                                  color: patchPumpHomeTextMain,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: Tooltip(
                          message: _visible ? '隐藏安全码' : '显示安全码',
                          child: GestureDetector(
                            onTap: () =>
                                setState(() => _visible = !_visible),
                            behavior: HitTestBehavior.opaque,
                            child: SizedBox(
                              width: 24.w,
                              height: 24.w,
                              child: Center(
                                child: PatchPumpEyeIcon(
                                  color: patchPumpHomeTextSub,
                                  visible: _visible,
                                  size: 22.w,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: 14.w),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.w),
              boxShadow: patchPumpHomeCardShadows(),
            ),
            child: InkWell(
              onTap: () => unawaited(_setBolusPinEnabled(!_bolusPinEnabled)),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.w),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '大剂量输注校验安全码',
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.45,
                          color: patchPumpHomeTextMain,
                        ),
                      ),
                    ),
                    _SafetyCodeSwitch(
                      value: _bolusPinEnabled,
                      onChanged: (value) => unawaited(_setBolusPinEnabled(value)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SafetyCodeSwitch extends StatelessWidget {
  const _SafetyCodeSwitch({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 44.w,
        height: 26.w,
        padding: EdgeInsets.all(2.w),
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          color: value ? patchPumpHomePrimary : patchPumpHomeBorder,
          borderRadius: BorderRadius.circular(14.w),
        ),
        child: Container(
          width: 22.w,
          height: 22.w,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 3,
                offset: const Offset(0, 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 大剂量确认后：开关打开则校验 4 位安全码，关闭则直接通过。
Future<bool> confirmPatchPumpSafetyCodeIfNeeded(BuildContext context) async {
  if (!await PatchPumpSafetyFeatureStore.isBolusPinEnabled()) return true;
  if (!context.mounted) return false;
  return confirmPatchPumpSafetyCode(context);
}

/// 对照原型 `bolus-pin`：输入 4 位安全码，正确后继续下发。
Future<bool> confirmPatchPumpSafetyCode(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _PatchPumpSafetyCodePinDialog(),
  );
  return result == true;
}

class _PatchPumpSafetyCodePinDialog extends StatefulWidget {
  const _PatchPumpSafetyCodePinDialog();

  @override
  State<_PatchPumpSafetyCodePinDialog> createState() =>
      _PatchPumpSafetyCodePinDialogState();
}

class _PatchPumpSafetyCodePinDialogState
    extends State<_PatchPumpSafetyCodePinDialog> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  var _busy = false;
  var _error = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String raw) {
    if (_busy) return;
    final cleaned = raw.replaceAll(RegExp(r'\D'), '');
    final pin = cleaned.length <= 4 ? cleaned : cleaned.substring(0, 4);
    if (pin != raw) {
      _controller.value = TextEditingValue(
        text: pin,
        selection: TextSelection.collapsed(offset: pin.length),
      );
    }
    setState(() => _error = false);
    if (pin.length < 4) return;
    _busy = true;
    final expected = PatchPumpSafetyFeatureStore.safetyCode();
    if (pin == expected) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _error = true);
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _controller.clear();
      _busy = false;
      setState(() => _error = false);
      _focus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final pin = _controller.text.replaceAll(RegExp(r'\D'), '');
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.w)),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20.w, 22.w, 20.w, 18.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '请输入安全码',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    fontWeight: FontWeight.w700,
                    color: patchPumpHomeTextMain,
                  ),
                ),
                SizedBox(width: 4.w),
                Tooltip(
                  message: '请到首页左上角菜单中查看「安全码」',
                  triggerMode: TooltipTriggerMode.tap,
                  child: Semantics(
                    button: true,
                    label: '查看安全码位置',
                    child: Container(
                      width: 14.w,
                      height: 14.w,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: patchPumpHomeTextMain,
                          width: 1.w,
                        ),
                      ),
                      child: Text(
                        '?',
                        style: TextStyle(
                          fontSize: 8.w,
                          fontWeight: FontWeight.w700,
                          height: 1,
                          color: patchPumpHomeTextMain,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 8.w),
            Stack(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 4; i++) ...[
                      if (i > 0) SizedBox(width: 12.w),
                      _PinBox(filled: i < pin.length, digit: i < pin.length ? pin[i] : ''),
                    ],
                  ],
                ),
                Positioned.fill(
                  child: Opacity(
                    opacity: 0,
                    child: TextField(
                      controller: _controller,
                      focusNode: _focus,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: _onChanged,
                      decoration: const InputDecoration(
                        counterText: '',
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_error)
              Padding(
                padding: EdgeInsets.only(top: 4.w, bottom: 6.w),
                child: Text(
                  '安全码错误，请重试',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_12,
                    color: patchPumpHomeRed,
                  ),
                ),
              )
            else
              SizedBox(height: 10.w),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                style: PatchPumpButtonStyles.mainButtonNegativeStyle.copyWith(
                  minimumSize: WidgetStateProperty.all(Size(double.infinity, 42.w)),
                ),
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(
                  '取消',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_15,
                    color: patchPumpHomeTextMain,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PinBox extends StatelessWidget {
  const _PinBox({required this.filled, required this.digit});

  final bool filled;
  final String digit;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44.w,
      height: 44.w,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? patchPumpHomePrimaryLight : const Color(0xFFF5F6FA),
        borderRadius: BorderRadius.circular(8.w),
        border: Border.all(
          width: 2.w,
          color: filled ? patchPumpHomePrimary : const Color(0xFFC5C9D2),
        ),
      ),
      child: Text(
        digit,
        style: TextStyle(
          fontSize: 22.w,
          fontWeight: FontWeight.w700,
          color: filled ? const Color(0xFF1E63D6) : patchPumpHomeTextMain,
        ),
      ),
    );
  }
}
