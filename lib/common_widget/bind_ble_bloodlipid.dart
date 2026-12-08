import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class BindBleBloodLipidDialog extends StatefulWidget {
  final String title;
  final String typeText;
  final String? snText;
  final bool showCompleteBtn;
  final String? completeText;
  final Function()? onOkTap;

  const BindBleBloodLipidDialog({
    super.key,
    required this.title,
    required this.typeText,
    this.onOkTap,
    this.snText,
    this.showCompleteBtn = false,
    this.completeText,
  });

  @override
  State<StatefulWidget> createState() {
    return BindBleBloodLipidDialogState();
  }
}

class BindBleBloodLipidDialogState extends State<BindBleBloodLipidDialog> {
  @override
  void initState() {
    super.initState();
  }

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
            child: Center(
              child: Container(
                width: 310.w,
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
                            widget.title,
                            style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_18,
                                fontWeight: FontWeight.w500,
                                color: COLOR_242424),
                          ),
                          SizedBox(height: 8.w),
                          Text(
                            widget.typeText,
                            style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_16,
                                color: COLOR_5E5E5E),
                          ),
                          SizedBox(height: 12.w),
                          Container(
                            height: 180.w,
                            width: double.infinity,
                            padding: EdgeInsets.only(left: 16.w, right: 12.w),
                            decoration: BoxDecoration(
                                borderRadius:
                                BorderRadius.all(Radius.circular(12.w)),
                                border:
                                Border.all(color: COLOR_DDDDDD, width: 1)),
                            child: _bluetoothGuideWidget(),
                          ),
                          SizedBox(height: 20.w),
                          Text(
                            widget.showCompleteBtn ? '设备绑定成功' : '蓝牙正在扫描，请先将设备开机',
                            style: TextStyle(
                                fontSize: widget.showCompleteBtn
                                    ? CommonTextStyles.TEXT_SIZE_18
                                    : CommonTextStyles.TEXT_SIZE_16,
                                color: COLOR_PRIMARY),
                          ),
                          SizedBox(height: 20.w),
                          Visibility(
                            visible: widget.showCompleteBtn,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'SN: ',
                                  style: TextStyle(
                                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                                    color: COLOR_797BAE,
                                  ),
                                ),
                                Text(
                                  widget.snText ?? '',
                                  style: TextStyle(
                                      fontSize: CommonTextStyles.TEXT_SIZE_16,
                                      color: COLOR_797BAE),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: 16.w),
                          Visibility(
                            visible: widget.showCompleteBtn,
                            child: CommonStyleButton(
                              style: CommonButtonStyles.confirmButtonStyle,
                              onPressed: () {
                                widget.onOkTap?.call();
                              },
                              child: Text(
                                widget.completeText ?? '完成',
                                style: TextStyle(
                                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                                    color: Colors.white),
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
        ),
      ),
    );
  }

  //蓝牙配对引导动画
  Widget _bluetoothGuideWidget() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Image.asset(ImageConfig.imgBluetoothGuide),
        Container(margin: EdgeInsets.only(top: 68.w,left:5.w),child: Text('长按三秒开机',style: TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_16,color: COLOR_PRIMARY),),)
      ],
    );
  }
}
