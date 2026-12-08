import 'dart:io';

import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/entity/biochemical_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';

import 'biochemical_history_logic.dart';
import 'biochemical_history_state.dart';

//血脂-更多数据界面
class BiochemicalHistoryPage extends StatefulWidget {
  const BiochemicalHistoryPage({super.key});

  @override
  BiochemicalHistoryPageState createState() {
    return BiochemicalHistoryPageState();
  }
}

class BiochemicalHistoryPageState extends State<BiochemicalHistoryPage> {
  final BiochemicalHistoryLogic logic = Get.put(BiochemicalHistoryLogic());
  final BiochemicalHistoryState state =
      Get.find<BiochemicalHistoryLogic>().state;

  @override
  Widget build(BuildContext context) {
    return CommonCustomScaffold(
      context: context,
      title: '血脂/其他数据',
      navBackgroundColor: COLOR_F8F8F8,
      titleColor: COLOR_333333,
      leftImage: Image.asset(
        ImageConfig.pageBack,
        height: 18.w,
        width: 18.w,
      ),
      leftImageColor: COLOR_333333,
      pageBackgroundColor: COLOR_F8F8F8,
      body: GetBuilder<BiochemicalHistoryLogic>(builder: (logic) {
        return _buildBody();
      }),
    );
  }

  Widget _buildBody() {
    if (state.mHistoryDataList.isEmpty) {
      return _emptyWidget();
    }
    return SmartRefresher(
      controller: logic.refreshController,
      enablePullUp: true,
      enablePullDown: false,
      onRefresh: logic.refreshList,
      onLoading: logic.loadMore,
      child: _buildList(),
    );
  }

  Widget _buildList() {
    return ListView.builder(
      itemBuilder: (BuildContext context, int index) {
        if (state.mHistoryDataList[index].type == 1) {
          //血脂
          return Padding(
            padding: EdgeInsets.only(
              bottom: index == state.mHistoryDataList.length - 1 ? 20.w : 0,
            ),
            child: _bloodLipidWidget(state.mHistoryDataList[index]),
          );
        } else if (state.mHistoryDataList[index].type == 2) {
          //尿酸
          return Padding(
            padding: EdgeInsets.only(
              bottom: index == state.mHistoryDataList.length - 1 ? 20.w : 0,
            ),
            child: _uricAcidWidget(state.mHistoryDataList[index]),
          );
        } else if (state.mHistoryDataList[index].type == 3) {
          //血酮
          return Padding(
            padding: EdgeInsets.only(
              bottom: index == state.mHistoryDataList.length - 1 ? 20.w : 0,
            ),
            child: _bloodKetoneWidget(state.mHistoryDataList[index]),
          );
        } else {
          return Container();
        }
      },
      itemCount: state.mHistoryDataList.length,
    );
  }

