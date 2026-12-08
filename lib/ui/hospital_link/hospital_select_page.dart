import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';

import 'hospital_link_logic.dart';
import 'hospital_link_models.dart';
import 'hospital_link_state.dart';
import 'hospital_link_widgets.dart';

class HospitalSelectPage extends StatefulWidget {
  const HospitalSelectPage({super.key});

  @override
  State<HospitalSelectPage> createState() => _HospitalSelectPageState();
}

class _HospitalSelectPageState extends State<HospitalSelectPage> {
  final HospitalLinkLogic logic = Get.put(HospitalLinkLogic());
  final HospitalLinkState state = Get.find<HospitalLinkLogic>().state;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      logic.preloadDepartments();
    });
  }

  @override
  Widget build(BuildContext context) {
    return CommonCustomScaffold(
      context: context,
      title: '选择医院',
      titleColor: COLOR_242424,
      navBackgroundColor: Colors.white,
      leftImage: Image.asset(
        ImageConfig.pageBack,
        height: 18.w,
        width: 18.w,
      ),
      leftImageColor: COLOR_242424,
      pageBackgroundColor: Colors.white,
      body: GetBuilder<HospitalLinkLogic>(
        builder: (_) {
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: 18.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: 10.w),
                HospitalLinkSearchBox(
                  controller: state.hospitalSearchController,
                  hintText: '搜索医院名称',
                  onChanged: logic.searchHospitals,
                ),
                SizedBox(height: 14.w),
                const HospitalLinkStepText(departmentSelected: false),
                SizedBox(height: 10.w),
                Expanded(
                  child: SmartRefresher(
                    controller: state.hospitalRefreshController,
                    enablePullDown: true,
                    enablePullUp: false,
                    onRefresh: () => logic.loadHospitals(refresh: true),
                    onLoading: logic.loadMoreHospitals,
                    child: state.hospitals.isEmpty && !state.loadingHospitals
                        ? HospitalLinkEmpty(
                            text: state.hospitalSearched ? '暂无医院' : '请输入医院名称搜索',
                          )
                        : ListView.builder(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: EdgeInsets.only(
                              bottom:
                                  MediaQuery.of(context).padding.bottom + 16.w,
                            ),
                            itemCount: state.hospitals.length,
                            itemBuilder: (context, index) {
                              return _HospitalCard(
                                hospital: state.hospitals[index],
                                onTap: () => logic
                                    .selectHospital(state.hospitals[index]),
                              );
                            },
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HospitalCard extends StatelessWidget {
  const _HospitalCard({
    required this.hospital,
    required this.onTap,
  });

  final HospitalLinkHospital hospital;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12.w),
      onTap: onTap,
      child: Container(
        height: 60.w,
        margin: EdgeInsets.only(bottom: 12.w),
        padding: EdgeInsets.symmetric(horizontal: 14.w),
        decoration: BoxDecoration(
          color: COLOR_F7F7F7,
          borderRadius: BorderRadius.circular(12.w),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                hospital.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_16,
                  color: COLOR_242424,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            SizedBox(width: 10.w),
            const HospitalLinkCardArrow(),
          ],
        ),
      ),
    );
  }
}
