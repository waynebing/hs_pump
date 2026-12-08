import 'dart:io';

import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_widget/date_time_picker.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/utils/input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'add_uric_acid_logic.dart';
import 'add_uric_acid_state.dart';

//新增尿酸界面
class AddUricAcidPage extends StatefulWidget {
  const AddUricAcidPage({super.key});

  @override
  State<StatefulWidget> createState() {
    return AddUricAcidPageState();
  }
}

class AddUricAcidPageState extends State<AddUricAcidPage> {
  final AddUricAcidLogic logic = Get.put(AddUricAcidLogic());
  final AddUricAcidState state = Get.find<AddUricAcidLogic>().state;

  @override
  Widget build(BuildContext context) {
    return GetBuilder<AddUricAcidLogic>(builder: (logic) {
      return Column(
        children: [
          _uricAcidWidget(), //输入尿酸值
          _measureTimeWidget(), //测量时间
          _saveButton(), //保存
        ],
      );
    });
  }

  Widget _uricAcidWidget() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 15.w),
        Container(
          width: double.infinity,
          height: 50.w,
          margin: EdgeInsets.only(left: 16.w, right: 16.w, top: 5.w),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(8.w)),
              color: COLOR_F0F0F0),
          child: Row(
            children: [
              SizedBox(width: 10.w),
              Expanded(
                child: TextFormField(
                  enabled: !state.saveDataSuccess,
                  focusNode: logic.uricAcidFocusNode,
                  controller: logic.uricAcidController,
                  keyboardAppearance: Brightness.light,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_333333,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9lohiLOHI.]')),
                    InputFormatter(RegExp(r'^(?:\d{0,3}|lo?|hi?)$', caseSensitive: false)),
                  ],
                  onChanged: (value) {},
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    disabledBorder: UnderlineInputBorder(
                        borderSide:
                        BorderSide(color: Colors.transparent, width: 0.w)),
                    enabledBorder: UnderlineInputBorder(
                        borderSide:
                        BorderSide(color: Colors.transparent, width: 0.w)),
                    focusedBorder: UnderlineInputBorder(
                        borderSide:
                        BorderSide(color: Colors.transparent, width: 0.w)),
                    counterText: '',
                    hintStyle: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_16,
                        color: COLOR_AAAAAA),
                    hintText: '请输入',
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.only(right: 10.w),
                child: Text(
                  '\u03BCmol/L',
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_16,
                      color: COLOR_333333),
                ),
              )
            ],
          ),
        ),
        Container(
            margin: EdgeInsets.only(left: 16.w, top: 5.w),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '参考范围：',
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_14,
                      color: COLOR_666666),
                ),
                Column(
                  children: [
                    Text(
                      '男:208-428 \u03BCmol/L',
                      style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_14,
                          color: COLOR_666666,
                          fontFamily: Platform.isIOS ? '.AppleSystemUIFontMonospaced' :'monospace'),
                    ),
                    Text(
                      '女:155-357 \u03BCmol/L',
                      style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_14,
                          color: COLOR_666666,
                          fontFamily: Platform.isIOS ? '.AppleSystemUIFontMonospaced' :'monospace'),
                    ),
                  ],
                )
              ],
            )),
      ],
    );
  }

  Widget _measureTimeWidget() {
    return InkWell(
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      onTap: () {
        if(state.saveDataSuccess) {
          return;
        }
        clearEditTextFocus();//清除输入框焦点
        _showMeasureDialog();
      },
      child: Container(
        width: double.infinity,
        height: 50.w,
        margin: EdgeInsets.only(left: 16.w, right: 16.w, top: 25.w),
        padding: EdgeInsets.only(left: 10.w, right: 10.w),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.all(Radius.circular(8.w)),
            color: COLOR_F0F0F0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '测量时间',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: COLOR_333333,
              ),
            ),
            Row(
              children: [
                Text(
                  MyDateUtil.formatyMdHm(state.measureTime),
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_333333,
                  ),
                ),
                Text(
                  ' >',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_333333,
                  ),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _saveButton() {
    return Container(
      alignment: Alignment.center,
      margin: EdgeInsets.only(top: 25.w),
      child: CommonStyleButton(
        style: state.saveDataSuccess ? CommonButtonStyles.mainButtonUnableStyle : CommonButtonStyles.mainButtonStyle,
        onPressed: () {
          if(state.saveDataSuccess) {
            return;
          }
          logic.saveBloodLipid();
        },
        child: Text(
          '保存',
          style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16, color: Colors.white),
        ),
      ),
    );
  }

  void _showMeasureDialog() {
    showDateTimePickerBottomSheet(
      context: context,
      initialDateTime: parseTime(),
      onDateTimeSelected: (DateTime dateTime) {
        state.measureTime = MyDateUtil.formatyDateMdHmss(dateTime);
        logic.update();
      },
    );
  }

  DateTime parseTime() {
    try {
      return DateTime.parse(state.measureTime);
    } catch (e) {
      return DateTime.now();
    }
  }

  //清除输入框焦点
  clearEditTextFocus() {
    logic.uricAcidFocusNode.unfocus();
  }
}
