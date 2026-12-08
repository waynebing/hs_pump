import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/common_widget/circle_score_progress.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';

import 'health_weekly_history_logic.dart';
import 'health_weekly_history_state.dart';

class HealthWeeklyHistoryPage extends StatefulWidget {
  const HealthWeeklyHistoryPage({super.key});

  @override
  State<StatefulWidget> createState() {
    return HealthWeeklyHistoryPageState();
  }
}

class HealthWeeklyHistoryPageState extends State<HealthWeeklyHistoryPage> {
  final HealthWeeklyHistoryLogic logic = Get.put(HealthWeeklyHistoryLogic());
  final HealthWeeklyHistoryState state = Get.find<HealthWeeklyHistoryLogic>().state;

  @override
  Widget build(BuildContext context) {
    return CommonCustomScaffold(
      context: context,
      title: '历史周报',
      titleColor: COLOR_242424,
      navBackgroundColor: COLOR_F2F1FF,
      leftImage: Image.asset(
        ImageConfig.pageBack,
        height: 18.w,
        width: 18.w,
      ),
      leftImageColor: COLOR_242424,
      pageBackgroundColor: COLOR_F2F1FF,
      body: GetBuilder<HealthWeeklyHistoryLogic>(builder: (logic) {
        return _buildBodyWidget();
      }),
    );
  }

  Widget _buildBodyWidget() {
    if (state.mWeeklyReportList.isEmpty) {
      return _emptyWidget();
    } else {
      return SmartRefresher(
        controller: logic.refreshController,
        enablePullUp: state.enablePullUp,
        enablePullDown: true,
        onRefresh: logic.refreshList,
        onLoading: logic.loadMore,
        physics: BouncingScrollPhysics(),
        child: _buildListWidget(),
      );
    }
  }

  Widget _buildListWidget() {
    return ListView.builder(
      itemBuilder: (BuildContext context, int index) {
        return Container(
          width: double.infinity,
          height: 72.w,
          decoration: BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(16.w)),
              gradient: LinearGradient(
                colors: [
                  COLOR_80FFFFFF,
                  Colors.white,
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              border: Border.all(color: Colors.white, width: 2)
          ),
          margin: EdgeInsets.only(
              top: index == 0 ? 30.w : 12.w, left: 16.w, right: 16.w, bottom: index == state.mWeeklyReportList.length -1 ? 30.w : 0),
          child: InkWell(
            borderRadius: BorderRadius.all(Radius.circular(16.w)),
            onTap: () {
              Get.offNamed(Routes.HEALTH_WEEKLY_DETAILS_PAGE, arguments: state.mWeeklyReportList[index].id);
            },
            child: Row(
              children: [
                SizedBox(width: 20.w),
                SizedBox(
                  width: 36.w,
                  height: 36.w,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircleScoreProgress(
                          score: (state.mWeeklyReportList[index].score ?? 0).toDouble(),
                          width: 36.w,
                          strokeWidth: 4.w),
                      Text(
                        '${state.mWeeklyReportList[index].score ?? 0}',
                        style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_16,
                            color: COLOR_313849,
                            fontWeight: FontWeight.w600),
                      )
                    ],
                  ),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${logic.getRelativeTime(state.mWeeklyReportList[index].periodStart)}血糖周报',
                        style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_14,
                            color: COLOR_313849),
                      ),
                      SizedBox(height: 4.w),
                      Text(
                        logic.formatPeriodDate(state.mWeeklyReportList[index].periodStart,state.mWeeklyReportList[index].periodEnd),
                        style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_12,
                            color: COLOR_9CA3AF),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 56.w,
                  height: 24.w,
                  alignment: Alignment.center,
                  margin: EdgeInsets.only(right: 20.w),
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.all(Radius.circular(12.w)),
                      color: Colors.white,
                      border: Border.all(color: COLOR_7164F0, width: 1)),
                  child: Text(
                    '查看',
                    style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_12,
                        color: COLOR_7164F0),
                  ),
                ),
              ],
            ),
          ),
        );
      },
      itemCount: state.mWeeklyReportList.length,
    );
  }

  Widget _emptyWidget() {
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(height: 150.w),
          Image.asset(
            ImageConfig.glucose_empty,
            width: 80.w,
            height: 80.w,
          ),
          SizedBox(height: 10.w),
          Text(
            state.tipStr,
            style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16, color: COLOR_878787),
          )
        ],
      ),
    );
  }
}
