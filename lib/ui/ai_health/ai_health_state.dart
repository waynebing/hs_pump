import 'package:ecare_health_flutter/entity/ai_reports_entity.dart';
import 'package:ecare_health_flutter/entity/chat_list_item.dart';

class AIHealthState {
  AIHealthState() {
    ///Initialize variables
  }
  List<ChatListItem> chatList = [];
  //报告列表
  ReportsEntity? reportsEntity;
  ReportsItems? recentReport;
  bool enablePullUp = false;
}
