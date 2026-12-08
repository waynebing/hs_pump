import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_widget/date_time_picker.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/utils/input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'add_ketone_logic.dart';
import 'add_ketone_state.dart';

//新增血酮界面
class AddKetonePage extends StatefulWidget {
  const AddKetonePage({super.key});

  @override
  AddKetonePageState createState() {
    return AddKetonePageState();
  }
}

class AddKetonePageState extends State<AddKetonePage> {
  final AddKetoneLogic logic = Get.put(AddKetoneLogic());
  final AddKetoneState state = Get.find<AddKetoneLogic>().state;

  @override
  Widget build(BuildContext context) {
    return GetBuilder<AddKetoneLogic>(builder: (logic) {
      return Column(
        children: [
          _ketoneWidget(), //输入尿酸值
          _measureTimeWidget(), //测量时间
          _saveButton(), //保存
        ],
      );
    });
  }

  Widget _ketoneWidget() {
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
                  focusNode: logic.ketoneFocusNode,
                  controller: logic.ketoneController,
                  keyboardAppearance: Brightness.light,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_333333,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9lohiLOHI.]')),
                    InputFormatter(RegExp(r'^(?:\d{0,2}(?:\.\d?)?|lo?|hi?)$', caseSensitive: false)),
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
                    hintText: '请输入0.0~8.0',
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
            '参考范围：0.03-0.3 mmol/L',
            style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_14, color: COLOR_666666),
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
    logic.ketoneFocusNode.unfocus();
  }
}
