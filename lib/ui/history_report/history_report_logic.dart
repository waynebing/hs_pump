import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_widget/loading_dialog.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/ui/glucose_measure/glucose_logic.dart';
import 'package:ecare_health_flutter/ui/glucose_measure/glucose_state.dart';
import 'package:flutter/src/widgets/framework.dart';
import 'package:get/get.dart';

import 'history_report_state.dart';

class HistoryReportLogic extends BaseGetxController {
  final HistoryReportState state = HistoryReportState();
  final GlucoseMeasureState measureState = Get.find<GlucoseMeasureLogic>().state;
  static const String TAG = 'HistoryReportLogic';
  late BuildContext context;

  @override
  void onInit(){
    super.onInit();
    EventBus().on(EventBusName.REFRESH_REPORT_IMAGE, _reportImage);
  }

  @override
  void onReady() {
    super.onReady();
    _getReportImageUrl();
  }

  @override
  void onClose() {
    super.onClose();
    EventBus().off(EventBusName.REFRESH_REPORT_IMAGE, _reportImage);
  }

  Future _reportImage(arg) async {
    _dismissLoading();
    String? status = arg[0];
    state.imageUrl = measureState.imageUrl;
    LogUtil().logE(tag: TAG, msg: '报告地址：${state.imageUrl}');
    if(state.imageUrl == null || (state.imageUrl ?? '').isEmpty)
    {
      if(status == '-1') {
        state.reportTip = '报告加载超时';
      } else {
        state.reportTip = '无CGM报告';
      }
    } else {
      state.reportTip = '报告加载中...';
    }
    update();
  }

  void _getReportImageUrl() async {
    _showLoading();
    state.reportTip = '报告加载中...';
    EventBus().emit(EventBusName.GET_REPORT_IMAGE, [0]);
    update();
  }

  void setContext(BuildContext context) {
    this.context = context;
  }

  void _showLoading() {
    LoadingDialogUtil.instance.showLoading('报告加载中...', true,canClickBack: true);
  }

  void _dismissLoading() {
    LoadingDialogUtil.instance.hideLoading();
  }
}
