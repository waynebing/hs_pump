import 'dart:async';

import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/common_styles.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/basal_setting/utouch_basal_setting_page.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/bolus_setting/utouch_bolus_setting_page.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/utouch_insulin_pump_chart.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/utouch_insulin_pump_logic.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/utouch_insulin_pump_state.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// PageView 懒构建子页时，须提前注册 Logic，否则泵同步完成后的刷新事件无人接收。
void registerUtouchInsulinPumpLogicIfNeeded() {
  if (!Get.isRegistered<UtouchInsulinPumpLogic>()) {
    Get.put(UtouchInsulinPumpLogic());
  }
}

/// 联影 uAP_550S 蓝牙胰岛素泵数据页。
class UtouchInsulinPumpPage extends StatefulWidget {
  const UtouchInsulinPumpPage({super.key});

  @override
  State<UtouchInsulinPumpPage> createState() => _UtouchInsulinPumpPageState();
}

class _UtouchInsulinPumpPageState extends State<UtouchInsulinPumpPage> {
  late final UtouchInsulinPumpLogic logic;
  late final UtouchInsulinPumpState state;

  @override
  void initState() {
    super.initState();
    registerUtouchInsulinPumpLogicIfNeeded();
    logic = Get.find<UtouchInsulinPumpLogic>();
    state = logic.state;
    // 仅刷新本地展示。勿在此处 startIfPendingNeeded：
    // 数据页在 IndexedStack 中常驻，输入 SN 占位后新建本页时 initState 会立刻执行，
    // 导致还在「我的设备」就弹出配对码弹窗。搜连改由进入泵 Tab 时触发。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(logic.refreshLocalDisplay());
    });
  }

  @override
  void dispose() {
    logic.onPageHidden();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<UtouchInsulinPumpLogic>(builder: (_) {
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _deviceHeader(),
            _statsGrid(),
            _actionButtons(),
            _combinedChartCard(),
          ],
        ),
      );
    });
  }

  Widget _deviceHeader() {
    final warn = logic.parseWarnText();
    final labelStyle = TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_14,
      color: COLOR_666666,
    );
    final valueStyle = TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_14,
      color: Colors.black,
    );
    return Padding(
      padding: EdgeInsets.only(left: 12.w, top: 6.w, right: 12.w),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              height: 29.w,
              child: Row(
                children: [
                  Image.asset(
                    state.bleConnected
                        ? ImageConfig.bluetoothConnected
                        : ImageConfig.bluetoothDisconnected,
                    width: 16.w,
                    height: 16.w,
                  ),
                  SizedBox(width: 4.w),
                  Text(logic.deviceDisplayName(), style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_666666,
                  )),
                  const Spacer(),
                  if (warn.isNotEmpty) _alarmBadge(warn, urgent: logic.isAlarmUrgent()),
                ],
              ),
            ),
            SizedBox(height: 11.w),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text('剩余药量: ', style: labelStyle),
                SizedBox(width: 4.w),
                Text(logic.remainingText(), style: valueStyle),
                Text('U', style: valueStyle),
                SizedBox(width: 17.w),
                Image.asset(
                  logic.batteryIconAsset(),
                  width: 12.w,
                  height: 16.w,
                ),
                SizedBox(width: 3.w),
                Text('电量: ', style: labelStyle),
                SizedBox(width: 4.w),
                Text('${logic.batteryText()}%', style: valueStyle),
              ],
            ),
          ],
        ),
    );
  }

  Widget _alarmBadge(String text, {required bool urgent}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.w),
      decoration: BoxDecoration(
        color: Color(urgent ? 0x2CFF9090 : 0xFFFFF4DB),
        borderRadius: BorderRadius.circular(10.w),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            urgent ? ImageConfig.imgPumpWarn : ImageConfig.imgPumpAlert,
            width: 14.w,
            height: 13.w,
          ),
          SizedBox(width: 4.w),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 160.w),
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_12,
                color: urgent ? COLOR_E93C3C : const Color(0xFFFFA304),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statsGrid() {
    return Container(
      margin: EdgeInsets.only(top: 10.w, bottom: 21.w, left: 12.w, right: 12.w),
      child: Column(
        children: [
          Divider(height: 1.w, thickness: 1, color: COLOR_E5E5E5),
          SizedBox(
            height: 103.w,
            width: double.infinity,
            child: Row(
              children: [
                Expanded(
                    child: _statCell(
                      value: logic.basalRateText(),
                      unit: 'U/h',
                      label: '当前基础率',
                    )),
                Container(height: 70.w, width: 1.w,color: COLOR_E5E5E5),
                Expanded(
                    child: _statCell(
                      value: logic.lastBolusText(),
                      unit: 'U',
                      label: '最近大剂量',
                      bottomHint: logic.lastBolusTimeText(),
                    )),
              ],
            ),
          ),
          Divider(height: 1.w, thickness: 1, color: COLOR_E5E5E5),
        ],
      ),
    );
  }

  Widget _statCell({
    required String value,
    required String label,
    String unit = '',
    String bottomHint = '',
  }) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(height: 15.w),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_30,
                  color: Colors.black,
                  height: 1.0,
                ),
              ),
              SizedBox(width: 4.w),
              Text(
                unit,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                  color: COLOR_999999,
                  height: 1.0,
                ),
              ),
            ],
          ),
          SizedBox(height: 5.w),
          Text(
            label,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: COLOR_666666,
            ),
          ),
          SizedBox(height: 5.w),
          Text(
            bottomHint,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_12,
              color: COLOR_999999,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButtons() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12.w),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // _actionButton(
          //   image: logic.isPumpPaused() ? ImageConfig.imgStartPump : ImageConfig.imgPausePump,
          //   label: logic.isPumpPaused() ? '恢复泵' : '暂停泵',
          //   onTap: logic.togglePumpInfusion,
          // ),
          _actionButton(
            image: ImageConfig.imgBasalPump,
            label: '基础率',
            onTap: () => Get.to(() => const UtouchBasalSettingPage()),
          ),
          SizedBox(width: 50.w),
          _actionButton(
            image: ImageConfig.imgBolusPump,
            label: '大剂量',
            onTap: () => Get.to(() => const UtouchBolusSettingPage()),
          ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required String image,
    required String label,
    required VoidCallback onTap,
  }) {
    return _PumpActionPressable(
      onTap: onTap,
      child: Container(
        width: 110.w,
        height: 40.w,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10.w),
          border: Border.all(
            color: COLOR_0267F3.withValues(alpha: 0.4),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(image, width: 14.w, height: 14.w),
            SizedBox(width: 5.w),
            Text(label, style: CommonStyles().getDialogConfirmStyle()),
          ],
        ),
      ),
    );
  }

  Widget _combinedChartCard() {
    return Container(
      margin: EdgeInsets.fromLTRB(12.w, 21.w, 12.w, 0),
      padding: EdgeInsets.fromLTRB(15.w, 0.w, 15.w, 0.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8.w),
        boxShadow: cardBoxShadows(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '胰岛素与血糖图谱',
                style: TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_16, color: Colors.black),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => Get.toNamed(Routes.UTOUCH_INSULIN_RECORD_PAGE),
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(12.w, 18.w, 0, 18.w),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '更多数据',
                        style: TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_14, color: COLOR_666666),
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
          _chartHourSelector(),
          SizedBox(height: 20.w),
          _chartPlotArea(),
        ],
      ),
    );
  }

  static const double _chartHeight = 200;

  Widget _chartHourSelector() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (int i = 0; i < UtouchInsulinPumpLogic.chartHourOptions.length; i++) ...[
          if (i > 0) SizedBox(width: 15.w),
          _chartHourItem(UtouchInsulinPumpLogic.chartHourOptions[i]),
        ],
      ],
    );
  }

  Widget _chartHourItem(int hours) {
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
              : Border.all(color: COLOR_0267F3.withValues(alpha: 0.4), width: 1),
        ),
        child: Text(
          '$hours小时',
          style: CommonStyles().getChartHourStyle(isSelected),
        ),
      ),
    );
  }

  Widget _chartPlotArea() {
    final unitStyle = TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_10,
      color: COLOR_666666,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text('(mmol/L)', style: unitStyle),
            ),
            Expanded(child: _latestGlucoseHeader()),
            Text('(U)', style: unitStyle),
          ],
        ),
        SizedBox(height: 4.w),
        SizedBox(
          height: _chartHeight.w,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              LineChart(logic.chart.chartBackgroundLineChart()),
              LineChart(logic.chart.basalLineChart()),
              LineChart(logic.chart.glucoseLineChart()),
              LineChart(logic.chart.bolusLineChart()),
              logic.chart.bolusDoseLabelsLayer(),
            ],
          ),
        ),
        SizedBox(height: 10.w),
        Align(
          alignment: Alignment.centerRight,
          child: _chartLegend(),
        ),
        SizedBox(height: 15.w),
      ],
    );
  }

  Widget _latestGlucoseHeader() {
    if (!logic.shouldShowLatestGlucose()) {
      return const SizedBox.shrink();
    }
    final timeAgo = logic.latestGlucoseTimeAgoText();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          '最新血糖：',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_14,
            color: COLOR_666666,
          ),
        ),
        Text(
          logic.latestGlucoseText(),
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_24,
            color: Colors.black,
          ),
        ),
        SizedBox(width: 2.w),
        Text(
          'mmol/L',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_10,
            color: COLOR_999999,
          ),
        ),
        if (timeAgo.isNotEmpty) ...[
          SizedBox(width: 4.w),
          Text(
            timeAgo,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_12,
              color: COLOR_666666,
            ),
          ),
        ],
      ],
    );
  }

  Widget _chartLegend() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _legendDot(
          activeColor: COLOR_PRIMARY,
          label: '血糖',
          visible: state.showGlucoseChart,
          onTap: logic.toggleGlucoseChartVisible,
        ),
        SizedBox(width: 24.w),
        _legendDot(
          activeColor: UtouchInsulinPumpChart.basalColor,
          label: '基础率',
          visible: state.showBasalChart,
          onTap: logic.toggleBasalChartVisible,
        ),
        SizedBox(width: 24.w),
        _legendDot(
          activeColor: UtouchInsulinPumpChart.bolusColor,
          label: '大剂量',
          visible: state.showBolusChart,
          onTap: logic.toggleBolusChartVisible,
        ),
      ],
    );
  }

  Widget _legendDot({
    required Color activeColor,
    required String label,
    required bool visible,
    required VoidCallback onTap,
  }) {
    final color = visible ? activeColor : COLOR_999999;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6.w,
            height: 6.w,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          SizedBox(width: 4.w),
          Text(
            label,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_12,
              color: visible ? COLOR_666666 : COLOR_999999,
            ),
          ),
        ],
      ),
    );
  }
}

/// 按压缩放透明度反馈，不走 Material Ink，避免从设置页返回时灰影闪一下。
class _PumpActionPressable extends StatefulWidget {
  const _PumpActionPressable({
    required this.onTap,
    required this.child,
  });

  final VoidCallback onTap;
  final Widget child;

  @override
  State<_PumpActionPressable> createState() => _PumpActionPressableState();
}

class _PumpActionPressableState extends State<_PumpActionPressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: () {
        _setPressed(false);
        widget.onTap();
      },
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 80),
        opacity: _pressed ? 0.55 : 1.0,
        child: widget.child,
      ),
    );
  }
}
