import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:ecare_health_flutter/appconfig.dart';
import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_widget/ai_health_instruction_dialog.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/entity/ai_report_details_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/linechart_utils.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'health_weekly_details_state.dart';

class HealthWeeklyDetailsLogic extends BaseGetxController {
  final HealthWeeklyDetailsState state = HealthWeeklyDetailsState();

  final String TAG = 'HealthWeeklyDetailsLogic';

  @override
  void onInit() {
    super.onInit();
  }

  @override
  void onReady() {
    super.onReady();
    //报告Id
    state.reportId = Get.arguments;
    _getReportDetails();
    //显示说明弹窗
    _showInstructionDialog();
  }

  @override
  void onClose() {
    super.onClose();
  }

  //获取报告详情
  Future<void> _getReportDetails() async {
    state.reportDetails = await HttpRequestManager().getReportsDetails(state.reportId ?? '');
    state.mCgmDataList = state.reportDetails?.content?.dailyStats ?? [];
    state.mCgmDataList.sort((cgmData1, cgmData2) {
      return cgmData1.date?.compareTo(cgmData2.date ?? '') ?? 0;
    });
    update();
  }

  LineChartData getLineChart() {
    WeeklyCGMChart().setData(state.mCgmDataList);
    return WeeklyCGMChart().glucoseChart();
  }

  //风险等级文字提示
  String processRisklevel(int index) {
    String? level = state.reportDetails?.content?.risks?[index].level;
    if(level == 'high') {
      return '高风险';
    } else if(level == 'medium') {
      return '中风险';
    } else if(level == 'low') {
      return '低风险';
    } else if(level == 'info') {
      return '提示';
    } else {
      return '';
    }
  }

  //风险等级文字颜色
  Color processRiskColor(int index) {
    String? level = state.reportDetails?.content?.risks?[index].level;
    if(level == 'high') {
      return COLOR_FB4E4B;
    } else if(level == 'medium') {
      return COLOR_FE9A00;
    } else if(level == 'low') {
      return COLOR_131B2E;
    } else if(level == 'info') {
      return COLOR_6B7280;
    }
    return COLOR_00BC7D;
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
      LogUtil().logD(tag: TAG, msg: 'formatPeriodDate error : $e');
      return '';
    }
  }

  //血糖模式左间距颜色
  Color processRecognitionLeft(int index) {
    AiReportDetailsContentRecognition? recognition = state.reportDetails?.content?.patternRecognition?[index];
    if((recognition?.type ?? '').contains('波动')) {
      return COLOR_FFD0D0;
    } else if((recognition?.type ?? '').contains('夜间')) {
      return COLOR_FFE27C;
    } else {
      return COLOR_99F2CF;
    }
  }

  String processRecognitionIcon(int index) {
    AiReportDetailsContentRecognition? recognition = state.reportDetails?.content?.patternRecognition?[index];
    if((recognition?.type ?? '').contains('波动')) {
      return ImageConfig.iconWeeklyFluctuation;
    } else if((recognition?.type ?? '').contains('夜间') || (recognition?.type ?? '').contains('晚间')) {
      return ImageConfig.iconWeeklyNight;
    } else {
      return ImageConfig.iconWeeklyAfterMeal;
    }
  }

  Future<void> _showInstructionDialog() async {
    String isInstruction = await LocalStorage.get(LocalStorageKey.HEALTH_WEEKLY_INSTRUCTION) ?? '';
    if(isInstruction.isNotEmpty) {
      return;
    }
    showDialog(
      barrierDismissible: false,
      context: AppConfig.navigatorKey.currentContext!,
      builder: (context) {
        return PopScope(
          canPop: false,
          child: HealthInstructionDialog(
            onOkTap: () {
              if(context.mounted) {

                if (context.mounted) {
                  Navigator.of(context).pop();
                }
              }
            },
          ),
        );
      },
    ).whenComplete(() async {
      await LocalStorage.save(LocalStorageKey.HEALTH_WEEKLY_INSTRUCTION, '1');
    });
  }

}
