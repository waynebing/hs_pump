import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/common_widget/score_widget.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'health_weekly_details_logic.dart';
import 'health_weekly_details_state.dart';

class HealthWeeklyDetailsPage extends StatefulWidget {
  const HealthWeeklyDetailsPage({super.key});

  @override
  State<StatefulWidget> createState() {
    return HealthWeeklyDetailsPageState();
  }
}

class HealthWeeklyDetailsPageState extends State<HealthWeeklyDetailsPage> {
  final HealthWeeklyDetailsLogic logic = Get.put(HealthWeeklyDetailsLogic());
  final HealthWeeklyDetailsState state =
      Get.find<HealthWeeklyDetailsLogic>().state;

  @override
  Widget build(BuildContext context) {
    return CommonCustomScaffold(
      context: context,
      title: '',
      titleColor: COLOR_242424,
      navBackgroundColor: COLOR_F2F1FF,
      leftImage: Image.asset(
        ImageConfig.pageBack,
        height: 18.w,
        width: 18.w,
      ),
      leftImageColor: COLOR_242424,
      pageBackgroundColor: COLOR_F2F1FF,
      rightWidgets: [
        Container(
          margin: EdgeInsets.only(right: 24.w),
          child: TextButton(
            style: ButtonStyle(
              minimumSize: WidgetStateProperty.all(Size(80.w, 28.w)),
              foregroundColor: WidgetStateProperty.all(Colors.white),
              backgroundColor: WidgetStateProperty.all(Colors.white),
              shape: WidgetStateProperty.all<RoundedRectangleBorder>(
                RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.w)),
              ),
            ),
            onPressed: () {
              Get.offNamed(Routes.HEALTH_WEEKLY_HISTORY_PAGE);
            },
            child: Text(
              '历史周报 >',
              style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_12, color: COLOR_7164F0),
            ),
          ),
        ),
      ],
      body: GetBuilder<HealthWeeklyDetailsLogic>(builder: (logic) {
        return SizedBox(
          width: double.infinity,
          height: double.infinity,
          child: Stack(
            children: [
              Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  bottom: 0,
                  child: _buildBodyWidget()),
              Positioned(
                  left: 80.w, right: 80, bottom: 40.w, child: _eChatButton()),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildBodyWidget() {
    return SingleChildScrollView(
      child: Column(
        children: [
          LayoutBuilder(builder: (context, constraints) {
            final textSpan = TextSpan(
              text: state.reportDetails?.summary ?? '',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_14,
                color: COLOR_6B7280,
              ),
            );
            final textPainter = TextPainter(
              text: textSpan,
              maxLines: null,
              textDirection: TextDirection.ltr,
            )..layout(maxWidth: constraints.maxWidth - 72.w);
            final dynamicHeight = textPainter.height * 1.2 + 280.w;

            return SizedBox(
              height: dynamicHeight,
              child: Stack(
                children: [
                  //周报日期
                  Positioned(left: 40.w, top: 26.w, child: _weeklyDateWidget()),
                  //综合评分
                  Positioned(
                      bottom: 0.w,
                      left: 0,
                      right: 0,
                      top: 106.w,
                      child: _overallRatingWidget(textSpan)),
                  Positioned(
                    top: 8.w,
                    right: 16.w,
                    child: Image.asset(ImageConfig.imgWeeklyDetails,
                        width: 160.w, height: 120.w),
                  ),
                ],
              ),
            );
          }),
          SizedBox(height: 16.w),
          _coreDataWidget(), // 核心数据
          SizedBox(height: 16.w),
          _glucoseLineChart(), //血糖趋势图
          SizedBox(height: 16.w),
          _glucoseModeWidget(), //典型血糖模式
          SizedBox(height: 24.w),
          Row(
            children: [
              SizedBox(width: 36.w),
              Image.asset(
                ImageConfig.iconWeeklyRiskComplications,
                width: 24.w,
                height: 24.w,
              ),
              SizedBox(width: 8.w),
              Text(
                '并发症风险',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_18,
                  fontWeight: FontWeight.w600,
                  color: COLOR_131B2E,
                ),
              ),
            ],
          ),
          SizedBox(height: 16.w),
          _buildComplicationsWidget(), //并发症风险
          SizedBox(height: 24.w),
          Row(
            children: [
              SizedBox(width: 36.w),
              Image.asset(
                ImageConfig.iconWeeklySuggestions,
                width: 24.w,
                height: 24.w,
              ),
              SizedBox(width: 8.w),
              Text(
                '综合改善建议',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_18,
                  fontWeight: FontWeight.w600,
                  color: COLOR_131B2E,
                ),
              ),
            ],
          ),
          _buildSuggestionsWidget(), //综合改善建议
          SizedBox(height: 24.w),
          Text(
            '报告基于最近7天CGM动态血糖仪数据生成',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_12,
              color: COLOR_999999,
            ),
          ),
          SizedBox(height: 120.w),
        ],
      ),
    );
  }

  Widget _weeklyDateWidget() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '血糖周报',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_24,
            fontWeight: FontWeight.w600,
            color: COLOR_131B2E,
          ),
        ),
        SizedBox(height: 5.w),
        Text(
          logic.formatPeriodDate(
              state.reportDetails?.periodStart, state.reportDetails?.periodEnd),
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_20,
            fontWeight: FontWeight.w600,
            color: COLOR_9CA3AF,
          ),
        ),
      ],
    );
  }

  //综合评分
  Widget _overallRatingWidget(TextSpan textSpan) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(left: 16.w, right: 16.w),
      padding: EdgeInsets.only(bottom: 16.w, top: 16.w),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(16.w)),
          color: Colors.white),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: EdgeInsets.only(left: 20.w),
            child: Text(
              '本周综合评分',
              style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_18,
                  color: COLOR_131B2E,
                  fontWeight: FontWeight.w600),
            ),
          ),
          SizedBox(
            height: 112.w,
            width: double.infinity,
            child: Stack(
              children: [
                Positioned(
                  top: 25.w,
                  left: 0.w,
                  right: 0.w,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 204.w,
                        height: 37.w,
                        child: ArcScaleProgressWidget(
                          progress: (state.reportDetails?.score ?? 0) / 100,
                          progressGradientColors: [COLOR_51E1E2, COLOR_1EBBBF],
                          strokeWidth: 12.w,
                          arcHeight: 70,
                          scaleLineWidth: 2.w,
                          scaleLineHeight: 12.w,
                          scaleLineColor: Colors.white,
                          scaleTextColor: COLOR_9CA3AF,
                          showProgressBall: true,
                          progressBallInnerColor: COLOR_BAEEA4,
                          progressBallOuterColor: Colors.white,
                          progressBallRadius: 10.w,
                          progressBallBorderWidth: 4.w,
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: 55.w,
                  left: 0.w,
                  right: 0.w,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text.rich(
                        TextSpan(
                          style: TextStyle(height: 1),
                          children: [
                            TextSpan(
                              text: '${state.reportDetails?.score ?? 0}',
                              style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_32,
                                fontWeight: FontWeight.w600,
                                color: COLOR_131B2E,
                                height: 1,
                              ),
                            ),
                            TextSpan(
                              text: '分',
                              style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_12,
                                color: COLOR_9CA3AF,
                                height: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            margin: EdgeInsets.only(left: 20.w, right: 20.w),
            child: RichText(text: textSpan),
          ),
        ],
      ),
    );
  }

  //核心数据
  Widget _coreDataWidget() {
    return Container(
      width: double.infinity,
      height: 248.w,
      margin: EdgeInsets.only(left: 16.w, right: 16.w),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(16.w)),
        color: Colors.white,
        border: Border.all(color: Colors.white, width: 1.w),
        boxShadow: [
          BoxShadow(
            color: COLOR_EBF0F5,
            blurRadius: 6.w,
            offset: Offset(0, 2.w),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                margin: EdgeInsets.only(left: 20.w, top: 16.w),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '核心数据',
                      style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_18,
                        fontWeight: FontWeight.w600,
                        color: COLOR_131B2E,
                      ),
                    ),
                    SizedBox(width: 6.w),
                    Image.asset(ImageConfig.iconCoreData,
                        width: 16.w, height: 16.w),
                  ],
                ),
              ),
              Spacer(),
              Visibility(
                visible:
                    state.reportDetails?.content?.metrics?.isAbnormal ?? false,
                child: Container(
                  margin: EdgeInsets.only(top: 22.w, right: 20.w),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6.w,
                        height: 6.w,
                        decoration: BoxDecoration(
                          color: COLOR_FB4E4B,
                          borderRadius: BorderRadius.circular(3.w),
                        ),
                      ),
                      SizedBox(width: 6.w),
                      Text(
                        '数据异常',
                        style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_12,
                          color: COLOR_9CA3AF,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            ],
          ),
          SizedBox(height: 12.w),
          Row(
            children: [
              SizedBox(width: 16.w),
              _TIRWidget(),
              Spacer(),
              _CVWidget(),
              SizedBox(width: 16.w),
            ],
          ),
          SizedBox(height: 10.w),
          Row(
            children: [
              SizedBox(width: 15.w),
              _TARWidget(),
              SizedBox(width: 10.w),
              _TBRWidget(),
              SizedBox(width: 10.w),
              _averageWidget(),
              SizedBox(width: 15.w),
            ],
          ),
        ],
      ),
    );
  }

  //TIR
  Widget _TIRWidget() {
    return Container(
      width: 151.w,
      height: 86.w,
      decoration: BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(12.w)),
          color: COLOR_F8F9FB,
          border: Border.all(color: COLOR_F4F7FC, width: 1.w)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${(state.reportDetails?.content?.metrics?.tir ?? 0.0).toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_20,
                  color: COLOR_131B2E,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(width: 4.w),
              Visibility(
                visible:
                    (state.reportDetails?.content?.metrics?.tirStatus ?? '')
                            .isNotEmpty &&
                        state.reportDetails?.content?.metrics?.tirStatus !=
                            state.status_normal,
                child: Image.asset(
                  state.reportDetails?.content?.metrics?.tirStatus ==
                          state.status_high
                      ? ImageConfig.iconWeeklyRiseGreen
                      : ImageConfig.iconWeeklyDeclineRed,
                  width: 14.w,
                  height: 14.w,
                ),
              ),
            ],
          ),
          SizedBox(height: 10.w),
          Text(
            'TIR达标时间',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_12,
              color: COLOR_9CA3AF,
            ),
          )
        ],
      ),
    );
  }

  //CV
  Widget _CVWidget() {
    return Container(
      width: 151.w,
      height: 86.w,
      decoration: BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(12.w)),
          color: COLOR_F8F9FB),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${(state.reportDetails?.content?.metrics?.cv ?? 0.0).toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_20,
                  color:
                      ((state.reportDetails?.content?.metrics?.cvStatus ?? '')
                                  .isNotEmpty &&
                              state.reportDetails?.content?.metrics?.cvStatus !=
                                  state.status_normal)
                          ? COLOR_FB4E4B
                          : COLOR_131B2E,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(width: 4.w),
              Visibility(
                visible: (state.reportDetails?.content?.metrics?.cvStatus ?? '')
                        .isNotEmpty &&
                    state.reportDetails?.content?.metrics?.cvStatus !=
                        state.status_normal,
                child: Image.asset(
                  state.reportDetails?.content?.metrics?.cvStatus ==
                          state.status_high
                      ? ImageConfig.iconWeeklyRiseRed
                      : ImageConfig.iconWeeklyDeclineGreen,
                  width: 14.w,
                  height: 14.w,
                ),
              ),
            ],
          ),
          SizedBox(height: 10.w),
          Text(
            'CV血糖波动幅度',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_12,
              color: COLOR_9CA3AF,
            ),
          )
        ],
      ),
    );
  }

  //TAR
  Widget _TARWidget() {
    return Container(
      width: 97.w,
      height: 80.w,
      decoration: BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(12.w)),
          color: COLOR_F8F9FB),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${(state.reportDetails?.content?.metrics?.tar ?? 0.0).toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_20,
                  color: ((state.reportDetails?.content?.metrics?.tarStatus ??
                                  '')
                              .isNotEmpty &&
                          state.reportDetails?.content?.metrics?.tarStatus !=
                              state.status_normal)
                      ? COLOR_FB4E4B
                      : COLOR_131B2E,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(width: 4.w),
              Visibility(
                visible:
                    (state.reportDetails?.content?.metrics?.tarStatus ?? '')
                            .isNotEmpty &&
                        state.reportDetails?.content?.metrics?.tarStatus !=
                            state.status_normal,
                child: Image.asset(
                  state.reportDetails?.content?.metrics?.tarStatus ==
                          state.status_high
                      ? ImageConfig.iconWeeklyRiseRed
                      : ImageConfig.iconWeeklyDeclineGreen,
                  width: 14.w,
                  height: 14.w,
                ),
              )
            ],
          ),
          SizedBox(height: 10.w),
          Text(
            'TAR高血糖',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_12,
              color: COLOR_9CA3AF,
            ),
          )
        ],
      ),
    );
  }

  //TBR
  Widget _TBRWidget() {
    return Container(
      width: 97.w,
      height: 80.w,
      decoration: BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(12.w)),
          color: COLOR_F8F9FB),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${(state.reportDetails?.content?.metrics?.tbr ?? 0.0).toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_20,
                  color: ((state.reportDetails?.content?.metrics?.tbrStatus ??
                                  '')
                              .isNotEmpty &&
                          state.reportDetails?.content?.metrics?.tbrStatus !=
                              state.status_normal)
                      ? COLOR_FB4E4B
                      : COLOR_131B2E,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(width: 4.w),
              Visibility(
                visible:
                    (state.reportDetails?.content?.metrics?.tbrStatus ?? '')
                            .isNotEmpty &&
                        state.reportDetails?.content?.metrics?.tbrStatus !=
                            state.status_normal,
                child: Image.asset(
                  state.reportDetails?.content?.metrics?.tbrStatus ==
                          state.status_high
                      ? ImageConfig.iconWeeklyRiseRed
                      : ImageConfig.iconWeeklyDeclineGreen,
                  width: 14.w,
                  height: 14.w,
                ),
              )
            ],
          ),
          SizedBox(height: 10.w),
          Text(
            'TBR低血糖',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_12,
              color: COLOR_9CA3AF,
            ),
          )
        ],
      ),
    );
  }

  //平均血糖
  Widget _averageWidget() {
    return Container(
      width: 97.w,
      height: 80.w,
      decoration: BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(12.w)),
          color: COLOR_F8F9FB),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                (state.reportDetails?.content?.metrics?.mean ?? 0.0)
                    .toStringAsFixed(1),
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_20,
                  color: COLOR_131B2E,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(width: 4.w),
              Visibility(
                visible:
                    (state.reportDetails?.content?.metrics?.meanStatus ?? '')
                            .isNotEmpty &&
                        state.reportDetails?.content?.metrics?.meanStatus !=
                            state.status_normal,
                child: Image.asset(
                  state.reportDetails?.content?.metrics?.meanStatus ==
                          state.status_high
                      ? ImageConfig.iconWeeklyRiseRed
                      : ImageConfig.iconWeeklyDeclineGreen,
                  width: 14.w,
                  height: 14.w,
                ),
              )
            ],
          ),
          SizedBox(height: 10.w),
          Text(
            '平均血糖',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_12,
              color: COLOR_9CA3AF,
            ),
          )
        ],
      ),
    );
  }

  //血糖趋势图
  _glucoseLineChart() {
    return Container(
      width: double.infinity,
      height: 248.w,
      margin: EdgeInsets.only(left: 16.w, right: 16.w),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(16.w)),
        gradient: LinearGradient(
          colors: [
            COLOR_80FFFFFF,
            Colors.white,
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        children: [
          SizedBox(height: 17.w),
          Row(
            children: [
              SizedBox(width: 20.w),
              Text(
                '血糖趋势图',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_18,
                  color: COLOR_313849,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Spacer(),
              Text(
                '安全范围：3.9-10mmol/L',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_12,
                  color: COLOR_9CA3AF,
                ),
              ),
              SizedBox(width: 24.w),
            ],
          ),
          SizedBox(height: 30.w),
          SizedBox(
            child: Container(
              height: 160.w,
              margin: EdgeInsets.only(left: 16.w, right: 16.w),
              child: LineChart(logic.getLineChart()),
            ),
          ),
        ],
      ),
    );
  }

  //典型血糖模式
  Widget _glucoseModeWidget() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(bottom: 12.w),
      margin: EdgeInsets.only(left: 16.w, right: 16.w),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(16.w)),
          color: Colors.white),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: EdgeInsets.only(left: 20.w, top: 16.w),
            child: Text(
              '典型血糖模式',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_18,
                color: COLOR_131B2E,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ListView.builder(
            physics: NeverScrollableScrollPhysics(),
            shrinkWrap: true,
            itemCount:
                state.reportDetails?.content?.patternRecognition?.length ?? 0,
            itemBuilder: (context, index) {
              return _glucoseModeItem(index);
            },
          ),
        ],
      ),
    );
  }

  //血糖模式
  Widget _glucoseModeItem(int index) {
    return Container(
      width: 375.w,
      margin: EdgeInsets.only(
          left: 20.w, right: 20.w, top: index == 0 ? 16.w : 12.w),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(12.w)),
          color: logic.processRecognitionLeft(index)),
      child: Container(
        width: 375.w,
        margin: EdgeInsets.only(left: 3.w),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.all(Radius.circular(12.w)),
            color: COLOR_F8F9FB),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44.w,
              height: 44.w,
              margin: EdgeInsets.only(left: 16.w, top: 12.w),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.all(Radius.circular(12.w)),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [COLOR_00FFFFFF, Colors.white],
                ),
                border: Border.all(color: Colors.white, width: 1.w),
                boxShadow: [
                  BoxShadow(
                    color: COLOR_EBF0F5,
                    blurRadius: 6.w,
                    offset: Offset(0, 2.w),
                    spreadRadius: 0,
                  ),
                ],
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints.tight(Size(24.w, 24.w)),
                  child: Image.asset(
                    logic.processRecognitionIcon(index),
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            Container(
              width: 215.w,
              margin: EdgeInsets.only(left: 12.w, top: 16.w),
              padding: EdgeInsets.only(bottom: 12.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 160.w,
                        child: Text(
                          state.reportDetails?.content?.patternRecognition?[index].type ?? '',
                          style: TextStyle(
                              fontSize: CommonTextStyles.TEXT_SIZE_14,
                              fontWeight: FontWeight.w600,
                              color: COLOR_131B2E),
                        ),
                      ),
                      Spacer(),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 3.w),
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.all(Radius.circular(12.w)),
                            color: Colors.white),
                        child: Text(
                          '${state.reportDetails?.content?.patternRecognition?[index].frequencyDays ?? 0}/${state.reportDetails?.content?.patternRecognition?[index].totalDays ?? 0}天',
                          style: TextStyle(
                              fontSize: CommonTextStyles.TEXT_SIZE_10,
                              color: COLOR_131B2E),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 6.w),
                  Container(
                    margin: EdgeInsets.only(right: 12.w),
                    child: Text(
                      state.reportDetails?.content?.patternRecognition?[index].metric ?? '',
                      softWrap: true,
                      style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_14,
                          color: COLOR_6B7280),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  //并发症风险
  Widget _buildComplicationsWidget() {
    if ((state.reportDetails?.content?.risks?.length ?? 0) == 0) {
      return Container(
        width: double.infinity,
        height: 46.w,
        alignment: Alignment.centerLeft,
        margin: EdgeInsets.symmetric(horizontal: 16.w),
        padding: EdgeInsets.only(left: 20.w),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.all(Radius.circular(16.w)),
            color: Colors.white),
        child: Text(
          '暂无风险',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_14,
            color: COLOR_131B2E,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    } else if (state.reportDetails?.content?.risks?.length == 1) {
      return Container(
        width: 343.w,
        padding: EdgeInsets.only(bottom: 16.w),
        margin: EdgeInsets.only(left: 16.w),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.all(Radius.circular(16.w)),
            color: Colors.white),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: EdgeInsets.only(left: 24.w, top: 20.w),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding:
                        EdgeInsets.symmetric(vertical: 12.w, horizontal: 10.w),
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.all(Radius.circular(12.w)),
                        color: COLOR_F2F1FF),
                    child: Image.asset(ImageConfig.iconWeeklyRetinopathy,
                        width: 20.w, height: 17.w, fit: BoxFit.contain),
                  ),
                  SizedBox(width: 12.w),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.reportDetails?.content?.risks?[0].name ?? '',
                        style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_14,
                            fontWeight: FontWeight.w600,
                            color: COLOR_131B2E),
                      ),
                      Container(
                        width: 58.w,
                        height: 20.w,
                        margin: EdgeInsets.only(top: 5.w),
                        decoration: BoxDecoration(
                            border: Border.all(
                                color: logic.processRiskColor(0), width: 1),
                            borderRadius:
                                BorderRadius.all(Radius.circular(16.w)),
                            color: COLOR_FFFCF1),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 4.w,
                              height: 4.w,
                              decoration: BoxDecoration(
                                color: logic.processRiskColor(0),
                                borderRadius: BorderRadius.circular(2.w),
                              ),
                            ),
                            SizedBox(width: 4.w),
                            Text(
                              logic.processRisklevel(0),
                              style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_12,
                                color: logic.processRiskColor(0),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                ],
              ),
            ),
            Container(
              width: double.infinity,
              margin: EdgeInsets.only(left: 12.w, right: 12.w, top: 12.w),
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.w),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.all(Radius.circular(12.w)),
                  color: COLOR_F8F9FB),
              child: Column(
                children: [
                  //数据触发
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: EdgeInsets.only(top: 6.w),
                        width: 6.w,
                        height: 6.w,
                        decoration: BoxDecoration(
                          color: COLOR_D5D8DE,
                          borderRadius: BorderRadius.circular(3.w),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          '数据触发: ${state.reportDetails?.content?.risks?[0].basis ?? ''}',
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_14,
                            color: COLOR_6B7280,
                          ),
                          softWrap: true,
                          maxLines: 10,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  //医学解释
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: EdgeInsets.only(top: 6.w),
                        width: 6.w,
                        height: 6.w,
                        decoration: BoxDecoration(
                          color: COLOR_D5D8DE,
                          borderRadius: BorderRadius.circular(3.w),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          '医学解释: ${state.reportDetails?.content?.risks?[0].medicalExplanation ?? ''}',
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_14,
                            color: COLOR_6B7280,
                          ),
                          softWrap: true,
                          maxLines: 10,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  //建议
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: EdgeInsets.only(top: 6.w),
                        width: 6.w,
                        height: 6.w,
                        decoration: BoxDecoration(
                          color: COLOR_D5D8DE,
                          borderRadius: BorderRadius.circular(3.w),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          '建议: ${state.reportDetails?.content?.risks?[0].advice ?? ''}',
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_14,
                            color: COLOR_6B7280,
                          ),
                          softWrap: true,
                          maxLines: 10,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  )
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Container(
      margin: EdgeInsets.only(left: 16.w),
      constraints: BoxConstraints(minHeight: 270.w, maxHeight: 330.w),
      width: double.infinity,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: state.reportDetails?.content?.risks?.length ?? 0,
        itemBuilder: (context, index) {
          return Container(
            width: 270.w,
            constraints: BoxConstraints(minHeight: 244.w, maxHeight: 330.w),
            margin: EdgeInsets.only(right: 12.w),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.all(Radius.circular(16.w)),
                color: Colors.white),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: EdgeInsets.only(left: 24.w, top: 20.w),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(
                            vertical: 12.w, horizontal: 10.w),
                        decoration: BoxDecoration(
                            borderRadius:
                                BorderRadius.all(Radius.circular(12.w)),
                            color: COLOR_F2F1FF),
                        child: Image.asset(ImageConfig.iconWeeklyRetinopathy,
                            width: 20.w, height: 17.w, fit: BoxFit.contain),
                      ),
                      SizedBox(width: 12.w),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.reportDetails?.content?.risks?[index].name ??
                                '',
                            style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_14,
                                fontWeight: FontWeight.w600,
                                color: COLOR_131B2E),
                          ),
                          Container(
                            width: 58.w,
                            height: 20.w,
                            margin: EdgeInsets.only(top: 5.w),
                            decoration: BoxDecoration(
                                border: Border.all(
                                    color: logic.processRiskColor(index),
                                    width: 1),
                                borderRadius:
                                    BorderRadius.all(Radius.circular(16.w)),
                                color: COLOR_FFFCF1),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 4.w,
                                  height: 4.w,
                                  decoration: BoxDecoration(
                                    color: logic.processRiskColor(index),
                                    borderRadius: BorderRadius.circular(2.w),
                                  ),
                                ),
                                SizedBox(width: 4.w),
                                Text(
                                  logic.processRisklevel(index),
                                  style: TextStyle(
                                    fontSize: CommonTextStyles.TEXT_SIZE_12,
                                    color: logic.processRiskColor(index),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    ],
                  ),
                ),
                Container(
                  width: double.infinity,
                  constraints:
                      BoxConstraints(minHeight: 152.w, maxHeight: 230.w),
                  margin: EdgeInsets.only(left: 12.w, right: 12.w, top: 12.w),
                  padding: EdgeInsets.only(left: 16.w, top: 12.w, right: 16.w),
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.all(Radius.circular(12.w)),
                      color: COLOR_F8F9FB),
                  child: Column(
                    children: [
                      //数据触发
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: EdgeInsets.only(top: 6.w),
                            width: 6.w,
                            height: 6.w,
                            decoration: BoxDecoration(
                              color: COLOR_D5D8DE,
                              borderRadius: BorderRadius.circular(3.w),
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Text(
                              '数据触发: ${state.reportDetails?.content?.risks?[index].basis ?? ''}',
                              style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_14,
                                color: COLOR_6B7280,
                              ),
                              softWrap: true,
                              maxLines: 10,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      //医学解释
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: EdgeInsets.only(top: 6.w),
                            width: 6.w,
                            height: 6.w,
                            decoration: BoxDecoration(
                              color: COLOR_D5D8DE,
                              borderRadius: BorderRadius.circular(3.w),
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Text(
                              '医学解释: ${state.reportDetails?.content?.risks?[index].medicalExplanation ?? ''}',
                              style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_14,
                                color: COLOR_6B7280,
                              ),
                              softWrap: true,
                              maxLines: 10,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      //建议
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: EdgeInsets.only(top: 6.w),
                            width: 6.w,
                            height: 6.w,
                            decoration: BoxDecoration(
                              color: COLOR_D5D8DE,
                              borderRadius: BorderRadius.circular(3.w),
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Text(
                              '建议: ${state.reportDetails?.content?.risks?[index].advice ?? ''}',
                              style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_14,
                                color: COLOR_6B7280,
                              ),
                              softWrap: true,
                              maxLines: 10,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      )
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  //综合改善建议
  Widget _buildSuggestionsWidget() {
    return Column(
      children: [
        SizedBox(height: 16.w),
        //饮食调整
        _suggestionsItem('饮食调整', state.reportDetails?.content?.dietAdvice ?? '',
            SuggestionItemType.advice),
        SizedBox(height: 16.w),
        //运动计划
        _suggestionsItem(
            '运动计划',
            state.reportDetails?.content?.exercisePlan ?? '',
            SuggestionItemType.plan),
        SizedBox(height: 16.w),
        //复诊提醒
        _suggestionsItem(
            '复诊提醒',
            state.reportDetails?.content?.followupReminder ?? '',
            SuggestionItemType.reminder),
      ],
    );
  }

  Widget _suggestionsItem(
      String title, String content, SuggestionItemType type) {
    bool expanded = false;
    Color labelColor = COLOR_00BC7D;
    if (type == SuggestionItemType.advice) {
      expanded = state.dietAdviceExpanded;
      labelColor = COLOR_00BC7D;
    } else if (type == SuggestionItemType.plan) {
      expanded = state.exercisePlanExpanded;
      labelColor = COLOR_3686F8;
    } else if (type == SuggestionItemType.reminder) {
      expanded = state.followupReminderExpanded;
      labelColor = COLOR_FE9A00;
    }
    return GestureDetector(
      onTap: () {
        if (type == SuggestionItemType.advice) {
          state.dietAdviceExpanded = !state.dietAdviceExpanded;
        } else if (type == SuggestionItemType.plan) {
          state.exercisePlanExpanded = !state.exercisePlanExpanded;
        } else if (type == SuggestionItemType.reminder) {
          state.followupReminderExpanded = !state.followupReminderExpanded;
        }
        logic.update();
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textSpan = TextSpan(
            text: content,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_14,
              color: COLOR_313849,
            ),
          );
          final textPainter = TextPainter(
            text: textSpan,
            maxLines: null,
            textDirection: TextDirection.ltr,
          )..layout(maxWidth: constraints.maxWidth - 50.w);
          final dynamicHeight = 46.w + textPainter.height*1.2 + 40.w;

          return AnimatedContainer(
            width: double.infinity,
            height: expanded ? dynamicHeight : 52.w,
            duration: Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            margin: EdgeInsets.symmetric(horizontal: 16.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.w),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  height: 46.w,
                  child: Row(
                    children: [
                      Container(
                        width: 4.w,
                        height: 15.w,
                        margin: EdgeInsets.only(right: 8.w, left: 20.w),
                        decoration: BoxDecoration(
                          color: labelColor,
                          borderRadius: BorderRadius.circular(16.w),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_16,
                            color: COLOR_131B2E,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Image.asset(
                        expanded
                            ? ImageConfig.iconWeeklyExpandedArrow
                            : ImageConfig.iconWeeklyFoldArrow,
                        width: 24.w,
                        height: 24.w,
                      ),
                      SizedBox(width: 24.w),
                    ],
                  ),
                ),
                AnimatedCrossFade(
                  firstChild: SizedBox.shrink(),
                  secondChild: Padding(
                    padding: EdgeInsets.only(left: 34.w, right: 16.w),
                    child: Text(
                      content,
                      style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_14,
                        color: COLOR_313849,
                      ),
                    ),
                  ),
                  crossFadeState: expanded
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  duration: Duration(milliseconds: 200),
                )
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _eChatButton() {
    return TextButton(
      style: ButtonStyle(
        minimumSize: WidgetStateProperty.all(Size(210.w, 44.w)),
        foregroundColor: WidgetStateProperty.all(COLOR_7164F0),
        backgroundColor: WidgetStateProperty.all(COLOR_7164F0),
        shape: WidgetStateProperty.all<RoundedRectangleBorder>(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(26.w)),
        ),
      ),
      onPressed: () {
        Get.toNamed(Routes.AI_ASSISTANT_PAGE,
            parameters: {'fromPage': 'weeklyReport'});
      },
      child: Text(
        '小e帮您分析 >',
        style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            color: Colors.white,
            fontWeight: FontWeight.w600),
      ),
    );
  }
}
