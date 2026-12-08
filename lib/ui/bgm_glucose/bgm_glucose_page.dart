import 'dart:io';
import 'dart:math' as math;

import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/channels/ble_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_widget/bottom_sheet_picker.dart';
import 'package:ecare_health_flutter/common_widget/health_ring_value_widget.dart';
import 'package:ecare_health_flutter/common_widget/ring_painter.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/common_styles.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'bgm_glucose_logic.dart';
import 'bgm_glucose_state.dart';

//BGM血糖界面
class BgmGlucosePage extends StatefulWidget {
  const BgmGlucosePage({super.key});

  @override
  BgmGlucosePageState createState() => BgmGlucosePageState();
}

class BgmGlucosePageState extends State<BgmGlucosePage> with RouteAware, WidgetsBindingObserver {
  final BgmGlucoseLogic logic = Get.put(BgmGlucoseLogic());
  final BgmGlucoseState state = Get.find<BgmGlucoseLogic>().state;

  final RouteObserver<PageRoute> routeObserver = RouteObserver<PageRoute>();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.subscribe(this, ModalRoute.of(context) as PageRoute);
  }

  @override
  void initState() {
    WidgetsBinding.instance.addObserver(this);
    super.initState();
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didPush() {
    super.didPush();
    if(logic.isIdle && !state.isBluetoothDevice) {
      logic.getBloodGlucoseData();
      logic.getBloodGlucoseHistoryData();
    }
  }

  @override
  void didPopNext() {
    super.didPopNext();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifeState) async {
    super.didChangeAppLifecycleState(lifeState);
    if (lifeState == AppLifecycleState.resumed) {
      if(logic.isIdle && !state.isBluetoothDevice) {
        logic.screenResumed();
      }
    } else if(lifeState == AppLifecycleState.inactive || lifeState == AppLifecycleState.paused) {
    }
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<BgmGlucoseLogic>(builder: (logic) {
      return _buildBody();
    });
  }

  Widget _buildBody() {
    return SingleChildScrollView(
      child: Column(
        children: [
          SizedBox(height: 29.w),
          _bloodLipidWidget(), //血糖测量值
          SizedBox(height: 25.w),
          _glucoseChart(), //血糖趋势图
        ],
      ),
    );
  }

  Widget _bloodLipidWidget() {
    return Column(
      children: [
        Stack(
          alignment: Alignment.topCenter,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Visibility(
                  visible: state.isBluetoothDevice,
                  child: Image.asset(
                    BleChannel().isAnalyzerConnected
                        ? ImageConfig.bluetoothConnected
                        : ImageConfig.bluetoothDisconnected,
                    width: 20.w,
                    height: 20.w,
                  ),
                ),
                SizedBox(width: 12.w),
              ],
            ),
            HealthRingValueWidget(
              size: 178.h,
              outerRingStrokeWidth: 4.w,
              outerRingActiveColor: state.ringColor ?? COLOR_PRIMARY,
              outerRingInactiveColor: COLOR_F5F5F5,
              progress: logic.parseGlucoseProgress(),
              knobBorderColor: state.ringColor ?? COLOR_PRIMARY,
              knobRadius: 5.w,
              knobBorderWidth: 1.w,
              innerRingStrokeWidth: 1,
              innerRingColor: COLOR_F2F2F4,
              innerRingRadius: 70.h,
              labelText: state.glucosePeriodName,
              labelStyle: TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_14, color: COLOR_666666),
              showLabelIcon: state.isBluetoothDevice &&
                  state.measurePeriodList.isNotEmpty,
              labelIconColor: COLOR_666666,
              onLabelTap: () {
                if (state.isBluetoothDevice &&
                    state.measurePeriodList.isNotEmpty) {
                  showPeriodDialog();
                }
              },
              valueText: state.glucoseValue,
              valueStyle: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_45,
                color: state.glucoseColor,
                fontWeight: Platform.isIOS? FontWeight.w600 : FontWeight.w500,
                height: 1.0
              ),
              pointerBaseHalfWidth: 4.5.w, // 底边半宽
              pointerTipRadiusFactor: 0.5, // 尖端更靠圆心则更大
              pointerColor: COLOR_A1A3B3,
              showPointer: true,
              unitText: 'mmol/L',
              unitStyle: TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_14, color: COLOR_999999),
              unitDividerColor: COLOR_999999,
            ),
          ],
        ),
        Text(
          MyDateUtil.formatyMdHm(state.measureTime),
          style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_14, color: COLOR_666666),
        ),
        SizedBox(height: 5.w),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '参考范围：',
              style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14, color: COLOR_999999),
            ),
            Text(
              '${state.periodMin > 0 ? '${state.periodMin}-' : ''}${state.periodMax > 0 ? state.periodMax : ''} mmol/L',
              style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14, color: COLOR_666666),
            ),
          ],
        ),
      ],
    );
  }

  Widget _glucoseChart() {
    return Column(
      children: [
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
                  Get.toNamed(Routes.GLUCOSE_MANUAL_PAGE);
                },
                child: Container(
                  margin: EdgeInsets.only(left: 12.w),
                  padding: EdgeInsets.only(top: 10.w, bottom: 10.w),
                  child: Row(
                    children: [
                      Image.asset(
                        ImageConfig.iconManualAdd,
                        width: 16.w,
                        height: 22.w,
                      ),
                      SizedBox(width: 6.w),
                      Text(
                        '手动录入',
                        style: CommonStyles().getCaptionStyle(),
                      ),
                    ],
                  ),
                ),
              ),
              InkWell(
                highlightColor: Colors.transparent,
                splashColor: Colors.transparent,
                onTap: () {
                  Get.toNamed(Routes.BGM_GLUCOSE_HISTORY_PAGE);
                },
                child: Container(
                  margin: EdgeInsets.only(right: 12.w),
                  padding: EdgeInsets.only(top: 10.w, bottom: 10.w),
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
                Get.toNamed(Routes.BGM_GLUCOSE_HISTORY_PAGE);
              },
              child: Container(
                height: 286.w,
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14.w),
                    color: Colors.white,
                    boxShadow: cardBoxShadows()),
                margin: EdgeInsets.only(left: 12.w, right: 12.w),
                padding: EdgeInsets.only(
                    left: 15.w, right: 18.w, top: 36.w, bottom: 36.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: EdgeInsets.only(left: 20.w),
                      child: Text(
                        'mmol/L',
                        style: TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_10, color: COLOR_999999),
                      ),
                    ),
                    Expanded(child: LineChart(logic.glucoseData())),
                  ],
                ),
              ),
            ))
      ],
    );
  }

  void showPeriodDialog() {
    showBottomSheetPicker(
      context: context,
      items: state.measurePeriodList.map((period) => period.displayName).toList(),
      initialIndex: state.selectPeriodIndex,
      onItemSelected: (int index) {
        state.isManualChangePeriod = true;
        state.selectPeriodIndex = index;
        if(state.measurePeriodList[index].measurePeriod != state.glucosePeriod) {
          state.glucosePeriod = state.measurePeriodList[index].measurePeriod;
          state.glucosePeriodName = state.measurePeriodList[index].displayName;
          state.periodMin = state.measurePeriodList[index].minValue;
          state.periodMax = state.measurePeriodList[index].maxValue;
          state.glucoseValue = '-.-';
          state.measureTime = '';
          state.glucoseColor = Colors.black;
          state.ringColor = COLOR_PRIMARY;
          state.glucoseRecordData = null;
        }
        logic.update();
      },
    );
  }
}
