import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/entity/pump_data_by_date_entity.dart';

class UtouchInsulinRecordState {
  HSPatientModelData? patient;
  BindDeviceData? bindDevice;
  String pumpSn = '';
  List<PumpDataByDateDayRow> dayRows = [];
  String emptyTip = '';
  bool loading = true;
  /// 是否还有下一页可加载。
  bool enablePullUp = false;
  /// 无下一页时展示「没有更多数据」。
  bool showNoMoreFooter = false;
  bool isLoadingMore = false;
}
