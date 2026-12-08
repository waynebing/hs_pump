import 'dart:io';

import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/channels/ble_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'biochemical_logic.dart';
import 'biochemical_state.dart';

//血脂/其他界面
class BiochemicalPage extends StatefulWidget {
  const BiochemicalPage({super.key});

  @override
  BiochemicalPageState createState() {
    return BiochemicalPageState();
  }
}

class BiochemicalPageState extends State<BiochemicalPage> with RouteAware, WidgetsBindingObserver {
  final BiochemicalLogic logic = Get.put(BiochemicalLogic());
  final BiochemicalState state = Get.find<BiochemicalLogic>().state;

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
    // if(state.isConnected == 0) {
    //   logic.stopScan();
    // }
    routeObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didPush() {
    super.didPush();
    if(logic.isIdle && !state.isBluetoothDevice) {
      logic.getBloodLipidData();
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
    return GetBuilder<BiochemicalLogic>(builder: (logic) {
      return _buildBody();
    });
  }

  Widget _buildBody() {
    return SingleChildScrollView(
      child: Column(
        children: [
          _moreDataWidget(), //手动录入,更多数据
          _bloodLipidWidget(), //血脂
          _uricAcidWidget(), //尿酸
          _bloodKetoneWidget(), //血酮
        ],
      ),
    );
  }

  //手动录入,更多数据
  Widget _moreDataWidget() {
    return Row(
      children: [
        SizedBox(width: 16.w),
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
        Visibility(visible: state.isBluetoothDevice,child: SizedBox(width: 10.w)),
        InkWell(
          highlightColor: Colors.transparent,
          splashColor: Colors.transparent,
          onTap: () {
            Get.toNamed(Routes.BIOCHEMICAL_MANUAL_PAGE);
          },
          child: Container(
            padding: EdgeInsets.only(top: 10.w, bottom: 10.w),
            child: Text(
              '手动录入 >>',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: COLOR_666666,
              ),
            ),
          ),
        ),
        Spacer(),
        InkWell(
          highlightColor: Colors.transparent,
          splashColor: Colors.transparent,
          onTap: () {
            Get.toNamed(Routes.BIOCHEMICAL_HISTORY_PAGE);
          },
          child: Container(
            margin: EdgeInsets.only(right: 8.w),
            padding: EdgeInsets.only(top: 10.w, bottom: 10.w),
            child: Text(
              '更多数据 >>',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: COLOR_666666,
              ),
            ),
          ),
        ),
      ],
    );
  }

  //血脂数据
  Widget _bloodLipidWidget() {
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
                MyDateUtil.formatyMdHm(state.lipidRecordData?.measureTime ?? ''),
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                  color: COLOR_333333,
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
            _lineWidget('总胆固醇(TC)', state.tcValue, '<5.2',
                leftAlignment: Alignment.centerRight,
                centerAlignment: Alignment.center,
                rightAlignment: CrossAxisAlignment.end,
                height: 40.w,
                leftColor: COLOR_333333,
                centerColor: state.tcColor,
                rightColor: COLOR_333333,
                leftWeight: FontWeight.w500,
                centerWeight: FontWeight.w600,
                rightWeight: FontWeight.w500,
            ),
            //甘油三酯
            _lineWidget('甘油三酯(TG)', state.tgValue, '<1.7',
                leftAlignment: Alignment.centerRight,
                centerAlignment: Alignment.center,
                rightAlignment: CrossAxisAlignment.end,
                height: 40.w,
                centerColor: state.tgColor,
                leftWeight: FontWeight.w500,
                centerWeight: FontWeight.w600,
                rightWeight: FontWeight.w500
            ),
            //高密度胆固醇
            _lineWidget('高密度胆固醇(HDL)', state.hdlValue, '≥1.0',
                leftAlignment: Alignment.centerRight,
                centerAlignment: Alignment.center,
                rightAlignment: CrossAxisAlignment.end,
                height: 40.w,
                centerColor: state.hdlColor,
                leftWeight: FontWeight.w500,
                centerWeight: FontWeight.w600,
                rightWeight: FontWeight.w500
            ),
                                                                     //低密度胆固醇
            _lineWidget('低密度胆固醇(LDL)', state.ldlValue, '<3.4',
                leftAlignment: Alignment.centerRight,
                centerAlignment: Alignment.center,
                rightAlignment: CrossAxisAlignment.end,
                height: 40.w,
                centerColor: state.ldlColor,
                leftWeight: FontWeight.w500,
                centerWeight: FontWeight.w600,
                rightWeight: FontWeight.w500
            ),
            //TC/HDL
            _lineWidget('TC/HDL', state.tcHdlValue, '',
                leftAlignment: Alignment.centerRight,
                centerAlignment: Alignment.center,
                rightAlignment: CrossAxisAlignment.end,
                height: 40.w,
                centerColor: state.tcHdlColor,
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
  Widget _uricAcidWidget() {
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
                MyDateUtil.formatyMdHm(state.uricAcidRecordData?.measureTime ?? ''),
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                  color: COLOR_333333,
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
            _lineWidget('尿酸（UA）', state.uricAcidValue, '男:208-428', rightBottomText: '女:155-357',
                leftAlignment: Alignment.centerRight,
                centerAlignment: Alignment.center,
                rightAlignment: CrossAxisAlignment.end,
                centerColor: state.uricAcidColor,
                leftWeight: FontWeight.w500,
                centerWeight: FontWeight.w600,
                rightWeight: FontWeight.w500,
            ),
          ],
        ),
      ],
    );
  }

  //血酮数据
  Widget _bloodKetoneWidget() {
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
                MyDateUtil.formatyMdHm(state.ketoneData?.measureTime ?? ''),
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                  color: COLOR_333333,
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
                '血酮（KET）', state.ketoneValue, '0.03-0.3',
                leftAlignment: Alignment.centerRight,
                centerAlignment: Alignment.center,
                rightAlignment: CrossAxisAlignment.end,
                centerColor: state.ketoneColor,
                leftWeight: FontWeight.w500,
                centerWeight: FontWeight.w600,
                rightWeight: FontWeight.w500,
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
      double? height,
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
      height: height ?? 45.w,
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
}
