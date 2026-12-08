import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/doctor_service/list/doctor_service_logic.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/doctor_service/list/doctor_service_state.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/doctor_service/model/doctor_service_package.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

class DoctorServicePage extends StatefulWidget {
  const DoctorServicePage({super.key});

  @override
  State<DoctorServicePage> createState() => DoctorServicePageState();
}

class DoctorServicePageState extends State<DoctorServicePage> {
  final DoctorServiceLogic logic = Get.put(DoctorServiceLogic());
  final DoctorServiceState state = Get.find<DoctorServiceLogic>().state;

  @override
  Widget build(BuildContext context) {
    return CommonScaffold(
      context: context,
      title: '医生服务',
      backgroundColor: Colors.white,
      elevation: 0,
      body: GetBuilder<DoctorServiceLogic>(
        builder: (_) => ColoredBox(
          color: const Color(0xFFF6F8FB),
          child: ListView.separated(
            padding: EdgeInsets.symmetric(horizontal: 16.w).copyWith(
              top: 16.w,
              bottom: 28.w,
            ),
            itemCount: state.packages.length,
            separatorBuilder: (_, __) => SizedBox(height: 12.w),
            itemBuilder: (context, index) {
              return _ServicePackageCard(
                servicePackage: state.packages[index],
                accentColor: state.accentColorAt(index),
                icon: state.iconAt(index),
                onTap: () => logic.openDetail(index),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ServicePackageCard extends StatelessWidget {
  const _ServicePackageCard({
    required this.servicePackage,
    required this.accentColor,
    required this.icon,
    required this.onTap,
  });

  final DoctorServicePackage servicePackage;
  final Color accentColor;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8.w),
        border: Border.all(color: const Color(0xFFE8ECF2)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(8.w),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          highlightColor: Colors.transparent,
          splashColor: Colors.transparent,
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 0.w, vertical: 16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.only(left: 16.w, right: 12.w),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 42.w,
                        height: 42.w,
                        decoration: BoxDecoration(
                          // 与 AI 对话趋势图 3.9–10 达标区一致
                          color: COLOR_PRIMARY.withOpacity(0.04),
                          borderRadius: BorderRadius.circular(7.w),
                        ),
                        child: Icon(icon, color: accentColor, size: 23.w),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: double.infinity,
                              height: 22.w,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    flex: 4,
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          servicePackage.name,
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontSize: 16.w,
                                            color: COLOR_131B2E,
                                            height: 1.25,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 8.w),
                                  Flexible(
                                    flex: 1,
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          '¥${servicePackage.priceYuan}',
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
                                  SizedBox(width: 8.w),
                                  Icon(
                                    Icons.arrow_forward_ios_rounded,
                                    size: 18.w,
                                    color: COLOR_9CA3AF,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: 6.w),
                            Row(
                              children: [
                                Icon(
                                  Icons.schedule_outlined,
                                  size: 15.w,
                                  color: COLOR_6B7280,
                                ),
                                SizedBox(width: 4.w),
                                Expanded(
                                  child: SizedBox(
                                    height: 18.w,
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          '管理周期：${servicePackage.managementCycle}',
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontSize:
                                                CommonTextStyles.TEXT_SIZE_13,
                                            color: COLOR_6B7280,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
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
        ),
      ),
    );
  }
}
