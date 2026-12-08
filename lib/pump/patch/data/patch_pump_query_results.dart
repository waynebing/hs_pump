import 'package:ecare_health_flutter/db/base/database_manage.dart';

/// 贴敷泵历史查询结果：直接使用联影泵 SQLite 行模型，不再单独定义记录类型。
class PatchPumpLocalInfusionRecords {
  const PatchPumpLocalInfusionRecords({
    required this.basalRecords,
    required this.bolusRecords,
  });

  final List<PumpBasalRecord> basalRecords;
  final List<PumpBolusRecord> bolusRecords;
}
