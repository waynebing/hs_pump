import 'package:ecare_health_flutter/entity/ai_report_details_entity.dart';

class HealthWeeklyDetailsState {
  HealthWeeklyDetailsState() {
    ///Initialize variables
  }

  String? reportId;
  //饮食调整项是否展开
  bool dietAdviceExpanded = false;
  //运动计划项是否展开
  bool exercisePlanExpanded = false;
  //复诊提醒项是否展开
  bool followupReminderExpanded = false;

  //报告详情
  AiReportDetailsEntity? reportDetails;

  String status_normal = 'normal';
  String status_high = 'high';
  String status_low = 'low';
  String status_very_low = 'very_low';

  List<AiReportDetailsContentDailyStats> mCgmDataList = [];
}

enum SuggestionItemType {advice, plan, reminder}