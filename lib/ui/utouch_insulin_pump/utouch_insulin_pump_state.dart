import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/entity/pump_data_entity.dart';
import 'package:fl_chart/fl_chart.dart';

class UtouchInsulinPumpState {
  List<BindDeviceData> mDeviceList = [];
  String pumpSn = '';
  String pumpMac = '';
  bool bleConnected = false;
  bool syncing = false;
  String connectStatusText = '';

  PumpDataEntity? pumpData;
  PumpDataPumpBaseInfo pumpBaseInfo = PumpDataPumpBaseInfo();

  /// 当前基础率 U/h（§0x02B3 分段状态；未运行或暂停时 < 0 展示 --）
  double currentBasal = -1;

  /// 最近大剂量
  double lastBolusDose = -1;
  /// 最近大剂量完成时间（展示用，优先结束时间）。
  String lastBolusMeasureTime = '';

  /// 四通道实时报警文案（0x0206，不含输注暂停）。
  String alarmWarnText = '';

  /// 当前报警是否为紧急档（否则为普通报警样式）。
  bool alarmUrgent = false;

  /// 0x0303 输注是否暂停。
  bool deliveryPaused = false;

  /// 暂停/恢复指令下发中。
  bool infusionControlPending = false;

  /// CGM 图谱
  HSPatientModelData? patient;
  String? cgmSN;
  List<CgmDataData> mCgmDataList = [];
  CgmDataData? mRealTimeData;

  /// 图谱时间窗口（小时）：3 / 6 / 12 / 24，默认 12。
  int chartHours = 12;

  /// 图谱曲线可见性（图例点击切换）。
  bool showGlucoseChart = true;
  bool showBasalChart = true;
  bool showBolusChart = true;

  /// 胰岛素图谱纵轴（默认 maxY=10、步长 2；峰值≥10 时步长 5 阶梯上扩）
  double insulinMaxY = 10;
  double insulinIntervalY = 2;

  List<FlSpot> insulinSpots = [];
  List<FlSpot> glucoseSpots = [];
}
