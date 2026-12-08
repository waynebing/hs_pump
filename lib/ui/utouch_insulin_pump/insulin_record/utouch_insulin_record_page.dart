import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/insulin_record/insulin_record_grouped_list.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/insulin_record/utouch_insulin_record_logic.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/insulin_record/utouch_insulin_record_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// 联影泵胰岛素记录（按日期分组）。
class UtouchInsulinRecordPage extends StatefulWidget {
  const UtouchInsulinRecordPage({super.key});

  @override
  State<UtouchInsulinRecordPage> createState() => _UtouchInsulinRecordPageState();
}

class _UtouchInsulinRecordPageState extends State<UtouchInsulinRecordPage> {
  final UtouchInsulinRecordLogic logic = Get.put(UtouchInsulinRecordLogic());
  final UtouchInsulinRecordState state = Get.find<UtouchInsulinRecordLogic>().state;

  @override
  Widget build(BuildContext context) {
    return CommonCustomScaffold(
      context: context,
      title: '胰岛素记录',
      navBackgroundColor: Colors.white,
      titleColor: Colors.black,
      leftImage: Image.asset(
        ImageConfig.pageBack,
        height: 18.w,
        width: 18.w,
      ),
      leftImageColor: Colors.black,
      pageBackgroundColor: Colors.white,
      body: GetBuilder<UtouchInsulinRecordLogic>(
        builder: (_) => InsulinRecordGroupedListView(
          loading: state.loading,
          dayRows: state.dayRows,
          emptyTip: state.emptyTip,
          scrollController: logic.scrollController,
          onRefresh: logic.refreshList,
          onScrollNotification: logic.onScrollNotification,
          showListFooter: logic.showListFooter,
          isLoadingMore: state.isLoadingMore,
          showNoMoreFooter: state.showNoMoreFooter,
        ),
      ),
    );
  }
}
