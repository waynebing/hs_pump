import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/ai_assistant_page.dart';
import 'package:ecare_health_flutter/ui/data_page/data_page.dart';
import 'package:ecare_health_flutter/ui/mine/mine_page.dart';
import 'package:flutter/material.dart';

class IndexState {
  IndexState() {
    ///Initialize variables
  }
  int selectedIndex = 1;
  /// 前台收到 SOP 推送后，底栏中间 AI 图标是否显示水波纹提示（点击进入 AI Tab 后清除）。
  bool showAiTabBreathingHint = false;
  //首次启动APP
  String firstLaunch = '';

  final indexPages = <Widget>[
    DataPage(key: const ValueKey('index_tab_data')),
    AiAssistantPage(key: const ValueKey('index_tab_ai')),
    MinePage(key: const ValueKey('index_tab_mine')),
  ];

  //是否正在同步数据
  bool isSyncCgmData = false;

  //患者
  HSPatientModelData? patient;
}
