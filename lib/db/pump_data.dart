import 'package:drift/drift.dart';

//胰岛素泵基础信息
class PumpStatusInfo extends Table {
  //数据库表id
  IntColumn get id => integer().autoIncrement().nullable()();

  //泵sn号
  TextColumn get pumpSN => text()();

  //电量
  RealColumn get pumpBattery => real().nullable()();

  //泵当前时间 格式'yyyy-MM-dd HH:MM:ss'
  TextColumn get pumpTime => text()();

  //剩余药量
  //剩余药量，落库四舍五入保留1位小数
  RealColumn get pumpRemainingDosage =>real().nullable()();
  //设备状态
  IntColumn get pumpStatus => integer().nullable()();
  //总药量
  RealColumn get pumpTotalDosage =>real().nullable()();
}

//基础率表
class PumpBasalRecords extends Table {
  //数据库表id
  IntColumn get id => integer().autoIncrement().nullable()();
  //泵sn号
  TextColumn get pumpSN => text()();
  //开始时间
  TextColumn get startTime => text()();
  //结束时间
  TextColumn get endTime => text()();
  //基础率,落库四舍五入保留3位小数
  RealColumn get baseRate =>real().nullable()();
  //基础率类型，1：基础，2：临时
  IntColumn get basalType => integer().withDefault(const Constant(1))();
  //记录在泵里面的下标
  TextColumn get recordIndex => text().withDefault(const Constant(''))();
  //需要上传
  BoolColumn get needUpload => boolean().withDefault(Constant(true))();
}

//大剂量表
class PumpBolusRecords extends Table {
  //数据库表id
  IntColumn get id => integer().autoIncrement().nullable()();
  //泵sn号
  TextColumn get pumpSN => text()();
  //大剂量注射时间
  TextColumn get measureTime => text()();
  //大剂量注射的剂量，单位U，落库四舍五入保留3位小数
  RealColumn get dose =>real().nullable()();
  //方波大剂量结束时间
  TextColumn get measureEndTime => text().nullable()();
  //目标剂量（方波/双波）
  RealColumn get targetDosage => real().nullable()();
  //大剂量类型，1：常规，2：方波，3：双波
  IntColumn get bolusType => integer().withDefault(const Constant(1))();
  //记录在泵里面的下标
  TextColumn get recordIndex => text().withDefault(const Constant(''))();
  //需要上传
  BoolColumn get needUpload => boolean().withDefault(Constant(true))();
}

//报警表
class PumpAlert extends Table {
  //数据库表id
  IntColumn get id => integer().autoIncrement().nullable()();
  //泵sn号
  TextColumn get pumpSN => text()();
  //泵报警时间 格式'yyyy-MM-dd HH:MM:ss'
  TextColumn get alertTime => text()();
  //协议报警码 1-8（HTTP alarmType）；见 pump_alarm_reference.dart
  IntColumn get alertType => integer()();
  //报警状态：0-结束 1-产生（HTTP alarmStatus）
  IntColumn get alarmStatus => integer().withDefault(const Constant(1))();
  //需要上传
  BoolColumn get needUpload => boolean().withDefault(Constant(true))();
}