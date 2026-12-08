import 'package:drift/drift.dart';

/// 贴敷泵植入成功时刻，按泵 SN 一条记录。
class PatchPumpWear extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get pumpSN => text()();

  /// 植入成功时间，格式 `yyyy-MM-dd HH:mm:ss`。
  TextColumn get insertedAt => text()();
}
