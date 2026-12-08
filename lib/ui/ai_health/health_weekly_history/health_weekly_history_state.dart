import 'package:ecare_health_flutter/entity/ai_reports_entity.dart';

class HealthWeeklyHistoryState {
  HealthWeeklyHistoryState() {
    ///Initialize variables
  }

  //报告列表
  ReportsEntity? reportsEntity;
  List<ReportsItems> mWeeklyReportList = [];
  String tipStr = '周报加载中...';
  bool enablePullUp = true;
}
