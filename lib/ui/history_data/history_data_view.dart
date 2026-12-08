import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';

import 'history_data_logic.dart';
import 'history_data_state.dart';

class HistoryDataPage extends StatefulWidget {
  HistoryDataPage({Key? key}) : super(key: key);

  @override
  _HistoryDataState createState() {
    return _HistoryDataState();
  }
}

class _HistoryDataState extends State<HistoryDataPage>
    with AutomaticKeepAliveClientMixin {

  final HistoryDataLogic logic = Get.put(HistoryDataLogic());
  final HistoryDataState state = Get.find<HistoryDataLogic>().state;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return GetBuilder<HistoryDataLogic>(builder: (logic) {
      return _buildWidget();
    });
  }

  Widget _buildWidget() {
    if (state.mCgmDataList.isEmpty)
    {
      return _emptyWidget();
    }
    return Column(
      children: [
        Container(
          color: Colors.white,
          height: 60.w,
          child: Row(
            children: [
              Expanded(
                flex: 8,
                child: Container(
                  alignment: Alignment.center,
                  child: Text(
                    '血糖ID',
                    style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_16,
                        color: COLOR_666666),
                  ),
                ),
              ),
              Expanded(
                flex: 10,
                child: Container(
                  alignment: Alignment.center,
                  child: Text(
                    '测量时间',
                    style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_16,
                        color: COLOR_666666),
                  ),
                ),
              ),
              Expanded(
                flex: 10,
                child: Container(
                  alignment: Alignment.center,
                  child: Text(
                    '测量值(mmol/L)',
                    style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_16,
                        color: COLOR_666666),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SmartRefresher(
            controller: logic.refreshController,
            enablePullUp: state.enablePullUp,
            enablePullDown: true,
            onRefresh: logic.refreshList,
            onLoading: logic.loadMore,
            physics: BouncingScrollPhysics(),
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
              Expanded(
                flex: 6,
                child: Container(
                  alignment: Alignment.center,
                  child: Text(
                    logic.parseIndex(index),
                    style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_15,
                        color: COLOR_666666),
                  ),
                ),
              ),
              Expanded(
                flex: 10,
                child: Container(
                  alignment: Alignment.center,
                  child: Text(
                    MyDateUtil.formatyMdHm(
                        state.mCgmDataList[index].measureTime ?? ''),
                    style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_16,
                        color: COLOR_666666),
                  ),
                ),
              ),
              Expanded(
                flex: 6,
                child: Container(
                  alignment: Alignment.center,
                  child: Text(
                    logic.parseMeasureValue(index),
                    style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_16,
                        color: COLOR_333333),
                  ),
                ),
              ),
            ],
          ),
        );
      },
      itemCount: state.mCgmDataList.length,
    );
  }

  Widget _emptyWidget() {
    return Column(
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
    );
  }

  @override
  bool get wantKeepAlive => true;
}
