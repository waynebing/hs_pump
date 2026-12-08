import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'hospital_link_bound_logic.dart';
import 'hospital_link_bound_state.dart';
import 'hospital_link_widgets.dart';

/// 已绑定医院信息页：回填关联信息，提供重新扫码/手动添加入口。
class HospitalLinkBoundPage extends StatelessWidget {
  const HospitalLinkBoundPage({super.key});

  @override
  Widget build(BuildContext context) {
    final HospitalLinkBoundLogic logic = Get.put(HospitalLinkBoundLogic());
    final HospitalLinkBoundState state = logic.state;
    final bottomSafeHeight = MediaQuery.of(context).padding.bottom;

    return CommonCustomScaffold(
      context: context,
      title: '关联医院',
      titleColor: COLOR_242424,
      navBackgroundColor: Colors.white,
      leftImage: Image.asset(
        ImageConfig.pageBack,
        height: 18.w,
        width: 18.w,
      ),
      leftImageColor: COLOR_242424,
      pageBackgroundColor: Colors.white,
      body: GetBuilder<HospitalLinkBoundLogic>(
        builder: (_) {
          final items = state.visibleItems;
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: 18.w),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        SizedBox(height: 24.w),
                        if (items.isNotEmpty) _BoundSummary(items: items),
                        SizedBox(height: 32.w),
                      ],
                    ),
                  ),
                ),
                _BottomActions(
                  onScan: logic.goScanLink,
                  onManual: logic.goManualLink,
                ),
                SizedBox(height: bottomSafeHeight + 24.w),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BoundSummary extends StatelessWidget {
  const _BoundSummary({required this.items});

  final List<HospitalLinkBoundItem> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w),
      decoration: BoxDecoration(
        color: COLOR_F7F7F7,
        borderRadius: BorderRadius.circular(12.w),
      ),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) const _DividerLine(),
            _SummaryItem(label: items[i].label, value: items[i].value),
          ],
        ],
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48.w,
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_14,
              color: COLOR_666666,
            ),
          ),
          SizedBox(width: 20.w),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_14,
                color: COLOR_242424,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DividerLine extends StatelessWidget {
  const _DividerLine();

  @override
  Widget build(BuildContext context) {
    return Container(height: 1, color: COLOR_EAEAEA);
  }
}

class _BottomActions extends StatelessWidget {
  const _BottomActions({
    required this.onScan,
    required this.onManual,
  });

  final VoidCallback onScan;
  final VoidCallback onManual;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: HospitalLinkPrimaryButton(
            text: '扫码关联',
            onTap: onScan,
          ),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: HospitalLinkOutlineButton(
            text: '手动添加',
            onTap: onManual,
          ),
        ),
      ],
    );
  }
}
