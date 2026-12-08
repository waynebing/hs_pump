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

class DepartmentSelectPage extends StatefulWidget {
  const DepartmentSelectPage({super.key});

  @override
  State<DepartmentSelectPage> createState() => _DepartmentSelectPageState();
}

class _DepartmentSelectPageState extends State<DepartmentSelectPage> {
  final HospitalLinkLogic logic = Get.find<HospitalLinkLogic>();
  final HospitalLinkState state = Get.find<HospitalLinkLogic>().state;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      logic.loadDepartments(refresh: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return CommonCustomScaffold(
      context: context,
      title: '选择科室',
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
          final hospital = state.selectedHospital;
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: 18.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: 10.w),
                _SelectedHospitalCard(hospitalName: hospital?.name ?? ''),
                SizedBox(height: 14.w),
                HospitalLinkSearchBox(
                  controller: state.departmentSearchController,
                  hintText: '搜索科室名称',
                  onChanged: logic.searchDepartments,
                ),
                SizedBox(height: 14.w),
                const HospitalLinkStepText(departmentSelected: true),
                SizedBox(height: 10.w),
                Expanded(
                  child: SmartRefresher(
                    controller: state.departmentRefreshController,
                    enablePullDown: true,
                    enablePullUp: false,
                    onRefresh: () => logic.loadDepartments(refresh: true),
                    onLoading: logic.loadMoreDepartments,
                    child: state.departments.isEmpty &&
                            !state.loadingDepartments
                        ? const HospitalLinkEmpty(text: '暂无科室')
                        : ListView.builder(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: EdgeInsets.only(
                              bottom:
                                  MediaQuery.of(context).padding.bottom + 16.w,
                            ),
                            itemCount: state.departments.length,
                            itemBuilder: (context, index) {
                              return _DepartmentCard(
                                department: state.departments[index],
                                onTap: () => logic
                                    .selectDepartment(state.departments[index]),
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

class _SelectedHospitalCard extends StatelessWidget {
  const _SelectedHospitalCard({required this.hospitalName});

  final String hospitalName;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.w),
      decoration: BoxDecoration(
        color: COLOR_F7F7F7,
        borderRadius: BorderRadius.circular(12.w),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '已选医院',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_12,
              color: COLOR_PRIMARY,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 10.w),
          Text(
            hospitalName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: COLOR_242424,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _DepartmentCard extends StatelessWidget {
  const _DepartmentCard({
    required this.department,
    required this.onTap,
  });

  final HospitalLinkDepartment department;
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
                department.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_16,
                  color: COLOR_242424,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const HospitalLinkCardArrow(),
          ],
        ),
      ),
    );
  }
}
