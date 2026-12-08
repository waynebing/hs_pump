import 'package:ecare_health_flutter/pump/common/model/pump_basal_mode_snapshot.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_segment.dart';

export 'package:ecare_health_flutter/pump/common/model/pump_basal_mode_snapshot.dart';

/// 基础率设置页共享状态（联影泵 / 贴敷泵段法 UI 共用）。
class PumpBasalSettingState {
  static const List<int> segmentModeOptions = [1, 2, 3, 6, 24];

  /// null 表示当前为泵/custom 配置，未选中任何 n 段法。
  int? selectedModeCount;

  /// 当前逻辑段数（custom 时由泵数据合并结果决定；n 段法固定为模板段数）。
  int segmentCount = 1;

  int selectedSegmentIndex = 0;

  /// 24 段法图表当前页（每页 6 段，共 4 页）。
  int chartPageIndex = 0;

  /// 结构变化后递增，用于图表 PageView 与 [chartPageIndex] 对齐重建。
  int chartPagerEpoch = 0;

  List<PumpBasalSegment> segments = [];

  /// 各逻辑段的结束时间（长度 segmentCount - 1）；最后一段固定到 24:00。仅一段时可通过修改结束时间拆段。
  List<int> logicalEndMinutes = [];

  /// 各逻辑段基础率（长度 segmentCount）。
  List<double> logicalRates = [];

  /// 泵侧 48 段基础率原始数据。
  List<double> profile48 = [];

  /// 自定义（非 n 段法）配置快照。
  PumpBasalModeSnapshot? customSnapshot;

  /// 各段法独立配置，key 为 segmentCount（1/2/3/6/24）。
  final Map<int, PumpBasalModeSnapshot> modeSnapshots = {};

  bool saving = false;

  /// 泵上报的基础率上限（U/h）；null 表示尚未读到，输入阶段暂用默认上限。
  double? maxBasalUnitsPerHour;

  /// 本地有未保存修改或用户已选中/交互时为 true，泵同步刷新时不覆盖界面数据。
  bool hasUnsavedChanges = false;

  bool get isCustom => selectedModeCount == null;
}
