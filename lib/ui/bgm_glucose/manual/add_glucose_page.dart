import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_widget/date_time_picker.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/utils/input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'add_glucose_logic.dart';
import 'add_glucose_state.dart';

//手动录入血糖
class AddGlucosePage extends StatefulWidget {
  const AddGlucosePage({super.key});

  @override
  State<StatefulWidget> createState() {
    return AddGlucosePageState();
  }
}

class AddGlucosePageState extends State<AddGlucosePage> {
  final AddGlucoseLogic logic = Get.put(AddGlucoseLogic());
  final AddGlucoseState state = Get.find<AddGlucoseLogic>().state;

  @override
  Widget build(BuildContext context) {
    return CommonCustomScaffold(
      context: context,
      title: '新增血糖',
      navBackgroundColor: COLOR_F8F8F8,
      titleColor: COLOR_333333,
      leftImage: Image.asset(
        ImageConfig.pageBack,
        height: 18.w,
        width: 18.w,
      ),
      leftImageColor: COLOR_333333,
      pageBackgroundColor: COLOR_F8F8F8,
      body: GetBuilder<AddGlucoseLogic>(builder: (logic) {
        return _buildBody();
      }),
    );
  }

  Widget _buildBody() {
    return Column(
      children: [
        _glucoseWidget(), //输入血糖值
        _measurePeriodWidget(),
        _measureTimeWidget(), //测量时间
        _saveButton(), //保存
      ],
    );
  }

  Widget _glucoseWidget() {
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
                  focusNode: logic.glucoseFocusNode,
                  controller: logic.glucoseController,
                  keyboardAppearance: Brightness.light,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_333333,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9lohiLOHI.]')),
                    InputFormatter(RegExp(r'^(?:\d{0,2}(?:\.\d?)?|lo?|hi?)$', caseSensitive: false)),
                  ],
                  onChanged: (value) {
                  },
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
                        color: COLOR_AAAAAA),
                    hintText: '请输入血糖值',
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
            '参考范围：${state.periodMin}-${state.periodMax} mmol/L',
            style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_14, color: COLOR_666666),
          ),
        ),
      ],
    );
  }

  Widget _measurePeriodWidget() {
    return Container(
      margin: EdgeInsets.only(left: 16.w, right: 16.w,top: 25.w),
      child: GridView.count(
        crossAxisCount: 3,
        crossAxisSpacing: 10.w,
        mainAxisSpacing: 10.w,
        shrinkWrap: true,
        physics: NeverScrollableScrollPhysics(),
        childAspectRatio: 3.0,
        children: List.generate(state.periodList.length, (index) {
          final isSelected = state.selectedPeriodIndex == index;
          return GestureDetector(
            onTap: () {
              logic.glucoseFocusNode.unfocus();
              logic.selectPeriod(index);
            },
            child: Container(
              height: 35.w,
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.w),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20.w),
                border: Border.all(
                  color: isSelected ? Colors.transparent : COLOR_666666,
                  width: 1.w,
                ),
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: isSelected ? [Color(0xFF6AA5FF), COLOR_PRIMARY] : [Colors.white, Colors.white],
                ),
              ),
              alignment: Alignment.center, // 内容居中
              child: Text(
                state.periodList[index].displayName,
                textAlign: TextAlign.center, // 文本居中
                style: TextStyle(
                  color: isSelected ? Colors.white : COLOR_666666,
                  fontSize: 14.w,
                ),
                overflow: TextOverflow.ellipsis
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _measureTimeWidget() {
    return InkWell(
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      onTap: () {
        logic.glucoseFocusNode.unfocus();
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
        style: CommonButtonStyles.mainButtonStyle,
        onPressed: () {
          logic.saveGlucose();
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
        logic.getMeasurePeriod(measureTime: state.measureTime);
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

}
