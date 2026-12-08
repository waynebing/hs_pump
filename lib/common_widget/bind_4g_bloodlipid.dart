import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class Bind4GBloodLipidDialog extends Dialog {
  final String title;
  final String typeText;
  final Function(String sn)? onOkTap;
  final TextEditingController snController;

  Bind4GBloodLipidDialog(
      {super.key, required this.title, required this.typeText, this.onOkTap})
      : snController = TextEditingController(text: '');

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (didPop, result) {
        if (EasyLoading.isShow) {
          EasyLoading.dismiss();
        }
      },
      child: Center(
        child: Material(
          type: MaterialType.transparency,
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Container(
              width: 311.w,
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
                  InkWell(
                    onTap: () {
                      Navigator.of(context).pop();
                    },
                    child: Container(
                      alignment: Alignment.centerRight,
                      padding: EdgeInsets.only(left: 24.w, right: 24.w,top: 24.w,bottom: 15.w),
                      child: Image.asset(
                        ImageConfig.iconClearEdit,
                        width: 20.w,
                        height: 20.w,
                      ),
                    ),
                  ),
                  Container(
                    padding: EdgeInsets.only(left: 24.w, right: 24.w, bottom: 24.w),
                    child: Column(
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                              fontSize: CommonTextStyles.TEXT_SIZE_18,
                              fontWeight: FontWeight.w500,
                              color: COLOR_242424),
                        ),
                        SizedBox(height: 8.w),
                        Text(
                          typeText,
                          style: TextStyle(
                              fontSize: CommonTextStyles.TEXT_SIZE_16,
                              color: COLOR_5E5E5E),
                        ),
                        SizedBox(height: 12.w),
                        Container(
                          height: 134.w,
                          width: double.infinity,
                          padding: EdgeInsets.only(left: 16.w, right: 12.w),
                          decoration: BoxDecoration(
                              borderRadius: BorderRadius.all(
                                Radius.circular(12.w),
                              ),
                              border: Border.all(color: COLOR_DDDDDD, width: 1)),
                          child: _insulinPumpWidget(),
                        ),
                        SizedBox(height: 20.w),
                        Row(
                          children: [
                            Text(
                              '生化分析仪SN ',
                              style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_15,
                                color: COLOR_8B8B8B,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              '*',
                              style: TextStyle(
                                  fontSize: CommonTextStyles.TEXT_SIZE_15,
                                  color: COLOR_E03336),
                            ),
                          ],
                        ),
                        SizedBox(height: 8.w),
                        _insulinSNWidget(),
                        SizedBox(height: 24.w),
                        CommonStyleButton(
                          style: CommonButtonStyles.mainButtonStyle,
                          onPressed: () {
                            String sn = snController.text.trim().toString();
                            if (sn.isEmpty) {
                              ToastUtil.showToast('请输入设备SN号');
                              return;
                            }
                            FocusScope.of(context).unfocus();
                            onOkTap?.call(snController.text);
                          },
                          child: Text(
                            '确定',
                            style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_16,
                                color: Colors.white),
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
      ),
    );
  }

  //生化分析仪SN示意
  Widget _insulinPumpWidget() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 13.w),
            Text(
              'SN : XXXXXXXX',
              style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_16,
                  color: COLOR_333333,
                  fontWeight: FontWeight.w500),
            ),
            Text(
              '生化分析仪：HS-XXXXX',
              style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_12, color: COLOR_8B8B8B),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '电源电压: ',
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_12,
                      color: COLOR_8B8B8B),
                ),
                Image.asset(ImageConfig.icon_voltage, width: 25.w, height: 20.w),
                Text(
                  '6V',
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_12,
                      color: COLOR_8B8B8B),
                ),
              ],
            ),
            Text(
              '生产日期：见包装',
              style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_12, color: COLOR_8B8B8B),
            ),
          ],
        ),
        Column(
          children: [
            SizedBox(height: 5.w),
            Image.asset(ImageConfig.barcode, width: 90.w, height: 40.w),
            Row(
              children: [
                Image.asset(ImageConfig.icon_analyzer_left,
                    width: 20.w, height: 20.w),
                SizedBox(width: 10.w),
                Image.asset(ImageConfig.icon_analyzer_ivd,
                    width: 20.w, height: 20.w),
                SizedBox(width: 10.w),
                Image.asset(ImageConfig.icon_analyzer_right,
                    width: 20.w, height: 20.w),
              ],
            ),
          ],
        )
      ],
    );
  }

  //生化分析仪SN号输入框
  Widget _insulinSNWidget() {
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
                hintText: '请输入生化分析仪SN',
              ),
            ),
          )
        ],
      ),
    );
  }
}
