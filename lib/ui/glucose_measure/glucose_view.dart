import 'dart:io';

import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/channels/ble_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/common_styles.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'glucose_logic.dart';
import 'glucose_state.dart';
import '../data_page/data_logic.dart';

/// PageView 会懒构建未滑到的子页，若在子页 State 里才 [Get.put]，CGM 可能迟迟未注册。
/// 在 [DataLogic._checkHasDevice] 组装出含 [GlucoseMeasurePage] 的列表后、赋给 [state.pages] 之前调用本方法，
/// 与横向滑动无关，仅保证 Logic 与蓝牙监听尽早就绪。
void registerGlucoseMeasureLogicIfNeeded() {
  if (!Get.isRegistered<GlucoseMeasureLogic>()) {
    Get.put(GlucoseMeasureLogic());
  }
}

class GlucoseMeasurePage extends StatefulWidget {
  GlucoseMeasurePage({Key? key}) : super(key: key);

  @override
  _GlucoseMeasureState createState() {
    return _GlucoseMeasureState();
  }
}

class _GlucoseMeasureState extends State<GlucoseMeasurePage>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver{
  late final GlucoseMeasureLogic logic;
  late final GlucoseMeasureState state;

  @override
  void initState() {
    registerGlucoseMeasureLogicIfNeeded();
    logic = Get.find<GlucoseMeasureLogic>();
    state = logic.state;
    WidgetsBinding.instance.addObserver(this);
    super.initState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async{
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed)
    {
      if(logic.isIdle) {
        await logic.refreshView();
        logic.screenResumed();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    logic.setContext(context);
    return GetBuilder<GlucoseMeasureLogic>(builder: (logic) {
      return CommonCustomScaffold(
        title: '',
        isShowBack: false,
        context: context,
        toolbarHeight: 0,
        navBackgroundColor: COLOR_PAGE_BACKGROUND,
        needSafeArea: false,
        pageBackgroundColor: Colors.transparent,
        body: _buildWidget(),
      );
    });
  }

  Widget _buildWidget() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                margin: EdgeInsets.only(left: 12.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    //设备类型
                    Text(
                      logic.parseMode(),
                      style: CommonStyles().getModeStyle(),
                    ),
                  ],
                ),
              ),
              Container(
                margin: EdgeInsets.only(right: 12.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      height: 28.w,
                      alignment: Alignment.centerRight,
                      child: Row(
                        children: [
                          Text(
                            state.sensorState,
                            style: CommonStyles().getModeStyle(),
                          ),
                          Visibility(
                            visible: state.sensorType == SensorType.EAGLENOS_TYPE ||
                                (state.sensorType == SensorType.LIBRE2_TYPE && Platform.isAndroid),
                            child: Container(
                              margin: EdgeInsets.only(left: 5.w),
                              child: Image.asset(
                                (state.sensorType == SensorType.EAGLENOS_TYPE
                                        ? BleChannel().isEaglenosConnected
                                        : BleChannel().isLibre2ServiceReady)
                                    ? ImageConfig.bluetoothConnected
                                    : ImageConfig.bluetoothDisconnected,
                                width: 16.w,
                                height: 16.w,
                              ),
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
          Container(
            margin: EdgeInsets.only(
                top: logic.dataState.hasTab && _platformIOS() ? 5.w : 16.w),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  state.realGlucose,
                  style: CommonStyles().getGlucoseValueStyle(),
                ),
                SizedBox(width: 2.w),
                Text(
                  'mmol/L',
                  style: CommonStyles().getGlucoseUnitStyle(),
                )
              ],
            ),
          ),
          SizedBox(height: 6.w),
          Visibility(
            visible: state.measureTime.isNotEmpty,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Visibility(
                    visible: state.iconClockVisible,
                    child: Image.asset(state.iconClockImage,
                        width: 20.w, height: 20.w)),
                Text(
                  state.measureTime,
                  style: CommonStyles().getMeasureTimeStyle(state.measureColor),
                )
              ],
            ),
          ),
          SizedBox(height: 18.w),
          SizedBox(
            child: _platformIOS() && state.sensorType != SensorType.EAGLENOS_TYPE
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ElevatedButton(
                          style: ButtonStyle(
                              fixedSize:
                                  WidgetStateProperty.all(Size(240.w, 40.w)),
                              backgroundColor:
                                  WidgetStateProperty.all(Colors.white),
                              elevation: WidgetStateProperty.all(0),
                              shape: WidgetStateProperty.all(
                                  RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(20.w),
                                      side: BorderSide(
                                        color: COLOR_DEDEDE,
                                        width: 1,
                                      )))),
                          onPressed: () {
                            logic.openSensor();
                          },
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Image.asset(ImageConfig.icon_nfc,width: 20.w,height: 20.w,color: COLOR_666666,),
                              SizedBox(
                                width: 5.w,
                              ),
                              Text(
                                '贴近CGM探头获取数据',
                                style: CommonStyles().getNfcButtonStyle(),
                              )
                            ],
                          )),
                    ],
                  )
                : Container(),
          ),
          SizedBox(height: _platformIOS()? 18.w : 0.w),
          Container(
            margin: EdgeInsets.only(left: 12.w, right: 12.w),
            width: double.infinity,
            height: 1,
            color: COLOR_DEDEDE,
          ),
          SizedBox(
            width: double.infinity,
            height: _platformIOS()? 75.w : 90.w,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            state.inRange,
                            style: CommonStyles().getStatValueStyle(),
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            '%',
                            style: CommonStyles().getStatUnitStyle(),
                          )
                        ],
                      ),
                      Text(
                        'TIR',
                        style: CommonStyles().getCaptionStyle(),
                      )
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: double.infinity,
                  margin: EdgeInsets.only(top: 8.w, bottom: 8.w),
                  color: COLOR_DEDEDE,
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            state.glucoseAverage,
                            style: CommonStyles().getStatValueStyle(),
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            'mmol/L',
                            style: CommonStyles().getStatUnitStyle(),
                          )
                        ],
                      ),
                      Text(
                        '平均血糖',
                        style: CommonStyles().getCaptionStyle(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            margin: EdgeInsets.only(left: 12.w, right: 12.w),
            width: double.infinity,
            height: 1,
            color: COLOR_DEDEDE,
          ),
          SizedBox(height: 15.w),
          Container(
            width: double.infinity,
            alignment: Alignment.topRight,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                InkWell(
                  highlightColor: Colors.transparent,
                  splashColor: Colors.transparent,
                  onTap: () {
                    Get.toNamed(Routes.GLUCOSE_HISTORY_PAGE, arguments: 2);
                  },
                  child: Container(
                      margin: EdgeInsets.only(left: 12.w),
                      padding: EdgeInsets.only(top: _platformIOS()? 5.w : 10.w, bottom: _platformIOS()? 5.w : 10.w),
                      child: Row(
                        children: [
                          Image.asset(
                            ImageConfig.iconGlucoseReport,
                            width: 16.w,
                            height: 16.w,
                          ),
                          SizedBox(width: 6.w),
                          Text(
                            '查看报告',
                            style: CommonStyles().getCaptionStyle(),
                          ),
                        ],
                      )),
                ),
                InkWell(
                  highlightColor: Colors.transparent,
                  splashColor: Colors.transparent,
                  onTap: () {
                    Get.toNamed(Routes.GLUCOSE_HISTORY_PAGE, arguments: 1);
                  },
                  child: Container(
                    margin: EdgeInsets.only(right: 12.w),
                    padding: EdgeInsets.only(top: _platformIOS()? 5.w : 10.w, bottom: _platformIOS()? 5.w : 10.w),
                    child: Row(
                      children: [
                        Text(
                          '更多数据',
                          style: CommonStyles().getCaptionStyle(),
                        ),
                        SizedBox(width: 6.w),
                        Image.asset(
                          ImageConfig.iconGlucoseMore,
                          width: 16.w,
                          height: 16.w,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 10.w),
          SizedBox(
              child: InkWell(
            highlightColor: Colors.transparent,
            splashColor: Colors.transparent,
            onTap: () {
              Get.toNamed(Routes.GLUCOSE_HISTORY_PAGE, arguments: 2);
            },
            child: Container(
              height: _platformIOS() ? 292.w : 312.w,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14.w),
                boxShadow: cardBoxShadows(),
              ),
              margin: EdgeInsets.only(left: 12.w, right: 12.w),
              padding: EdgeInsets.only(
                  left: 15.w, right: 15.w, bottom: _platformIOS() ? 16.w : 26.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildChartHourSelector(),
                  Container(
                    margin: EdgeInsets.only(left: 20.w),
                    child: Text(
                      'mmol/L',
                      style: CommonStyles().getChartAxisStyle(),
                    ),
                  ),
                  Expanded(child: LineChart(logic.getLineChart())),
                ],
              ),
            ),
          )),
        ],
      ),
    );
  }

  Widget _buildChartHourSelector() {
    return InkWell(
      onTap: (){},
      child: Container(
        margin: EdgeInsets.only(top: _platformIOS()? 12.w : 22.w, bottom: _platformIOS()? 8.w : 18.w),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (int i = 0; i < GlucoseMeasureLogic.chartHourOptions.length; i++) ...[
              if (i > 0) SizedBox(width: 15.w),
              _buildChartHourItem(GlucoseMeasureLogic.chartHourOptions[i]),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildChartHourItem(int hours) {
    final isSelected = state.chartHours == hours;
    return GestureDetector(
      onTap: () => logic.onChartHourSelected(hours),
      child: Container(
        width: 68.w,
        height: 32.w,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? null : Colors.white,
          gradient: isSelected
              ? const LinearGradient(
                  begin: Alignment.centerRight,
                  end: Alignment.centerLeft,
                  colors: [COLOR_PRIMARY, Color(0xFF6AA5FF)],
                )
              : null,
          borderRadius: BorderRadius.circular(8.w),
          border: isSelected
              ? null
              : Border.all(color: COLOR_0267F3.withOpacity(0.4), width: 1),
        ),
        child: Text(
          '$hours小时',
          style: CommonStyles().getChartHourStyle(isSelected),
        ),
      ),
    );
  }

  bool _platformIOS() {
    if (Platform.isIOS) {
      return true;
    } else {
      return false;
    }
  }

  void _setPageViewScrollEnabled(bool enabled) {
    if (!Get.isRegistered<DataLogic>()) {
      return;
    }
    Get.find<DataLogic>().setPageViewScrollEnabled(enabled);
  }

  @override
  bool get wantKeepAlive => true;
}
