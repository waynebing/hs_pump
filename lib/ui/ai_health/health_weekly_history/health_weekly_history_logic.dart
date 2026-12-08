import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';

import 'health_weekly_history_state.dart';

class HealthWeeklyHistoryLogic extends BaseGetxController {
  final String TAG = 'HealthWeeklyHistoryLogic';
  final HealthWeeklyHistoryState state = HealthWeeklyHistoryState();

  var refreshController = RefreshController();
  int pageSize = 10;
  int page = 1;

  @override
  void onInit() {
    super.onInit();
  }

  @override
  void onReady() {
    super.onReady();
    getHealthWeekly(true);
  }

  @override
  void onClose() {
    refreshController.dispose();
    super.onClose();
  }

  Future<void> getHealthWeekly(bool isRefresh) async {
    setBusy();
    state.reportsEntity = await HttpRequestManager().getReportsList('$page', '$pageSize');
    setIdle();
    if(state.reportsEntity != null && (state.reportsEntity?.total ?? 0) > 0) {
      if(state.reportsEntity?.items != null && (state.reportsEntity?.items?.length ?? 0) > 0) {
        if(isRefresh) {
          state.mWeeklyReportList.clear();
        }
        state.mWeeklyReportList.addAll(state.reportsEntity?.items ?? []);
        if(state.mWeeklyReportList.isNotEmpty) {
          state.mWeeklyReportList.sort((week1, week2) {
            DateTime startTimeA = DateTime.parse(week1.periodStart ?? '');
            DateTime startTimeB = DateTime.parse(week2.periodStart ?? '');
            return startTimeB.compareTo(startTimeA);
          });
        }
      }
    }
    if(isRefresh) {
      refreshController.refreshCompleted(resetFooterState: true);
      if((state.reportsEntity?.total ?? 0) <= page * pageSize) {
        state.enablePullUp = false;
        refreshController.loadComplete();
      } else {
        state.enablePullUp = true;
        refreshController.loadComplete();
      }
    } else {
      if((state.reportsEntity?.total ?? 0) <= page * pageSize) {
        state.enablePullUp = false;
        refreshController.loadComplete();
      } else {
        state.enablePullUp = true;
        refreshController.loadComplete();
      }
    }
    if(state.mWeeklyReportList.isEmpty) {
      state.tipStr = '暂无周报';
    }
    update();
  }

  Future refreshList() async {
    page = 1;
    getHealthWeekly(true);
  }

  Future loadMore() async {
    page++;
    getHealthWeekly(false);
  }

  //显示x月第x周
  String getRelativeTime(String? dateString) {
    if((dateString ?? '').isEmpty) {
      return '';
    }
    DateTime reportDate = DateTime.parse(dateString ?? '');
    // 获取当前日期
    DateTime now = DateTime.now();
    // 计算上周的起止时间（周一到周日）
    DateTime startOfCurrentWeek = _getStartOfWeek(now.copyWith(hour: 0,minute: 0,second: 0,millisecond: 0,microsecond: 0));
    DateTime startOfLastWeek = startOfCurrentWeek.subtract(const Duration(days: 7));
    DateTime endOfLastWeek = startOfCurrentWeek.subtract(const Duration(days: 1));
    // 检查报告日期是否在上周范围内
    if (reportDate.isAfter(startOfLastWeek) && reportDate.isBefore(endOfLastWeek.add(const Duration(days: 1)))) {
      return '上周';
    }
    int month = reportDate.month;
    int weekNumber = _getWeekOfMonth(reportDate);
    return '${month}月第${weekNumber}周';
  }

  // 获取指定日期所在周的开始日期（周一）
  DateTime _getStartOfWeek(DateTime date) {
    int daysFromMonday = date.weekday - 1;
    return date.subtract(Duration(days: daysFromMonday));
  }

  // 计算给定日期是当月的第几周
  int _getWeekOfMonth(DateTime date) {
    DateTime firstDayOfMonth = DateTime(date.year, date.month, 1);
    int offset = firstDayOfMonth.weekday - 1;
    int dayOfMonth = date.day;
    // 计算是第几周
    int weekNumber = ((dayOfMonth + offset - 1) / 7).ceil();
    return weekNumber;
  }

  //格式化日期显示
  String formatPeriodDate(String? periodStart, String? periodEnd) {
    if((periodStart ?? '').isEmpty || (periodEnd ?? '').isEmpty) {
      return '';
    }
    try {
      DateTime start = DateTime.parse(periodStart ?? '');
      DateTime end = DateTime.parse(periodEnd ?? '');
      String startFormatted = '${start.year}.${start.month.toString().padLeft(2, '0')}.${start.day.toString().padLeft(2, '0')}';
      String endFormatted = '${end.month.toString().padLeft(2, '0')}.${end.day.toString().padLeft(2, '0')}';
      return '$startFormatted-$endFormatted';
    } catch (e) {
      LogUtil().logD(tag: TAG, msg: 'Error parsing dates: $e');
      return '';
    }
  }

}
