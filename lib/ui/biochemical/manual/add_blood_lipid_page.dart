import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_widget/date_time_picker.dart';
import 'package:ecare_health_flutter/common_widget/visible_focused_login.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/utils/input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'add_blood_lipid_logic.dart';
import 'add_blood_lipid_state.dart';

//新增血脂界面
class AddBloodLipidPage extends StatefulWidget {
  const AddBloodLipidPage({super.key});

  @override
  State<StatefulWidget> createState() {
    return AddBloodLipidPageState();
  }
}

class AddBloodLipidPageState extends State<AddBloodLipidPage> {
  final AddBloodLipidLogic logic = Get.put(AddBloodLipidLogic());
  final AddBloodLipidState state = Get.find<AddBloodLipidLogic>().state;

  @override
  Widget build(BuildContext context) {
    return GetBuilder<AddBloodLipidLogic>(builder: (logic) {
      return Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            bottom: 100.w,
            child: KeyboardAvoiderLogin(
              child: Scrollbar(
                thumbVisibility: true,
                thickness: 6.0,
                radius: Radius.circular(4.0),
                child: SingleChildScrollView(
                  padding: EdgeInsets.only(bottom: 20.w),
                  child: Column(
                    children: [
                      _tcWidget(), //输入总胆固醇
                      _tgWidget(), //输入甘油三酯
                      _hdlWidget(), //输入高密度胆固醇
                      _ldlWidget(), //输入低密度胆固醇
                      _tcHdlWidget(), //计算TC/HDL
                      _measureTimeWidget(), //测量时间
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 0.w,
            left: 0,
            right: 0,
            child: _saveButton(),
          ),
        ],
      );
    });
  }

  //总胆固醇
  Widget _tcWidget() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: EdgeInsets.only(left: 16.w, top: 15.w),
          child: Text(
            '总胆固醇（TC）',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: COLOR_333333,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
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
                  focusNode: logic.tcFocusNode,
                  controller: logic.tcController,
                  keyboardAppearance: Brightness.light,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_333333,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                        RegExp(r'[0-9lohiLOHI.]')),
                    InputFormatter(RegExp(
                        r'^(?:\d{0,2}(?:\.\d{0,2}?)?|lo?|hi?)$',
                        caseSensitive: false)),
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
                  'mmol/L',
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
          child: Text(
            '参考范围：<5.20 mmol/L',
            style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_14, color: COLOR_666666),
          ),
        ),
      ],
    );
  }

  //输入甘油三酯
  Widget _tgWidget() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: EdgeInsets.only(left: 16.w, top: 15.w),
          child: Text(
            '甘油三酯（TG）',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: COLOR_333333,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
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
                  focusNode: logic.tgFocusNode,
                  controller: logic.tgController,
                  keyboardAppearance: Brightness.light,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_333333,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                        RegExp(r'[0-9lohiLOHI.]')),
                    InputFormatter(RegExp(
                        r'^(?:\d{0,2}(?:\.\d{0,2}?)?|lo?|hi?)$',
                        caseSensitive: false)),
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
                  'mmol/L',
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
          child: Text(
            '参考范围：<1.70 mmol/L',
            style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_14, color: COLOR_666666),
          ),
        ),
      ],
    );
  }

  //输入高密度胆固醇
  Widget _hdlWidget() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: EdgeInsets.only(left: 16.w, top: 15.w),
          child: Text(
            '高密度胆固醇（HDL）',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: COLOR_333333,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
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
                  focusNode: logic.hdlFocusNode,
                  controller: logic.hdlController,
                  keyboardAppearance: Brightness.light,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_333333,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                        RegExp(r'[0-9lohiLOHI.]')),
                    InputFormatter(RegExp(
                        r'^(?:\d{0,2}(?:\.\d{0,2}?)?|lo?|hi?)$',
                        caseSensitive: false)),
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
                  'mmol/L',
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
          child: Text(
            '参考范围：≥1.00 mmol/L',
            style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_14, color: COLOR_666666),
          ),
        ),
      ],
    );
  }

  //输入低密度胆固醇
  Widget _ldlWidget() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: EdgeInsets.only(left: 16.w, top: 15.w),
          child: Text(
            '低密度胆固醇（LDL）',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: COLOR_333333,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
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
                  focusNode: logic.ldlFocusNode,
                  controller: logic.ldlController,
                  keyboardAppearance: Brightness.light,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_333333,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                        RegExp(r'[0-9lohiLOHI.]')),
                    InputFormatter(RegExp(
                        r'^(?:\d{0,2}(?:\.\d{0,2}?)?|lo?|hi?|or?)$',
                        caseSensitive: false)),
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
                  'mmol/L',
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
          child: Text(
            '参考范围：<3.40 mmol/L',
            style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_14, color: COLOR_666666),
          ),
        ),
      ],
    );
  }

  //计算TC/HDL
  Widget _tcHdlWidget() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: EdgeInsets.only(left: 16.w, top: 15.w),
          child: Text(
            'TC/HDL',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: COLOR_333333,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Container(
          width: double.infinity,
          height: 50.w,
          margin: EdgeInsets.only(left: 16.w, right: 16.w, top: 5.w),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(8.w)),
              color: COLOR_DDDDDD),
          child: Row(
            children: [
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  state.tcHDLValue,
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_16,
                      color: COLOR_333333),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _measureTimeWidget() {
    return InkWell(
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      onTap: () {
        if (state.saveDataSuccess) {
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
      margin: EdgeInsets.only(top: 20.w, bottom: 20.w),
      child: CommonStyleButton(
        style: state.saveDataSuccess ? CommonButtonStyles.mainButtonUnableStyle : CommonButtonStyles.mainButtonStyle,
        onPressed: () {
          if (state.saveDataSuccess) {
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
    logic.tcFocusNode.unfocus();
    logic.tgFocusNode.unfocus();
    logic.hdlFocusNode.unfocus();
    logic.ldlFocusNode.unfocus();
  }
}
