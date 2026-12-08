import 'dart:async';

import 'package:dio/dio.dart';
import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/cgm_data_entity.dart';
import 'package:ecare_health_flutter/entity/cgm_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';

import 'history_data_state.dart';

class HistoryDataLogic extends BaseGetxController {
  final HistoryDataState state = HistoryDataState();

  static final String TAG = 'HistoryDataLogic';

  var refreshController = RefreshController();
  CancelToken? mCancelToken;
  int pageSize = 200;
  int page = 1;
  // 0 查询补充数据 1不查询补充数据
  int replenishType = 1;
  //请求超时倒计时
  Timer? _timer;
  int countDownTime = 0;

  @override
  void onInit() {
    super.onInit();
  }

  @override
  void onReady() async {
    super.onReady();
    state.patient = await DBUtil().getSinglePatient();
    getCgmDataList(true);
  }

  @override
  void onClose() {
    super.onClose();
    _stopTimer();
    refreshController.dispose();
    mCancelToken?.cancel();
  }

  Future refreshList() async {
    page = 1;
    getCgmDataList(true);
  }

  Future loadMore() async {
    page++;
    getCgmDataList(false);
  }

  Future<void> getCgmDataList(bool isRefresh) async {
    if(state.patient != null) {
      if(await NetUtils.isNetWorkConnected()) {
        Map<String,dynamic> params = {};
        if(state.patient?.patientId != -1) {
          params['patientId'] = state.patient?.patientId;
        } else {
          if((state.patient?.cgmSn ?? '').isNotEmpty) {
            params['cgmSN'] = state.patient?.cgmSn ?? '';
          }
        }
        if(params.containsKey('patientId') || params.containsKey('cgmSN')) {
          //开始时间，格式yyyy-MM-dd HH:mm:ss
          // params['startTime'] = '';
          //结束时间，格式yyyy-MM-dd HH:mm:ss
          // params['endTime'] = '';
          params['pageNum'] = page;
          params['pageSize'] = pageSize;
          params['replenishType'] = replenishType;
          mCancelToken = CancelToken();
          _startTimeOutTimer();
          ResultBean ret = await HttpManager().post(CommonNetUrl.cgmDatalist,params: params,cancelToken: mCancelToken);
          _stopTimer();
          if (ret.isSuccess()) {
            state.cgmData = JsonConvert.fromJsonAsT<CgmDataEntity>(ret.content);
            LogUtil().logD(tag: TAG, msg: 'service cgmData length = ${state.cgmData?.total}');
            if(state.cgmData != null && (state.cgmData?.total ?? 0) > 0) {
              state.totalCount = state.cgmData?.total ?? 0;
              if(state.cgmData?.rows != null && (state.cgmData?.rows?.length ?? 0) > 0) {
                if(isRefresh) {
                  state.mCgmDataList.clear();
                }
                final filteredData = filterCgmDataByMinute((state.cgmData?.rows ?? []));
                state.mCgmDataList.addAll(filteredData);
              }
            }
            if(isRefresh) {
              refreshController.refreshCompleted(resetFooterState: true);
              if((state.cgmData?.total ?? 0) <= page * pageSize) {
                state.enablePullUp = false;
                refreshController.loadComplete();
              } else {
                state.enablePullUp = true;
                refreshController.loadComplete();
              }
            } else {
              if((state.cgmData?.total ?? 0) <= page * pageSize) {
                state.enablePullUp = false;
                refreshController.loadComplete();
              } else {
                state.enablePullUp = true;
                refreshController.loadComplete();
              }
            }
          } else {
            await _loadLocalData();
            LogUtil().logD(tag: TAG, msg: 'service fail cgmData length = ${state.mCgmDataList.length}');
          }
        }
      } else {
        await _loadLocalData();
        LogUtil().logD(tag: TAG, msg: 'net work error cgmData length = ${state.mCgmDataList.length}');
      }
    }
    if(state.mCgmDataList.isEmpty) {
      state.tipStr = '无血糖数据';
    }
    update();
  }

  Future<void> _loadLocalData() async {
    state.mCgmDataList.clear();
    List<CgmDataData> cgmList = await DBUtil().getCgmDataList(state.patient?.cgmSn ?? '', HesiConstants.COMPLEMENT_CGM);
    for (var cgmData in cgmList) {
      CgmEntity cgmEntity = CgmEntity();
      cgmEntity.cgmSN = cgmData.cgmSN;
      cgmEntity.manufactor = cgmData.manufactor;
      cgmEntity.measureTime = cgmData.measureTime;
      cgmEntity.value = cgmData.value;
      cgmEntity.originalValue = cgmData.originalValue;
      cgmEntity.dataType = cgmData.dataType;
      cgmEntity.index = '${cgmData.index}';
      state.mCgmDataList.add(cgmEntity);
    }
    state.totalCount = state.mCgmDataList.length;
    refreshController.refreshCompleted(resetFooterState: true);
    state.enablePullUp = false;
    refreshController.loadComplete();
  }

  List<CgmEntity> filterCgmDataByMinute(List<CgmEntity> dataList) {
    Set<String> uniqueMinutes = <String>{};
    List<CgmEntity> filteredList = <CgmEntity>[];

    for (var data in dataList) {
      if((data.measureTime ?? '').isNotEmpty) {
        String minuteKey = _formatToMinute(DateTime.parse(data.measureTime ?? ''));
        if (!uniqueMinutes.contains(minuteKey)) {
          uniqueMinutes.add(minuteKey);
          filteredList.add(data);
        }
      }
    }

    return filteredList;
  }

  String _formatToMinute(DateTime dateTime) {
    return "${dateTime.year}-${dateTime.month}-${dateTime.day} ${dateTime.hour}:${dateTime.minute}";
  }

  //显示的血糖值, 小于2.2mmol/L显示LO  大于27.8mmol/L 显示HI
  String parseMeasureValue(int index) {
    if((state.mCgmDataList[index].value ?? 0) < LibreHConstant.LO_VALUE) {
      return LibreHConstant.LO;
    } else if((state.mCgmDataList[index].value ?? 0)> LibreHConstant.HI_VALUE) {
      return LibreHConstant.HI;
    } else {
      return (state.mCgmDataList[index].value ?? 0).toStringAsFixed(1);
    }
  }

  String parseIndex(int index) {
    if(state.totalCount > 0) {
      return '${state.totalCount - index}';
    } else {
      return '';
    }
  }

  Future _startTimeOutTimer() async {
    //先停止之前的定时器
    _stopTimer();
    _timer = Timer.periodic(Duration(seconds: 1), (timer) {
      countDownTime++;
      if(countDownTime%3 == 0) {
        state.tipStr = '血糖数据加载中...';
      } else if(countDownTime%3 == 1) {
        state.tipStr = '血糖数据加载中.';
      } else if(countDownTime%3 == 2) {
        state.tipStr = '血糖数据加载中..';
      }
      // 计时器执行完成后释放资源
      if(countDownTime >= HttpManager().TIMEOUT) {
        countDownTime = 0;
        _timer?.cancel();
        _timer = null;
        mCancelToken?.cancel();
      }
      update();
    });
  }

  void _stopTimer() {
    countDownTime = 0;
    _timer?.cancel();
    _timer = null;
  }
}
