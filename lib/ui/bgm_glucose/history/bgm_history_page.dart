import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';

import 'bgm_history_logic.dart';
import 'bgm_history_state.dart';

//BGM血糖历史界面
class BgmHistoryPage extends StatefulWidget {
  const BgmHistoryPage({super.key});

  @override
  State<StatefulWidget> createState() {
    return BgmHistoryPageState();
  }
}

class BgmHistoryPageState extends State<BgmHistoryPage>
    with AutomaticKeepAliveClientMixin {
  final BgmHistoryLogic logic = Get.put(BgmHistoryLogic());
  final BgmHistoryState state = Get.find<BgmHistoryLogic>().state;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return CommonCustomScaffold(
      context: context,
      title: 'BGM数据',
      navBackgroundColor: COLOR_F8F8F8,
      titleColor: COLOR_242424,
      leftImage: Image.asset(
        ImageConfig.pageBack,
        height: 18.w,
        width: 18.w,
      ),
      leftImageColor: COLOR_242424,
      pageBackgroundColor: Colors.white,
      body: GetBuilder<BgmHistoryLogic>(builder: (logic) {
        return _buildBody();
      }),
    );
  }

  Widget _buildBody() {
    if (state.mBGMDataList.isEmpty) {
      return _emptyWidget();
    }
    return Column(
      children: [
        Container(
          color: Colors.white,
          height: 60.w,
          child: Row(
            children: [
              Container(
                width: 140.w,
                alignment: Alignment.center,
                child: Text(
                  '日期',
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_16,
                      color: COLOR_666666),
                ),
              ),
              Expanded(
                child: Container(
                  alignment: Alignment.center,
                  child: Text(
                    '血糖(mmol/L)',
                    style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_16,
                        color: COLOR_666666),
                  ),
                ),
              ),
              Container(
                width: 80.w,
                alignment: Alignment.center,
                child: Text(
                  '时段',
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_16,
                      color: COLOR_666666),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SmartRefresher(
            controller: logic.refreshController,
            enablePullUp: true,
            enablePullDown: false,
            onRefresh: logic.refreshList,
            onLoading: logic.loadMore,
            child: _buildList(),
          ),
        ),
      ],
    );
  }

  Widget _buildList() {
    return ListView.builder(
      itemBuilder: (BuildContext context, int index) {
        return Container(
          width: double.infinity,
          height: 60.w,
          color: index % 2 == 1 ? Colors.white : COLOR_F8F8F8,
          child: Row(
            children: [
              Container(
                width: 160.w,
                alignment: Alignment.center,
                child: Text(
                  MyDateUtil.formatyMdHm(
                      state.mBGMDataList[index].measureTime),
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_15,
                      color: COLOR_666666),
                ),
              ),
              Expanded(
                child: Container(
                  alignment: Alignment.center,
                  child: Text(
                    logic.parseGlucoseValue(state.mBGMDataList[index].value),
                    style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_16,
                        fontWeight: FontWeight.w600,
                        color: logic.parseGlucoseColor(state.mBGMDataList[index].value,state.mBGMDataList[index].measurePeriod),
                    ),
                  ),
                ),
              ),
              Container(
                width: 80.w,
                alignment: Alignment.center,
                child: Text(
                  logic.parsePeriodName(index),
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_15,
                      color: COLOR_333333),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      },
      itemCount: state.mBGMDataList.length,
    );
  }

  Widget _emptyWidget() {
    return SizedBox(
      width: double.infinity,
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
            state.historyTip,
            style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16, color: COLOR_878787),
          )
        ],
      ),
    );
  }
}
