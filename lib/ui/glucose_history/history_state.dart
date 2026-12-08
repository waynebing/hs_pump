import 'package:ecare_health_flutter/ui/history_data/history_data_view.dart';
import 'package:ecare_health_flutter/ui/history_report/history_report_view.dart';
import 'package:flutter/cupertino.dart';

class GlucoseHistoryState {
  GlucoseHistoryState() {
    ///Initialize variables
  }
  int currentIndex = 0;
  int from = 1;

  List<Widget> pages = [
    HistoryDataPage(),
    HistoryReportPage(),
  ];
}
