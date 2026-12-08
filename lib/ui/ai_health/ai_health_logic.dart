import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/entity/chat_list_item.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/ai_login_coordinator.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';

import 'ai_health_state.dart';

class AIHealthLogic extends BaseGetxController {
  final AIHealthState state = AIHealthState();
  final String TAG = 'AIHealthLogic';

  int pageSize = 10;
  int page = 1;
  var refreshController = RefreshController();

  @override
  void onInit() {
    super.onInit();
    ChatListItem item = ChatListItem();
    item.title = '小e助手';
    item.content = '有什么健康问题，小e帮您解答 ~';
    item.time = MyDateUtil.dateToHM(MyDateUtil.formatyDateMdHmss(DateTime.now()));
    item.type = ChatItemType.aiAssistant;
    state.chatList.add(item);

    ChatListItem reportItem = ChatListItem();
    reportItem.title = '血糖周报';
    String startTime = state.recentReport?.periodStart ?? '';
    String endTime = state.recentReport?.periodEnd ?? '';
    reportItem.content = _formatPeriodDate(startTime,endTime);
    reportItem.time = MyDateUtil.formatyMdHmSlash(MyDateUtil.formatyDateMdHmss(DateTime.now()));
    reportItem.type = ChatItemType.weeklyReport;
    state.chatList.add(reportItem);
  }

  @override
  void onReady() {
    super.onReady();
    getHealthWeekly(true);
    EventBus().on(EventBusName.LOGIN_REFRESH_AI_HEALTH, _refreshView);
  }

  @override
  void onClose() {
    refreshController.dispose();
    EventBus().off(EventBusName.LOGIN_REFRESH_AI_HEALTH, _refreshView);
    super.onClose();
  }

  //登录后刷新界面
  Future _refreshView(arg) async {
    final bool aiOk = await AiLoginCoordinator.instance.ensureAiLoggedIn();
    if (aiOk) {
      getHealthWeekly(true);
    } else {
      _clearWeeklyReport();
    }
  }

  void _clearWeeklyReport() {
    state.recentReport = null;
    for (var reportItem in state.chatList) {
      if (reportItem.type == ChatItemType.weeklyReport) {
        reportItem.content = '';
        reportItem.time = MyDateUtil.formatyMdHmSlash(
            MyDateUtil.formatyDateMdHmss(DateTime.now()));
        reportItem.type = ChatItemType.weeklyReport;
        break;
      }
    }
    update();
  }

  Future<void> getHealthWeekly(bool isRefresh) async {
    if (!await LoginUtils.isLogin()) {
      if (isRefresh) {
        refreshController.refreshCompleted(resetFooterState: true);
      }
      return;
    }
    if (!await AiLoginCoordinator.instance.ensureAiLoggedIn()) {
      if (isRefresh) {
        refreshController.refreshCompleted(resetFooterState: true);
      }
      return;
    }
    setBusy();
    state.reportsEntity = await HttpRequestManager().getReportsList('$page', '$pageSize');
    setIdle();
    if(state.reportsEntity != null && (state.reportsEntity?.total ?? 0) > 0) {
      if(state.reportsEntity?.items != null && (state.reportsEntity?.items?.length ?? 0) > 0) {
        state.recentReport = state.reportsEntity?.items?[0];
        for (var reportItem in state.chatList) {
          if(reportItem.type == ChatItemType.weeklyReport) {
            String startTime = state.recentReport?.periodStart ?? '';
            String endTime = state.recentReport?.periodEnd ?? '';
            reportItem.content = _formatPeriodDate(startTime,endTime);
            reportItem.time = MyDateUtil.formatyMdHmSlash(MyDateUtil.formatStryMdHmss(state.recentReport?.createTime ?? ''));
            reportItem.type = ChatItemType.weeklyReport;
            break;
          }
        }
      }
    }
    if(isRefresh) {
      refreshController.refreshCompleted(resetFooterState: true);
      // if((state.reportsEntity?.total ?? 0) <= page * pageSize) {
      //   state.enablePullUp = false;
      // } else {
      //   state.enablePullUp = true;
      //   refreshController.loadComplete();
      // }
    } else {
      // if((state.reportsEntity?.total ?? 0) <= page * pageSize) {
      //   state.enablePullUp = false;
      //   refreshController.loadComplete();
      // } else {
      //   state.enablePullUp = true;
      //   refreshController.loadComplete();
      // }
    }
    update();
  }

  String _formatPeriodDate(String startTime, String endTime) {
    if(startTime.isEmpty || endTime.isEmpty) {
      return '';
    }
    try {
      DateTime start = DateTime.parse(startTime);
      DateTime end = DateTime.parse(endTime);
      String startFormatted = '${start.month.toString().padLeft(2, '0')}.${start.day.toString().padLeft(2, '0')}';
      String endFormatted = '${end.month.toString().padLeft(2, '0')}.${end.day.toString().padLeft(2, '0')}';
      return '您的血糖周报($startFormatted-$endFormatted日)已送达~';
    } catch (e) {
      LogUtil().logD(tag: TAG, msg: 'formatPeriodDate error : $e');
      return '';
    }
  }



  Future refreshList() async {
    page = 1;
    await getHealthWeekly(true);
  }

  Future loadMore() async {
    page++;
    await getHealthWeekly(false);
  }
}
