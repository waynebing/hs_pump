import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/pump_data_by_date_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/common/storage/pump_bind_time_helper.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_sn_local_bind.dart';
import 'package:flutter/material.dart';

import 'utouch_insulin_record_state.dart';

class UtouchInsulinRecordLogic extends BaseGetxController {
  static const String tag = 'UtouchInsulinRecordLogic';
  final UtouchInsulinRecordState state = UtouchInsulinRecordState();

  final ScrollController scrollController = ScrollController();
  int pageNum = 1;
  int pageSize = 10;

  @override
  void onClose() {
    scrollController.dispose();
    super.onClose();
  }

  @override
  void onReady() async {
    super.onReady();
    await _loadDeviceContext();
    await _fetchRecords(reset: true);
  }

  Future<void> _loadDeviceContext() async {
    state.patient = await DBUtil().getSinglePatient();
    final all = await DBUtil().getBindDeviceList(
      categoryType: DeviceCategoryType.DEVICE_PUMP,
    );
    final pumps = all.where(UtouchPumpHelper.isUtouchPump).toList();
    // 已绑定优先；「我的」页解绑后为 status=2 仍保留 bind_device，需继续用 SN 查历史记录
    BindDeviceData? device;
    for (final pump in pumps) {
      if (pump.status == '1') {
        device = pump;
        break;
      }
    }
    if (device == null) {
      for (final pump in pumps) {
        if (pump.deviceSN.isNotEmpty) {
          device = pump;
          break;
        }
      }
    }
    // status=1 正常绑定；status=2（「我的」页软删）仍保留 SN，用于查历史记录。
    if (device != null) {
      final sn = UtouchPumpHelper.resolveStorageSn(device);
      if (sn.isNotEmpty) {
        state.bindDevice = device;
        state.pumpSn = sn;
        return;
      }
    }
    state.bindDevice = null;
    state.pumpSn = '';
  }

  Future<String> _resolveStartTime() async {
    final bindTime = state.bindDevice?.bindTime.trim();
    if (bindTime != null && bindTime.isNotEmpty) {
      return bindTime;
    }
    final bindMs = await PumpBindTimeHelper.resolveBindTimeMs(state.pumpSn);
    if (bindMs > 0) {
      return PumpDateUtils.formatEpochToSecondStorage(bindMs);
    }
    return '';
  }

  Future<void> _fetchRecords({required bool reset}) async {
    if (reset) {
      pageNum = 1;
      state.loading = true;
      state.showNoMoreFooter = false;
      update();
    }
    if (state.pumpSn.isEmpty) {
      state.dayRows = [];
      state.emptyTip = '未绑定胰岛素泵';
      state.loading = false;
      state.enablePullUp = false;
      state.showNoMoreFooter = false;
      update();
      return;
    }
    // 手动输入 SN 的本地占位（status=3）尚未服务端绑定，不请求历史接口。
    final bindDevice = state.bindDevice;
    if (bindDevice != null && UtouchPumpSnLocalBind.isPendingSnBind(bindDevice)) {
      LogUtil().logI(
        tag: tag,
        msg: 'skip pumpDataByDate: pending SN bind sn=${state.pumpSn}',
      );
      state.dayRows = [];
      state.emptyTip = '无胰岛素记录';
      state.loading = false;
      state.enablePullUp = false;
      state.showNoMoreFooter = false;
      update();
      return;
    }

    final params = <String, dynamic>{
      'pumpSn': state.pumpSn,
      'pageNum': pageNum,
      'pageSize': pageSize,
      'startTime': await _resolveStartTime(),
      'endTime': MyDateUtil.formatyDateMdHmss(DateTime.now()),
    };
    final patientId = state.patient?.patientId;
    if (patientId != null && patientId > 0) {
      params['patientId'] = patientId;
    }

    final ResultBean ret =
        await HttpManager().post(CommonNetUrl.pumpDataByDate, params: params);
    state.loading = false;

    if (ret.isSuccess()) {
      final data = JsonConvert.fromJsonAsT<PumpDataByDateEntity>(ret.content) ??
          PumpDataByDateEntity();
      final rows = data.rows ?? [];
      if (reset) {
        state.dayRows = rows;
      } else {
        state.dayRows.addAll(rows);
      }
      state.emptyTip = state.dayRows.isEmpty ? '无胰岛素记录' : '';
      _updatePaginationState(data, rows.isEmpty && !reset);
    } else {
      LogUtil().logE(
        tag: tag,
        msg: 'fetch pump dataByDate failed: ${ret.message ?? 'unknown'}',
      );
      if (reset) {
        state.dayRows = [];
        state.emptyTip = ret.message?.isNotEmpty == true
            ? ret.message!
            : '加载失败';
        state.enablePullUp = false;
        state.showNoMoreFooter = false;
      } else {
        pageNum = pageNum > 1 ? pageNum - 1 : 1;
      }
    }
    update();
  }

  bool _hasNextPage(PumpDataByDateEntity data, List<PumpDataByDateDayRow> rows) {
    if (data.hasNextPage == true) {
      return true;
    }
    if (data.hasNextPage == false) {
      return false;
    }
    if (data.total != null) {
      return pageNum * pageSize < data.total!;
    }
    return rows.length >= pageSize;
  }

  void _updatePaginationState(PumpDataByDateEntity data, bool loadMoreEmpty) {
    final rows = data.rows ?? [];
    final hasNext = !loadMoreEmpty && _hasNextPage(data, rows);
    state.enablePullUp = hasNext;
    state.showNoMoreFooter = !hasNext;
  }

  Future<void> refreshList() async {
    await _loadDeviceContext();
    await _fetchRecords(reset: true);
  }

  Future<void> loadMore() async {
    if (!state.enablePullUp || state.isLoadingMore) {
      return;
    }
    state.isLoadingMore = true;
    update();
    pageNum++;
    await _fetchRecords(reset: false);
    state.isLoadingMore = false;
    update();
  }

  bool onScrollNotification(ScrollNotification notification) {
    if (!state.enablePullUp || state.isLoadingMore) {
      return false;
    }
    if (notification is ScrollEndNotification &&
        notification.metrics.extentAfter < 120) {
      loadMore();
    }
    return false;
  }

  bool get showListFooter =>
      state.isLoadingMore || state.showNoMoreFooter || state.enablePullUp;
}
