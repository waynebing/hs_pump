import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class EaglenosInputConnCodeDialog extends Dialog {
  final String title;
  final Function(String sn)? onOkTap;
  final TextEditingController snController;

  EaglenosInputConnCodeDialog(
      {super.key, required this.title, this.onOkTap})
      : snController = TextEditingController(text: '');

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Center(
            child: Container(
              width: 311.w,
              padding: EdgeInsets.all(24.w),
              decoration: ShapeDecoration(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(
                    Radius.circular(12.w),
                  ),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    margin: EdgeInsets.only(top: 8.w),
                    child: Text(
                      title,
                      style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_18,
                          fontWeight: FontWeight.w500,
                          color: COLOR_242424),
                    ),
                  ),
                  SizedBox(height: 20.w),
                  _cgmSNWidget(),
                  SizedBox(height: 20.w),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        style: CommonButtonStyles.backButtonStyle,
                        onPressed: () {
                          Navigator.of(context).pop();
                        },
                        child: Text(
                          '返回',
                          style: TextStyle(
                              fontSize: CommonTextStyles.TEXT_SIZE_16,
                              color: COLOR_666666),
                        ),
                      ),
                      CommonStyleButton(
                        style: CommonButtonStyles.confirmButtonStyle,
                        onPressed: () {
                          String sn = snController.text.trim().toString();
                          if (sn.isEmpty) {
                            ToastUtil.showToast('请输入连接码');
                            return;
                          }
                          FocusScope.of(context).unfocus();
                          onOkTap?.call(snController.text);
                        },
                        child: Text(
                          '确认',
                          style: TextStyle(
                              fontSize: CommonTextStyles.TEXT_SIZE_16,
                              color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cgmSNWidget() {
    return Container(
      width: 263.w,
      height: 44.w,
      padding: EdgeInsets.only(left: 10.w),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(8.w)),
          color: COLOR_F6F7FB),
      child: Row(
        children: [
          Expanded(
            child: TextFormField(
              controller: snController,
              keyboardType: TextInputType.text,
              keyboardAppearance: Brightness.light,
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: COLOR_242424,
              ),
              onChanged: (value) {},
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                enabledBorder: UnderlineInputBorder(
                    borderSide:
                        BorderSide(color: Colors.transparent, width: 0.w)),
                focusedBorder: UnderlineInputBorder(
                    borderSide:
                        BorderSide(color: Colors.transparent, width: 0.w)),
                counterText: '',
                hintStyle: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_A9A9A9),
                hintText: '请输入包装盒上的连接码',
              ),
            ),
          )
        ],
      ),
    );
  }
}