  //血脂数据
  Widget _bloodLipidWidget(BiochemicalData lipidRecordData) {
    return Column(
      children: [
        Container(
          height: 45.w,
          color: COLOR_F8F8F8,
          child: Row(
            children: [
              SizedBox(width: 16.w),
              Text(
                '血脂',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_16,
                  fontWeight: FontWeight.w600,
                  color: COLOR_333333,
                ),
              ),
              SizedBox(width: 10.w),
              Text(
                MyDateUtil.formatyMdHm(lipidRecordData.measureTime ?? ''),
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                  color: COLOR_666666,
                ),
              )
            ],
          ),
        ),
        Column(
          children: [
            //指标
            _lineWidget('指标', '结果(mmol/L)', '参考范围',
              leftAlignment: Alignment.center,
              centerAlignment: Alignment.centerRight,
              rightAlignment: CrossAxisAlignment.end,
              leftColor: COLOR_666666,
              centerColor: COLOR_666666,
              rightColor: COLOR_666666,
            ),
            //总胆固醇
            _lineWidget('总胆固醇(TC)', logic.parseTCValue(lipidRecordData), '<5.2',
                leftAlignment: Alignment.centerRight,
                centerAlignment: Alignment.center,
                rightAlignment: CrossAxisAlignment.end,
                leftColor: COLOR_333333,
                centerColor: logic.parseTCColor(lipidRecordData),
                rightColor: COLOR_333333,
                leftWeight: FontWeight.w500,
                centerWeight: FontWeight.w600,
                rightWeight: FontWeight.w500,
            ),
            //甘油三酯
            _lineWidget('甘油三酯(TG)', logic.parseTGValue(lipidRecordData), '<1.7',
                leftAlignment: Alignment.centerRight,
                centerColor: logic.parseTGColor(lipidRecordData),
                centerAlignment: Alignment.center,
                rightAlignment: CrossAxisAlignment.end,
                leftWeight: FontWeight.w500,
                centerWeight: FontWeight.w600,
                rightWeight: FontWeight.w500
            ),
            //高密度胆固醇
            _lineWidget(
                '高密度胆固醇(HDL)', logic.parseHDLValue(lipidRecordData), '≥1.0',
                leftAlignment: Alignment.centerRight,
                centerColor: logic.parseHDLColor(lipidRecordData),
                centerAlignment: Alignment.center,
                rightAlignment: CrossAxisAlignment.end,
                leftWeight: FontWeight.w500,
                centerWeight: FontWeight.w600,
                rightWeight: FontWeight.w500
            ),
            //低密度胆固醇
            _lineWidget(
                '低密度胆固醇(LDL)', logic.parseLDLValue(lipidRecordData), '<3.4',
                leftAlignment: Alignment.centerRight,
                centerColor: logic.parseLDLColor(lipidRecordData),
                centerAlignment: Alignment.center,
                rightAlignment: CrossAxisAlignment.end,
                leftWeight: FontWeight.w500,
                centerWeight: FontWeight.w600,
                rightWeight: FontWeight.w500
            ),
            //TC/HDL
            _lineWidget('TC/HDL', logic.parseTCHDLValue(lipidRecordData), '',
                leftAlignment: Alignment.centerRight,
                centerColor: logic.parseTCHDLColor(lipidRecordData),
                centerAlignment: Alignment.center,
                rightAlignment: CrossAxisAlignment.end,
                leftWeight: FontWeight.w500,
                centerWeight: FontWeight.w600,
                rightWeight: FontWeight.w500
            ),
          ],
        ),
      ],
    );
  }

  //尿酸数据
  Widget _uricAcidWidget(BiochemicalData uricAcidRecordData) {
    return Column(
      children: [
        Container(
          height: 45.w,
          color: COLOR_F8F8F8,
          child: Row(
            children: [
              SizedBox(width: 16.w),
              Text(
                '尿酸',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_16,
                  fontWeight: FontWeight.w600,
                  color: COLOR_333333,
                ),
              ),
              SizedBox(width: 10.w),
              Text(
                MyDateUtil.formatyMdHm(uricAcidRecordData.measureTime ?? ''),
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                  color: COLOR_666666,
                ),
              )
            ],
          ),
        ),
        Column(
          children: [
            //指标
            _lineWidget('指标', '结果(\u03BCmol/L)', '参考范围',
                leftAlignment: Alignment.center,
                centerAlignment: Alignment.centerRight,
                rightAlignment: CrossAxisAlignment.end,
                leftColor: COLOR_666666,
                centerColor: COLOR_666666,
                rightColor: COLOR_666666,
            ),
            //尿酸
            _lineWidget('尿酸（UA）', logic.parseUricAcidValue(uricAcidRecordData), '男:208-428', rightBottomText: '女:155-357',
              leftAlignment: Alignment.centerRight,
              centerAlignment: Alignment.center,
              rightAlignment: CrossAxisAlignment.end,
              leftWeight: FontWeight.w500,
              centerWeight: FontWeight.w600,
              rightWeight: FontWeight.w500,
              centerColor: logic.parseUricAcidColor(uricAcidRecordData)
            ),
          ],
        ),
      ],
    );
  }

  //血酮数据
  Widget _bloodKetoneWidget(BiochemicalData ketoneData) {
    return Column(
      children: [
        Container(
          height: 45.w,
          color: COLOR_F8F8F8,
          child: Row(
            children: [
              SizedBox(width: 16.w),
              Text(
                '血酮',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_16,
                  fontWeight: FontWeight.w600,
                  color: COLOR_333333,
                ),
              ),
              SizedBox(width: 10.w),
              Text(
                MyDateUtil.formatyMdHm(ketoneData.measureTime ?? ''),
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                  color: COLOR_666666,
                ),
              )
            ],
          ),
        ),
        Column(
          children: [
            //指标
            _lineWidget('指标', '结果(mmol/L)', '参考范围',
              leftAlignment: Alignment.center,
              centerAlignment: Alignment.centerRight,
              rightAlignment: CrossAxisAlignment.end,
              leftColor: COLOR_666666,
              centerColor: COLOR_666666,
              rightColor: COLOR_666666,
            ),
            //血酮
            _lineWidget(
                '血酮（KET）', logic.parseKetoneValue(ketoneData), '0.03-0.3',
              leftAlignment: Alignment.centerRight,
              centerAlignment: Alignment.center,
              rightAlignment: CrossAxisAlignment.end,
              leftWeight: FontWeight.w500,
              centerWeight: FontWeight.w600,
              rightWeight: FontWeight.w500,
              centerColor: logic.parseKetoneColor(ketoneData),
            ),
          ],
        ),
      ],
    );
  }

  Widget _lineWidget(String leftText, String centerText, String rightTopText,
      {String? rightBottomText,
        Alignment? leftAlignment,
        Alignment? centerAlignment,
        CrossAxisAlignment? rightAlignment,
        int? leftFlex,
        int? centerFlex,
        int? rightFlex,
        Color? backgroundColor,
        Color? leftColor,
        Color? centerColor,
        Color? rightColor,
        FontWeight? leftWeight,
        FontWeight? centerWeight,
        FontWeight? rightWeight,}) {
    return Container(
      height: 45.w,
      padding: EdgeInsets.only(left: 16.w, right: 8.w),
      color: backgroundColor ?? Colors.white,
      child: Row(
        children: [
          Expanded(
            flex: leftFlex ?? 7,
            child: Container(
              alignment: leftAlignment ?? Alignment.center,
              child: Text(
                leftText,
                style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_14,
                    color: leftColor ?? COLOR_333333, fontWeight: leftWeight),
              ),
            ),
          ),
          Expanded(
            flex: centerFlex ?? 6,
            child: Container(
              alignment: centerAlignment ?? Alignment.center,
              child: Text(
                centerText,
                style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_14,
                    color: centerColor ?? COLOR_333333, fontWeight: centerWeight),
              ),
            ),
          ),
          Expanded(
            flex: rightFlex ?? 5,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: rightAlignment ?? CrossAxisAlignment.center,
              children: [
                Text(
                  rightTopText,
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_14,
                      color: rightColor ?? COLOR_333333, fontWeight: rightWeight,
                      fontFamily: Platform.isIOS ? '.AppleSystemUIFontMonospaced' :'monospace'),
                ),
                Visibility(
                  visible: (rightBottomText ?? '').isNotEmpty,
                  child: Text(
                    rightBottomText ?? '',
                    style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_14,
                        color: rightColor ?? COLOR_333333, fontWeight: rightWeight,
                        fontFamily: Platform.isIOS ? '.AppleSystemUIFontMonospaced' :'monospace'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyWidget() {
    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(height: 150.w),
          Image.asset(
            ImageConfig.glucose_empty,
            width: 80.w,
            height: 80.w,
          ),
          SizedBox(height: 10.w),
          Text(
            state.historyTip,
            style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16, color: COLOR_333333),
          )
        ],
      ),
    );
  }
}
