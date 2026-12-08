import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/doctor_service/detail/doctor_service_detail_logic.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/doctor_service/detail/doctor_service_detail_state.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/doctor_service/model/doctor_service_package.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

class DoctorServiceDetailPage extends StatefulWidget {
  const DoctorServiceDetailPage({
    super.key,
    required this.servicePackage,
    required this.accentColor,
    required this.icon,
  });

  final DoctorServicePackage servicePackage;
  final Color accentColor;
  final IconData icon;

  @override
  State<DoctorServiceDetailPage> createState() =>
      DoctorServiceDetailPageState();
}

class DoctorServiceDetailPageState extends State<DoctorServiceDetailPage> {
  late final DoctorServiceDetailLogic logic;
  late final DoctorServiceDetailState state;

  @override
  void initState() {
    super.initState();
    logic = Get.put(
      DoctorServiceDetailLogic(
        servicePackage: widget.servicePackage,
        accentColor: widget.accentColor,
        icon: widget.icon,
      ),
    );
    state = logic.state;
  }

  @override
  Widget build(BuildContext context) {
    return CommonScaffold(
      context: context,
      title: state.servicePackage.name,
      backgroundColor: Colors.white,
      elevation: 0,
      body: GetBuilder<DoctorServiceDetailLogic>(
        builder: (_) => Column(
          children: [
            Expanded(
              child: ColoredBox(
                color: const Color(0xFFF6F8FB),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildOverview(),
                      SizedBox(height: 10.w),
                      _buildServices(),
                      SizedBox(height: 16.w),
                    ],
                  ),
                ),
              ),
            ),
            _buildPurchaseBar(context),
          ],
        ),
      ),
    );
  }

  Widget _buildOverview() {
    return ColoredBox(
      color: Colors.white,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 18.w).copyWith(
          top: 18.w,
          bottom: 20.w,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  width: 44.w,
                  height: 44.w,
                  decoration: BoxDecoration(
                    // 与 AI 对话趋势图 3.9–10 达标区一致
                    color: COLOR_PRIMARY.withOpacity(0.04),
                    borderRadius: BorderRadius.circular(7.w),
                  ),
                  child: Icon(
                    state.icon,
                    color: state.accentColor,
                    size: 25.w,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.servicePackage.name,
                        style: TextStyle(
                          fontSize: 16.w,
                          color: COLOR_131B2E,
                          height: 1.25,
                        ),
                      ),
                      SizedBox(height: 5.w),
                      SizedBox(
                        width: double.infinity,
                        height: 18.w,
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '管理周期：${state.servicePackage.managementCycle}',
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_13,
                                color: COLOR_6B7280,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 12.w),
                Flexible(
                  flex: 1,
                  child: SizedBox(
                    height: 32.w,
                    child: Align(
                      alignment: Alignment.bottomRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '¥${state.servicePackage.priceYuan}',
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 15.w,
                            color: COLOR_131B2E,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 18.w),
            Text(
              state.servicePackage.goal,
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_15,
                color: COLOR_313849,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildServices() {
    return _DetailSection(
      title: '服务内容',
      icon: Icons.fact_check_outlined,
      child: Column(
        children: List.generate(state.servicePackage.services.length, (index) {
          return Padding(
            padding: EdgeInsets.only(
              bottom:
                  index == state.servicePackage.services.length - 1 ? 0 : 16.w,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 25.w,
                  height: 25.w,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    // 与 AI 对话趋势图 3.9–10 达标区一致
                    color: COLOR_PRIMARY.withOpacity(0.04),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${index + 1}',
                    style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_12,
                      color: state.accentColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                SizedBox(width: 11.w),
                Expanded(
                  child: Text(
                    state.servicePackage.services[index],
                    style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_15,
                      color: COLOR_313849,
                      height: 1.6,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildPurchaseBar(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 10.w, 16.w, 60.w),
      // decoration: const BoxDecoration(
      //   color: Colors.white,
      //   border: Border(top: BorderSide(color: Color(0xFFE8ECF2))),
      // ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 48.w,
          child: CommonStyleButton(
            style: CommonButtonStyles.mainButtonStyle,
            onPressed: logic.purchase,
            child: Text(
              '立即购买  ¥${state.servicePackage.priceYuan}',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 18.w).copyWith(
          top: 18.w,
          bottom: 20.w,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20.w, color: COLOR_PRIMARY),
                SizedBox(width: 8.w),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_131B2E,
                  ),
                ),
              ],
            ),
            SizedBox(height: 14.w),
            child,
          ],
        ),
      ),
    );
  }
}
