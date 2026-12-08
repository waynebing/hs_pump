import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/biochemical_data.dart';
import 'package:ecare_health_flutter/entity/biochemical_history_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/utils/math_utils.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';

import '../../../common_plugin/net/net_util.dart';
import 'biochemical_history_state.dart';

class BiochemicalHistoryLogic extends BaseGetxController {
  static const String TAG = 'BiochemicalHistoryLogic';
  final BiochemicalHistoryState state = BiochemicalHistoryState();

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
    state.patient = await DBUtil().getSinglePatient();
    // _getLocalDataList();
    List<BindDeviceData> deviceList = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_ANALYZER);
    if(deviceList.isNotEmpty) {
      state.device = deviceList[0];
    }
    await _getHistoryDataList();
  }

  //获取服务端历史血糖数据
  Future<void> _getHistoryDataList() async {
    if(await  NetUtils.isNetWorkConnected()) {
      int patientId = state.patient?.patientId ?? -1;
      Map<String,dynamic> params = {};
      params['type'] = 0; // 0:全部 1:血脂 2:血酮 3:尿酸
      if(patientId != -1) {
        params['patientId'] = state.patient?.patientId;
      } else {
        params['equipmentSn'] = state.device?.deviceSN;
        params['startTime'] = state.device?.bindTime;
      }

      params['pageNum'] = pageNum;
      params['pageSize'] = pageSize;

      ResultBean ret = await HttpManager().post(CommonNetUrl.analyzerDataList, params: params);
      if (ret.isSuccess()) {
        BiochemicalHistoryEntity biochemicalData = JsonConvert.fromJsonAsT<BiochemicalHistoryEntity>(ret.content) ?? BiochemicalHistoryEntity();
        List<BiochemicalHistoryRows> biochemicalList = biochemicalData.rows ?? [];
        if(biochemicalList.isNotEmpty) {
          List<BloodLipidRecordCompanion> bloodLipidCompanionList = [];
          List<KetoneRecordCompanion> ketoneCompanionList = [];
          List<UricAcidRecordCompanion> uricAcidCompanionList = [];
          for (var data in biochemicalList) {
            if(data.type == 1) { //血脂
              BloodLipidRecordData lipidData = BloodLipidRecordData(
                  measureTime: data.measureTime ?? '',
                  mTc: data.tc,
                  mTg: data.tg,
                  mHdlC: data.hdlC,
                  mLdlC: data.ldlC,
                  mTcHdlC: data.tcHdlC,
                  patientId: state.patient?.patientId ?? -1,
                  isQc: false,
                  dataSource: 0,
                  needUpload: false,
                  deviceSN: patientId == -1 ? state.device?.deviceSN : null,
                  equipmentType: state.device?.equipmentType,
              );
              BloodLipidRecordCompanion lipidCompanion = lipidData.toCompanion(false);
              bloodLipidCompanionList.add(lipidCompanion);
            } else if(data.type == 2) { //血酮
              KetoneRecordData ketoneRecordData = KetoneRecordData(
                  measureTime: data.measureTime ?? '',
                  value: data.measureValue,
                  patientId: state.patient?.patientId ?? -1,
                  dataSource: 0,
                  needUpload: false,
                  deviceSN: patientId == -1 ? state.device?.deviceSN : null,
                  equipmentType: state.device?.equipmentType,
              );
              KetoneRecordCompanion ketoneRecordCompanion = ketoneRecordData.toCompanion(false);
              ketoneCompanionList.add(ketoneRecordCompanion);
            } else if(data.type == 3) { //尿酸
              UricAcidRecordData uricAcidRecordData = UricAcidRecordData(
                  measureTime: data.measureTime ?? '',
                  value: data.measureValue,
                  patientId: state.patient?.patientId ?? -1,
                  dataSource: 0,
                  isQc: false,
                  needUpload: false,
                  deviceSN: patientId == -1 ? state.device?.deviceSN : null,
                  equipmentType: state.device?.equipmentType,
              );
              UricAcidRecordCompanion uricAcidRecordCompanion = uricAcidRecordData.toCompanion(false);
              uricAcidCompanionList.add(uricAcidRecordCompanion);
            }
          }
          if(bloodLipidCompanionList.isNotEmpty) {
            await DBUtil().insertBloodLipidDataList(bloodLipidCompanionList, state.patient?.patientId ?? -1);
          }
          if(ketoneCompanionList.isNotEmpty) {
            await DBUtil().insertKetoneDataList(ketoneCompanionList, state.patient?.patientId ?? -1);
          }
          if(uricAcidCompanionList.isNotEmpty) {
            await DBUtil().insertUricAcidDataList(uricAcidCompanionList, state.patient?.patientId ?? -1);
          }
        }
        if (pageNum == 1) {
          refreshController.resetNoData();
          refreshController.refreshCompleted();
        }
        if (pageNum * pageSize >= (biochemicalData.total ?? 0)) {
          refreshController.loadNoData();
        } else {
          refreshController.loadComplete();
        }
        await _getLocalDataList();
      } else {
        await _getLocalDataList();
      }
    } else {
      await _getLocalDataList();
    }
  }

  Future _getLocalDataList() async {
    state.mHistoryDataList.clear();
    List<BloodLipidRecordData> lipidList = [];
    int patientId = state.patient?.patientId ?? -1;
    if(patientId == -1) {
      lipidList = await DBUtil().getBloodLipidRecord(patientId,deviceSN: state.device?.deviceSN);
    } else {
      lipidList = await DBUtil().getBloodLipidRecord(patientId);
    }
    if (lipidList.isNotEmpty) {
      for (var bloodLipid in lipidList) {
        BiochemicalData biochemicalData = BiochemicalData();
        biochemicalData.type = 1;
        biochemicalData.index = bloodLipid.index;
        biochemicalData.measureTime = bloodLipid.measureTime;
        biochemicalData.mTc = bloodLipid.mTc;
        biochemicalData.mTg = bloodLipid.mTg;
        biochemicalData.mHdlC = bloodLipid.mHdlC;
        biochemicalData.mLdlC = bloodLipid.mLdlC;
        biochemicalData.mTcHdlC = bloodLipid.mTcHdlC;
        biochemicalData.mTemperature = bloodLipid.mTemperature;
        biochemicalData.deviceSN = bloodLipid.deviceSN;
        biochemicalData.patientId = bloodLipid.patientId;
        biochemicalData.isQc = bloodLipid.isQc;
        state.mHistoryDataList.add(biochemicalData);
      }
    }
    List<UricAcidRecordData> uricAcidList = [];
    if(patientId == -1) {
      uricAcidList = await DBUtil().getUricAcidRecord(patientId,deviceSN: state.device?.deviceSN);
    } else {
      uricAcidList = await DBUtil().getUricAcidRecord(patientId);
    }
    if (uricAcidList.isNotEmpty) {
      for (var uricAcid in uricAcidList) {
        BiochemicalData biochemicalData = BiochemicalData();
        biochemicalData.type = 2;
        biochemicalData.index = uricAcid.index;
        biochemicalData.measureTime = uricAcid.measureTime;
        biochemicalData.value = uricAcid.value;
        biochemicalData.deviceSN = uricAcid.deviceSN;
        biochemicalData.patientId = uricAcid.patientId;
        biochemicalData.isQc = uricAcid.isQc;
        state.mHistoryDataList.add(biochemicalData);
      }
    }

    List<KetoneRecordData> ketoneList = [];
    if(patientId == -1) {
      ketoneList = await DBUtil().getKetoneRecord(patientId,deviceSN: state.device?.deviceSN);
    } else {
      ketoneList = await DBUtil().getKetoneRecord(patientId);
    }
    if (ketoneList.isNotEmpty) {
      for (var ketone in ketoneList) {
        BiochemicalData biochemicalData = BiochemicalData();
        biochemicalData.type = 3;
        biochemicalData.index = ketone.index;
        biochemicalData.measureTime = ketone.measureTime;
        biochemicalData.value = ketone.value;
        biochemicalData.deviceSN = ketone.deviceSN;
        biochemicalData.patientId = ketone.patientId;
        state.mHistoryDataList.add(biochemicalData);
      }
    }
    state.mHistoryDataList.sort((data1,data2) {
      return data2.measureTime?.compareTo(data1.measureTime ?? '') ?? 0;
    });
    if(state.mHistoryDataList.isEmpty) {
      state.historyTip = '无测量数据';
    }
    update();
  }

  //血脂测量值与颜色
  String parseTCValue(BiochemicalData biochemicalData) {
    var formatter = NumberFormat('0.00');
    //总胆固醇
    double? tcValue = biochemicalData.mTc;
    if (tcValue == AnalyzerValue.MEASURE_LO) {
      return AnalyzerValue.TC_LO;
    } else if (tcValue == AnalyzerValue.MEASURE_HI) {
      return AnalyzerValue.TC_HI;
    } else {
      return formatter.format(tcValue);
    }
  }

  Color parseTCColor(BiochemicalData biochemicalData) {
    //总胆固醇
    double? tcValue = biochemicalData.mTc;
    if (tcValue == AnalyzerValue.MEASURE_LO) {
      return COLOR_E93C3C;
    } else if (tcValue == AnalyzerValue.MEASURE_HI) {
      return COLOR_E93C3C;
    } else {
      int result = HesiMathUtils.bloodLipidTCResultJudgment(tcValue ?? 0);
      if (result == 1) {
        //偏低
        return COLOR_E93C3C;
      } else if (result == 2) {
        //偏高
        return COLOR_E93C3C;
      } else {
        //正常
        return COLOR_333333;
      }
    }
  }

  String parseTGValue(BiochemicalData biochemicalData) {
    var formatter = NumberFormat('0.00');
    //甘油三酯
    double? tgValue = biochemicalData.mTg;
    if (tgValue == AnalyzerValue.MEASURE_LO) {
      return AnalyzerValue.TG_LO;
    } else if (tgValue == AnalyzerValue.MEASURE_HI) {
      return AnalyzerValue.TG_HI;
    } else {
      return formatter.format(tgValue);
    }
  }

  Color parseTGColor(BiochemicalData biochemicalData) {
    //甘油三酯
    double? tgValue = biochemicalData.mTg;
    if (tgValue == AnalyzerValue.MEASURE_LO) {
      return COLOR_E93C3C;
    } else if (tgValue == AnalyzerValue.MEASURE_HI) {
      return COLOR_E93C3C;
    } else {
      int result = HesiMathUtils.bloodLipidTGResultJudgment(tgValue ?? 0);
      if (result == 1) {
        //偏低
        return COLOR_E93C3C;
      } else if (result == 2) {
        //偏高
        return COLOR_E93C3C;
      } else {
        //正常
        return COLOR_333333;
      }
    }
  }

  String parseHDLValue(BiochemicalData biochemicalData) {
    var formatter = NumberFormat('0.00');
    //高密度胆固醇
    double? hdlValue = biochemicalData.mHdlC;
    if (hdlValue == AnalyzerValue.MEASURE_LO) {
      return AnalyzerValue.HDL_LO;
    } else if (hdlValue == AnalyzerValue.MEASURE_HI) {
      return AnalyzerValue.HDL_HI;
    } else {
      return formatter.format(hdlValue);
    }
  }

  Color parseHDLColor(BiochemicalData biochemicalData) {
    //高密度胆固醇
    double? hdlValue = biochemicalData.mHdlC;
    if (hdlValue == AnalyzerValue.MEASURE_LO) {
      return COLOR_E93C3C;
    } else if (hdlValue == AnalyzerValue.MEASURE_HI) {
      return COLOR_E93C3C;
    } else {
      int result = HesiMathUtils.bloodLipidHDLCResultJudgment(hdlValue ?? 0);
      if (result == 1) {
        //偏低
        return COLOR_E93C3C;
      } else if (result == 2) {
        //偏高
        return COLOR_E93C3C;
      } else {
        //正常
        return COLOR_333333;
      }
    }
  }

  String parseLDLValue(BiochemicalData biochemicalData) {
    var formatter = NumberFormat('0.00');
    //低密度胆固醇
    double? ldlValue = biochemicalData.mLdlC;
    if (ldlValue == AnalyzerValue.MEASURE_OR) {
      return AnalyzerValue.OR;
    } else {
      return formatter.format(ldlValue);
    }
  }

  Color parseLDLColor(BiochemicalData biochemicalData) {
    //低密度胆固醇
    double? ldlValue = biochemicalData.mLdlC;
    if (ldlValue == AnalyzerValue.MEASURE_OR) {
      return COLOR_E93C3C;
    } else {
      int result = HesiMathUtils.bloodLipidLDLCResultJudgment(ldlValue ?? 0);
      if (result == 1) {
        //偏低
        return COLOR_E93C3C;
      } else if (result == 2) {
        //偏高
        return COLOR_E93C3C;
      } else {
        //正常
        return COLOR_333333;
      }
    }
  }

  String parseTCHDLValue(BiochemicalData biochemicalData) {
    var formatter = NumberFormat('0.00');
    //TC/HDL
    double? tcHdlValue = biochemicalData.mTcHdlC;
    if (tcHdlValue == AnalyzerValue.MEASURE_OR) {
      return AnalyzerValue.OR;
    } else {
      return formatter.format(tcHdlValue);
    }
  }

  Color parseTCHDLColor(BiochemicalData biochemicalData) {
    //TC/HDL
    double? tcHdlValue = biochemicalData.mTcHdlC;
    if (tcHdlValue == AnalyzerValue.MEASURE_OR) {
      return COLOR_E93C3C;
    } else {
      return COLOR_333333;
    }
  }

  //尿酸测量值与颜色
  String parseUricAcidValue(BiochemicalData biochemicalData) {
    var formatter = NumberFormat('0');
    int? uricAcidValue = biochemicalData.value?.toInt();
    if (uricAcidValue == AnalyzerValue.MEASURE_LO) {
      return AnalyzerValue.LO;
    } else if (uricAcidValue == AnalyzerValue.MEASURE_HI) {
      return AnalyzerValue.HI;
    } else {
      return formatter.format(uricAcidValue);
    }
  }

  Color parseUricAcidColor(BiochemicalData biochemicalData) {
    int? uricAcidValue = biochemicalData.value?.toInt();
    if (uricAcidValue == AnalyzerValue.MEASURE_LO) {
      return COLOR_E93C3C;
    } else if (uricAcidValue == AnalyzerValue.MEASURE_HI) {
      return COLOR_E93C3C;
    } else {
      //性别
      int gender = int.parse(state.patient?.sex ?? '2');
      //女:正常范围155-357  男:正常范围208-428  μmol/l
      int result =
          HesiMathUtils.uricAcidResultJudgment(gender, uricAcidValue ?? 0);
      if (result == 1) {
        //偏低
        return COLOR_E93C3C;
      } else if (result == 2) {
        //偏高
        return COLOR_E93C3C;
      } else {
        //正常
        return COLOR_333333;
      }
    }
  }

  //血酮测量值与颜色
  String parseKetoneValue(BiochemicalData biochemicalData) {
    var formatter = NumberFormat('0.0');
    double? ketoneValue = biochemicalData.value;
    if (ketoneValue == AnalyzerValue.GLUCOSE_KETONE_MEASURE_LO) {
      return AnalyzerValue.LO;
    } else if (ketoneValue == AnalyzerValue.GLUCOSE_KETONE_MEASURE_HI) {
      return AnalyzerValue.HI;
    } else {
      return formatter.format(ketoneValue);
    }
  }

  Color parseKetoneColor(BiochemicalData biochemicalData) {
    double? ketoneValue = biochemicalData.value;
    if (ketoneValue == AnalyzerValue.GLUCOSE_KETONE_MEASURE_LO) {
      return COLOR_E93C3C;
    } else if (ketoneValue == AnalyzerValue.GLUCOSE_KETONE_MEASURE_HI) {
      return COLOR_E93C3C;
    } else {
      int result = HesiMathUtils.ketoneResultJudgment(ketoneValue ?? 0);
      if (result == 1) {
        //偏低
        return COLOR_E93C3C;
      } else if (result == 2) {
        //偏高
        return COLOR_E93C3C;
      } else {
        //正常
        return COLOR_333333;
      }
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
