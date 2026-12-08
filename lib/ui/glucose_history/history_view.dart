import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/ui/history_data/history_data_logic.dart';
import 'package:ecare_health_flutter/ui/history_report/history_report_logic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'history_logic.dart';
import 'history_state.dart';

class GlucoseHistoryPage extends StatefulWidget {
  GlucoseHistoryPage({Key? key}) : super(key: key);

  @override
  _GlucoseHistoryState createState() {
    return _GlucoseHistoryState();
  }
}

class _GlucoseHistoryState extends State<GlucoseHistoryPage> {
  final GlucoseHistoryLogic logic = Get.put(GlucoseHistoryLogic());
  final GlucoseHistoryState state = Get.find<GlucoseHistoryLogic>().state;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    Get.delete<HistoryDataLogic>();
    Get.delete<HistoryReportLogic>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<GlucoseHistoryLogic>(builder: (logic) {
      return Scaffold(
        appBar: AppBar(
          toolbarHeight: 80.w,
          centerTitle: true,
          title: _buildTitle(),
          leading: _buildLeading(),
          backgroundColor: COLOR_F8F8F8,
        ),
        backgroundColor: Colors.white,
        body: SafeArea(
          child: PageView(
            controller: logic.pageController,
            children: state.pages,
          ),
        ),
      );
    });
  }

  Widget _buildTitle() {
    return SizedBox(
      height: 40.w,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            highlightColor: Colors.transparent,
            splashColor: Colors.transparent,
            onTap: (){
              state.currentIndex = 0;
              logic.pageController.jumpToPage(state.currentIndex);
            },
            child: Container(
              height: double.infinity,
              alignment: Alignment.center,
              padding: EdgeInsets.only(left: 10.w,right: 10.w),
              decoration: state.currentIndex == 0
                  ? BoxDecoration(
                  borderRadius: BorderRadius.circular(5.w),
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [Color(0xFF6AA5FF), COLOR_PRIMARY],
                  ),)
                  : BoxDecoration(
                  borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(5.w),
                      bottomLeft: Radius.circular(5.w)),
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [COLOR_EAEAEA, COLOR_EAEAEA],
                ),),
              child: Text(
                'CGM数据',
                style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: state.currentIndex == 0 ? Colors.white : COLOR_333333),
              ),
            ),
          ),
          InkWell(
            highlightColor: Colors.transparent,
            splashColor: Colors.transparent,
            onTap: (){
              state.currentIndex = 1;
              logic.pageController.jumpToPage(state.currentIndex);
            },
            child: Container(
              height: double.infinity,
              alignment: Alignment.center,
              padding: EdgeInsets.only(left: 10.w,right: 10.w),
              decoration: state.currentIndex == 1
                  ? BoxDecoration(
                  borderRadius: BorderRadius.circular(5.w),
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [Color(0xFF6AA5FF), COLOR_PRIMARY],
                ),)
                  : BoxDecoration(
                  borderRadius: BorderRadius.only(
                      topRight: Radius.circular(5.w),
                      bottomRight: Radius.circular(5.w)),
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [COLOR_EAEAEA, COLOR_EAEAEA],
                ),),
              child: Text(
                'CGM报告',
                style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: state.currentIndex == 1 ? Colors.white : COLOR_333333),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeading() {
    return IconButton(
      padding: EdgeInsets.all(16.w),
      alignment: Alignment.centerLeft,
      splashColor: Colors.transparent,
      iconSize: 60.w,
      onPressed: () {
        Navigator.pop(context);
      },
      icon: Image.asset(
        'images/page_back.png',
        height: 18.w,
        width: 18.w,
        color: COLOR_333333,
      ),
    );
  }
}
