import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

class AlertSingleBtnDialog extends StatelessWidget {
  final String content;
  final Widget? contentWidget;
  final TextStyle? contentTextStyle;
  final String title;
  final TextStyle? titleTextStyle;
  final String ok;
  final TextStyle? okTextStyle;
  final VoidCallback? onOkTap;
  final String cancel;
  final TextStyle? cancelTextStyle;
  final VoidCallback? onCancelTap;

  const AlertSingleBtnDialog({
    Key? key,
    this.content = '',
    this.contentWidget,
    this.contentTextStyle,
    required this.title,
    this.titleTextStyle,
    required this.ok,
    this.okTextStyle,
    this.onOkTap,
    required this.cancel,
    this.cancelTextStyle,
    this.onCancelTap,
  }) : super(key: key);

  factory AlertSingleBtnDialog.defaultStyle({
    String content = '',
    Widget? contentWidget,
    required String title,
    required String ok,
    required String cancel,
    VoidCallback? onOkTap,
    VoidCallback? onCancelTap,
  }) {
    return AlertSingleBtnDialog(
      content: content,
      contentWidget: contentWidget,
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
      ok: ok,
      okTextStyle: TextStyle(
        color: COLOR_PRIMARY,
        fontSize: CommonTextStyles.TEXT_SIZE_15,
        fontWeight: FontWeight.w600,
      ),
      onOkTap: onOkTap,
      cancel: cancel,
      cancelTextStyle: TextStyle(
        fontSize: CommonTextStyles.TEXT_SIZE_15,
        color: COLOR_999999,
        fontWeight: FontWeight.w600,
      ),
      onCancelTap: onCancelTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8.w),
      ),
      title:
          title.isNotEmpty ? Text(title, style: titleTextStyle) : Container(),
      content: contentWidget ??
          Text(content, style: contentTextStyle, textAlign: TextAlign.center),
      actionsPadding: EdgeInsets.zero,
      actions: [
        Column(
          children: [
            Container(height: 1.w, width: double.infinity, color: COLOR_CDCDCD),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    splashColor: Colors.transparent,
                    highlightColor: Colors.transparent,
                    onTap: () {
                      Get.back();
                      onCancelTap?.call();
                    },
                    child: Container(
                      height: 55.w,
                      alignment: Alignment.center,
                      child: Text(
                        cancel,
                        style: cancelTextStyle,
                      ),
                    ),
                  ),
                ),
                Container(height: 55.w, width: 1.w, color: COLOR_CDCDCD),
                Expanded(
                  child: InkWell(
                    splashColor: Colors.transparent,
                    highlightColor: Colors.transparent,
                    onTap: () {
                      Get.back();
                      onOkTap?.call();
                    },
                    child: Container(
                      height: 55.w,
                      alignment: Alignment.center,
                      child: Text(
                        ok,
                        style: okTextStyle,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
