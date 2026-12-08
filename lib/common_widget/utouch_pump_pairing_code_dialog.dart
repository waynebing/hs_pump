import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// 联影泵「输入配对码」弹窗，样式对齐 [BindUtouchPumpDialog] 的配对码区。
class UtouchPumpPairingCodeDialog extends StatefulWidget {
  const UtouchPumpPairingCodeDialog({super.key});

  static bool _isShowing = false;

  /// 弹出并返回配对码；取消或关闭返回 `null`。
  static Future<int?> show() async {
    if (_isShowing) {
      return null;
    }
    final BuildContext? ctx = Get.overlayContext ?? Get.context;
    if (ctx == null) {
      return null;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    _isShowing = true;
    try {
      final int? result = await showDialog<int>(
        context: ctx,
        barrierDismissible: false,
        useRootNavigator: true,
        builder: (BuildContext context) => const UtouchPumpPairingCodeDialog(),
      );
      // 等键盘与路由动画结束后再继续，避免 InheritedWidget dependents 断言失败。
      await Future<void>.delayed(const Duration(milliseconds: 120));
      return result;
    } finally {
      _isShowing = false;
    }
  }

  /// 超时/失败时从外部关闭弹窗（返回 `null`）。
  static void dismissIfShowing() {
    if (!_isShowing) return;
    final BuildContext? ctx = Get.overlayContext ?? Get.context;
    if (ctx == null) return;
    final NavigatorState nav = Navigator.of(ctx, rootNavigator: true);
    if (nav.canPop()) {
      nav.pop(null);
    }
  }

  static bool get isShowing => _isShowing;

  @override
  State<UtouchPumpPairingCodeDialog> createState() =>
      _UtouchPumpPairingCodeDialogState();
}

class _UtouchPumpPairingCodeDialogState
    extends State<UtouchPumpPairingCodeDialog> {
  final TextEditingController _codeController = TextEditingController();
  final FocusNode _codeFocusNode = FocusNode();
  bool _submitting = false;

  @override
  void dispose() {
    _codeFocusNode.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _close([int? result]) async {
    if (_submitting) return;
    _submitting = true;
    _codeFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
    // 先收起键盘再 pop，避免 MediaQuery.viewInsets 与路由同时卸载触发断言。
    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop(result);
  }

  Future<void> _onConfirm() async {
    final int? code = int.tryParse(_codeController.text.trim());
    if (code == null || code <= 0 || code > 999999) {
      ToastUtil.showToast('请输入正确的配对码');
      return;
    }
    await _close(code);
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Container(
            width: 311.w,
            decoration: ShapeDecoration(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(12.w)),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: () => _close(),
                  child: Container(
                    alignment: Alignment.centerRight,
                    padding: EdgeInsets.only(
                      left: 24.w,
                      right: 26.w,
                      top: 24.w,
                    ),
                    child: Image.asset(
                      ImageConfig.iconClearEdit,
                      width: 24.w,
                      height: 24.w,
                    ),
                  ),
                ),
                Padding(
                  padding:
                      EdgeInsets.only(left: 16.w, right: 16.w, bottom: 50.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Text(
                          '胰岛素泵绑定',
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_18,
                            color: Colors.black,
                          ),
                        ),
                      ),
                      SizedBox(height: 2.w),
                      Center(
                        child: Text(
                          UtouchPumpHelper.defaultEquipmentName,
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_16,
                            color: COLOR_666666,
                          ),
                        ),
                      ),
                      SizedBox(height: 16.w),
                      _buildPairingCodeSection(),
                      SizedBox(height: 18.w),
                      SizedBox(
                        height: 44.w,
                        width: double.infinity,
                        child: CommonStyleButton(
                          style: CommonButtonStyles.mainButtonStyle,
                          onPressed: _submitting ? null : _onConfirm,
                          child: Text(
                            '绑定',
                            style: TextStyle(
                              fontSize: CommonTextStyles.TEXT_SIZE_14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPairingCodeSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '配对码 ',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_15,
                color: COLOR_8B8B8B,
              ),
            ),
            Text(
              '*',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_15,
                color: COLOR_E03336,
              ),
            ),
          ],
        ),
        SizedBox(height: 8.w),
        Container(
          height: 44.w,
          padding: EdgeInsets.only(left: 10.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.all(Radius.circular(8.w)),
            color: COLOR_F6F7FB,
          ),
          child: TextField(
            controller: _codeController,
            focusNode: _codeFocusNode,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: COLOR_242424,
            ),
            decoration: InputDecoration(
              counterText: '',
              hintText: '请输入配对码',
              hintStyle: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: COLOR_A9A9A9,
              ),
              filled: true,
              fillColor: COLOR_F6F7FB,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
            ),
            onSubmitted: (_) => _onConfirm(),
          ),
        ),
      ],
    );
  }
}
