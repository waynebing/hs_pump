import 'dart:developer';

import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/entity/chat_list_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';

import 'ai_health_logic.dart';
import 'ai_health_state.dart';

//AI健康页面
class AIHealthPage extends StatefulWidget {
  const AIHealthPage({super.key});

  @override
  AIHealthPageState createState() => AIHealthPageState();
}

class AIHealthPageState extends State<AIHealthPage>
    with AutomaticKeepAliveClientMixin {
  final AIHealthLogic logic = Get.put(AIHealthLogic());
  final AIHealthState state = Get.find<AIHealthLogic>().state;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return CommonNoAppBarScaffold(
        context: context, backgroundColor: Colors.white, body: _buildWidget());
  }

  Widget _buildWidget() {
    return Column(
      children: [
        SizedBox(
          height: 50.w,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(ImageConfig.iconeCare,width: 82.w,height: 32.w)
            ],
          ),
        ),
        Expanded(child: _buildListView()),
      ],
    );
  }

  Widget _buildListView() {
    return GetBuilder<AIHealthLogic>(builder: (logic) {
      return SmartRefresher(
        controller: logic.refreshController,
        enablePullUp: state.enablePullUp,
        enablePullDown: true,
        onRefresh: logic.refreshList,
        onLoading: logic.loadMore,
        child: _buildList(),
      );
    });
  }

  Widget _buildList() {
    return ListView.builder(
      itemBuilder: (BuildContext context, int index) {
        return InkWell(
          onTap: () {
            if (state.chatList[index].type == ChatItemType.weeklyReport) {
              if(state.recentReport != null) {
                Get.toNamed(Routes.HEALTH_WEEKLY_DETAILS_PAGE, arguments: state.recentReport?.id);
              } else {
                Get.toNamed(Routes.HEALTH_WEEKLY_HISTORY_PAGE);
              }
            } else if (state.chatList[index].type == ChatItemType.aiAssistant) {
              Get.toNamed(Routes.AI_ASSISTANT_PAGE);
            }
          },
          child: SizedBox(
            width: double.infinity,
            height: 80.w,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(width: 20.w),
                      _buildImageWidget(state.chatList[index].type),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(
                              children: [
                                Text(
                                  state.chatList[index].title ?? '',
                                  style: TextStyle(
                                      fontSize: CommonTextStyles.TEXT_SIZE_16,
                                      fontWeight: FontWeight.w600,
                                      color: COLOR_131B2E),
                                ),
                                Spacer(),
                                Text(
                                  state.chatList[index].time ?? '',
                                  style: TextStyle(
                                      fontSize: CommonTextStyles.TEXT_SIZE_12,
                                      color: COLOR_9CA3AF),
                                ),
                              ],
                            ),
                            SizedBox(height: 4.w),
                            Text(
                              state.chatList[index].content ?? '',
                              style: TextStyle(
                                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                                  color: COLOR_9CA3AF),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 20.w),
                    ],
                  ),
                ),
                Container(color: COLOR_F4F7FC,margin: EdgeInsets.only(left: 82.w,right: 20.w),height: 1.w)
              ],
            ),
          ),
        );
      },
      itemCount: state.chatList.length,
    );
  }

  Widget _buildImageWidget(ChatItemType? type) {
    if (type == ChatItemType.weeklyReport) {
      return Image.asset(
        ImageConfig.iconWeeklyReport,
        width: 50.w,
        height: 50.w,
      );
    } else if (type == ChatItemType.aiAssistant) {
      return Image.asset(
        ImageConfig.iconCareAssistant,
        width: 50.w,
        height: 50.w,
      );
    } else {
      return Image.asset(
        ImageConfig.imgAvatar,
        width: 50.w,
        height: 50.w,
        color: COLOR_PAGE_BACKGROUND,
      );
    }
  }
}
