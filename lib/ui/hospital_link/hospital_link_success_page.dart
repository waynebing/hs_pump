import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'hospital_link_logic.dart';
import 'hospital_link_models.dart';
import 'hospital_link_state.dart';
import 'hospital_link_widgets.dart';

class HospitalLinkSuccessPage extends StatefulWidget {
  const HospitalLinkSuccessPage({super.key});

  @override
  State<HospitalLinkSuccessPage> createState() =>
      _HospitalLinkSuccessPageState();
}

class _HospitalLinkSuccessPageState extends State<HospitalLinkSuccessPage> {
  final HospitalLinkLogic logic = Get.find<HospitalLinkLogic>();
  final HospitalLinkState state = Get.find<HospitalLinkLogic>().state;

  @override
  Widget build(BuildContext context) {
    return CommonCustomScaffold(
      context: context,
      title: '关联成功',
      titleColor: COLOR_242424,
      navBackgroundColor: Colors.white,
      isShowBack: false,
      pageBackgroundColor: Colors.white,
      body: GetBuilder<HospitalLinkLogic>(
        builder: (_) {
          final data = state.formData;
          final bottomSafeHeight = MediaQuery.of(context).padding.bottom;
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: 18.w),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        SizedBox(height: 56.w),
                        _SuccessIcon(),
                        SizedBox(height: 22.w),
                        Text(
                          '关联成功',
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_24,
                            color: COLOR_242424,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        SizedBox(height: 16.w),
                        Text(
                          '已成功绑定${data?.hospital.name ?? ''}${data?.department.name ?? ''}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_14,
                            color: COLOR_666666,
                          ),
                        ),
                        SizedBox(height: 44.w),
                        _SuccessSummary(data: data),
                        SizedBox(height: 32.w),
                      ],
                    ),
                  ),
                ),
                HospitalLinkPrimaryButton(
                  text: '返回我的',
                  onTap: logic.backToMine,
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

class _SuccessIcon extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 78.w,
      height: 78.w,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: COLOR_E8F1FF,
        borderRadius: BorderRadius.circular(39.w),
      ),
      child: Image.asset(
        ImageConfig.icon_bind_success,
        width: 40.w,
        height: 40.w,
      ),
    );
  }
}

class _SuccessSummary extends StatelessWidget {
  const _SuccessSummary({required this.data});

  final HospitalLinkFormData? data;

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
          _SummaryItem(label: '医院', value: data?.hospital.name ?? ''),
          const _DividerLine(),
          _SummaryItem(label: '科室', value: data?.department.name ?? ''),
          const _DividerLine(),
          _SummaryItem(label: '手机号', value: data?.mobile ?? ''),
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
