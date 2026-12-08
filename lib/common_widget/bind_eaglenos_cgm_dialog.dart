import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/common_widget/eaglenos_input_conncode_dialog.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

class BindEaglenosCGMDialog extends StatefulWidget {
  final String TAG = 'BindEaglenosCGMDialog';

  final String title;
  final String typeText;
  final Function(String sn)? onOkTap;
  final Function()? onCancelTap;
  RxBool showBackButton = false.obs;
  RxString bindCGMContent = ''.obs;
  RxBool showErrorInfo = false.obs;
  RxBool showSuccessInfo = false.obs;

  BindEaglenosCGMDialog(
      {super.key,
      required this.title,
      required this.typeText,
      required this.showBackButton,
      required this.bindCGMContent,
      required this.showErrorInfo,
      required this.showSuccessInfo,
      this.onOkTap,
      this.onCancelTap});

  @override
  State<BindEaglenosCGMDialog> createState() => _BindEaglenosCGMDialogState();
}

class _BindEaglenosCGMDialogState extends State<BindEaglenosCGMDialog> {
  final TextEditingController snController = TextEditingController(text: '');
  bool _snVisible = false;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            bottom: MediaQuery
                .of(context)
                .viewInsets
                .bottom,
          ),
          child: Center(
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
              child: Obx(() {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () {
                        widget.onCancelTap?.call();
                      },
                      child: Container(
                        alignment: Alignment.centerRight,
                        padding: EdgeInsets.only(top: 20.w, right: 20.w, left: 20.w),
                        child: Image.asset(
                          ImageConfig.iconClearEdit,
                          width: 20.w,
                          height: 20.w,
                        ),
                      ),
                    ),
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
                    Container(
                        margin: EdgeInsets.symmetric(horizontal: 20.w),
                        child: Image.asset(ImageConfig.eaglenosCgmBind)),
                    SizedBox(height: 20.w),
                    Row(
                      children: [
                        SizedBox(width: 20.w),
                        Text(
                          '请佩戴好设备，再扫描包装盒上的连接码',
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_14,
                            color: COLOR_PRIMARY,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    Visibility(visible: _snVisible, child: _cgmSNWidget()),
                    Visibility(
                      visible: !widget.showBackButton.value && widget.bindCGMContent.value.isEmpty,
                      child: Column(
                        children: [
                          SizedBox(height: 20.w),
                          CommonStyleButton(
                            style: CommonButtonStyles.confirmButtonStyle,
                            onPressed: () {
                              _parseScanResult();
                            },
                            child: Text(
                              '去扫描',
                              style: TextStyle(
                                  fontSize: CommonTextStyles.TEXT_SIZE_16,
                                  color: Colors.white),
                            ),
                          ),
                          InkWell(
                            splashColor: Colors.transparent,
                            highlightColor: Colors.transparent,
                            onTap: () {
                              _showInputDialog(context);
                            },
                            child: Container(
                              padding: EdgeInsets.all(20.w),
                              alignment: Alignment.center,
                              child: Text(
                                '手动录入',
                                style: TextStyle(
                                  fontSize: CommonTextStyles.TEXT_SIZE_16,
                                  color: COLOR_333333,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Visibility(
                      visible: widget.bindCGMContent.value.isNotEmpty,
                      child: Container(
                        margin: EdgeInsets.only(bottom: 20.w),
                        child: Row(
                          children: [
                            SizedBox(width: 20.w),
                            Visibility(
                              visible: widget.showErrorInfo.value || widget.showSuccessInfo.value,
                              child: Container(
                                margin: EdgeInsets.only(right: 5.w),
                                child: Image.asset(widget.showSuccessInfo.value ?
                                ImageConfig.icon_bind_success :ImageConfig.icon_bind_error,
                                    width: 14.w, height: 14.w),
                              ),
                            ),
                            Container(
                              alignment: Alignment.topLeft,
                              child: Text(
                                widget.bindCGMContent.value,
                                style: TextStyle(
                                    fontSize: CommonTextStyles.TEXT_SIZE_14,
                                    color: widget.showErrorInfo.value ? COLOR_E03336 : COLOR_PRIMARY),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Visibility(
                      visible: widget.showBackButton.value,
                      child: Container(
                        margin: EdgeInsets.only(bottom: 20.w),
                        child: CommonStyleButton(
                          style: CommonButtonStyles.confirmButtonStyle,
                          onPressed: () {
                            setState(() {
                              snController.text = '';
                              _snVisible = false;
                              widget.showBackButton.value = false;
                              widget.bindCGMContent.value = '';
                              widget.showErrorInfo.value = false;
                              widget.showSuccessInfo.value = false;
                            });
                          },
                          child: Text(
                            '返回',
                            style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_16,
                                color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: 20.w)
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cgmSNWidget() {
    return Container(
      width: double.infinity,
      height: 44.w,
      margin: EdgeInsets.only(left: 20.w, right: 20.w),
      child: TextFormField(
        controller: snController,
        enabled: false,
        keyboardType: TextInputType.text,
        keyboardAppearance: Brightness.light,
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_16,
          color: COLOR_333333,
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
          disabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(
                  color: Colors.transparent, width: 0.w)),
          counterText: '',
          hintStyle: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: COLOR_A9A9A9),
          hintText: '',
        ),
      ),
    );
  }

  Future<void> _parseScanResult() async {
    try {
      String code = await Get.toNamed(Routes.SCAN_BARCODE_PAGE,
          arguments: 1, preventDuplicates: false);
      if(code.isNotEmpty) {
        setState(() {
          snController.text = '连接码：$code';
          _snVisible = true;
        });
        widget.onOkTap?.call(code);
      }
    } catch (exception) {
      LogUtil().logD(tag: widget.TAG, msg: '_parseScanResult ex = $exception');
      widget.onOkTap?.call('');
    }
  }

  void _showInputDialog(BuildContext context) {
    showDialog(
      barrierDismissible: true,
      context: context,
      builder: (context2) {
        return PopScope(
          canPop: true,
          child: EaglenosInputConnCodeDialog(
            title: '输入连接码',
            onOkTap: (String cgmSN) {
              setState(() {
                snController.text = '连接码：$cgmSN';
                _snVisible = true;
              });
              Navigator.of(context).pop();
              widget.onOkTap?.call(cgmSN);
            },
          ),
        );
      },
    );
  }
}
