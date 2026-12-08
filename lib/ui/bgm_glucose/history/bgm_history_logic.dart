import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/bgm_history_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/utils/math_utils.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';

import 'bgm_history_state.dart';

class BgmHistoryLogic extends BaseGetxController {
  final BgmHistoryState state = BgmHistoryState();

  var refreshController = RefreshController();
  int pageSize = 100;
  int pageNum = 1;

  @override
  void onInit() {
    super.onInit();
  }

  @override
  void onClose() {
    refreshController.dispose();
    super.onClose();
  }

  @override
  void onReady() async {
    super.onReady();
    await _getPeriodList();
    state.patient = await DBUtil().getSinglePatient();
    // _getBGMDataList();
    List<BindDeviceData> deviceList = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_ANALYZER);
    if(deviceList.isNotEmpty) {
      state.device = deviceList[0];
    }
    await _getHistoryDataList();
  }

  //获取BGM历史数据
  Future _getBGMDataList() async {
    int patientId = state.patient?.patientId ?? -1;
    if(patientId == -1) {
      state.mBGMDataList = await DBUtil().getGlucoseRecord(patientId,deviceSN: state.device?.deviceSN);
    } else {
      state.mBGMDataList = await DBUtil().getGlucoseRecord(patientId);
    }
    state.mBGMDataList.sort((bgm1, bgm2) {
      return bgm2.measureTime.compareTo(bgm1.measureTime);
    });
    if(state.mBGMDataList.isEmpty) {
      state.historyTip = '无血糖数据';
    }
    update();
  }

  //获取时段信息
  Future _getPeriodList() async {
    state.mPeriodDataList = await DBUtil().getMeasurePeriod();
  }

  String parsePeriodName(int index) {
    String displayName = '';
    String measurePeriod = state.mBGMDataList[index].measurePeriod;
    for (var period in state.mPeriodDataList) {
      if (measurePeriod == period.measurePeriod) {
        displayName = period.displayName;
        break;
      }
    }
    return displayName;
  }

  String parseGlucoseValue(double? value) {
    var formatter = NumberFormat('0.0');
    if (value == AnalyzerValue.GLUCOSE_KETONE_MEASURE_LO) {
      return AnalyzerValue.LO;
    } else if (value == AnalyzerValue.GLUCOSE_KETONE_MEASURE_HI) {
      return AnalyzerValue.HI;
    } else {
      return formatter.format(value);
    }
  }

  Color parseGlucoseColor(double? value,String measurePeriod) {
    if (value == AnalyzerValue.GLUCOSE_KETONE_MEASURE_LO) {
      return COLOR_E93C3C;
    } else if (value == AnalyzerValue.GLUCOSE_KETONE_MEASURE_HI) {
      return COLOR_FFB90F;
    } else {
      int result = HesiMathUtils.glucoseResultJudgment(measurePeriod, value ?? 0, state.mPeriodDataList);
      if (result == 1) {
        //偏低
        return COLOR_E93C3C;
      } else if (result == 2) {
        //偏高
        return COLOR_FFB90F;
      } else {
        //正常
        return COLOR_333333;
      }
    }
  }

  //获取服务端历史血糖数据
  Future<void> _getHistoryDataList() async {
    if(await NetUtils.isNetWorkConnected()) {
      int patientId = state.patient?.patientId ?? -1;
      Map<String,dynamic> params = {};
      if(patientId != -1) {
        params['patientId'] = state.patient?.patientId;
      } else {
        params['equipmentSn'] = state.device?.deviceSN;
        params['startTime'] = state.device?.bindTime;
      }

      params['pageNum'] = pageNum;
      params['pageSize'] = pageSize;

      ResultBean ret = await HttpManager().post(CommonNetUrl.bloodGlucoseList, params: params);
      if (ret.isSuccess()) {
        BgmHistoryEntity bgmData = JsonConvert.fromJsonAsT<BgmHistoryEntity>(ret.content) ?? BgmHistoryEntity();
        List<BgmHistoryRows> bgmRows = bgmData.rows ?? [];
        if(bgmRows.isNotEmpty) {
          List<BloodGlucoseRecordCompanion> companionList = [];
          for (var bgmData in bgmRows) {
            BloodGlucoseRecordData bloodGlucoseData = BloodGlucoseRecordData(
                measureTime: bgmData.measureTime ?? '',
                value: bgmData.measureValue,
                patientId: state.patient?.patientId ?? -1,
                isQc: false,
                dataSource: 0,
                measurePeriod: bgmData.measurePeriod ?? 'SJ',
                needUpload: false,
                deviceSN: state.device?.deviceSN,
                equipmentType: state.device?.equipmentType,
            );
            BloodGlucoseRecordCompanion companion = bloodGlucoseData.toCompanion(false);
            companionList.add(companion);
          }
          await DBUtil().insertBGMDataList(companionList, state.patient?.patientId ?? -1);
        }
        await _getBGMDataList();
        if (pageNum == 1) {
          refreshController.resetNoData();
          refreshController.refreshCompleted();
        }
        if (pageNum * pageSize >= (bgmData.total ?? 0)) {
          refreshController.loadNoData();
        } else {
          refreshController.loadComplete();
        }
      } else {
        await _getBGMDataList();
      }
    } else {
      await _getBGMDataList();
    }
  }

  Future refreshList() async {
    pageNum = 1;
    await _getHistoryDataList();
  }

  Future loadMore() async {
    pageNum++;
    await _getHistoryDataList();
  }
}
