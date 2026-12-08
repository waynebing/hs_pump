//BGM血糖
import 'package:drift/drift.dart';

class BloodGlucoseRecord extends Table {
  //数据库表id
  IntColumn get id => integer().autoIncrement().nullable()();
  //测量序号
  IntColumn get index => integer().nullable()();
  //测量时间
  TextColumn get measureTime => text()();
  //测量值
  RealColumn get value =>real().nullable()();
  //设备SN号
  TextColumn get deviceSN => text().nullable()();
  //患者id
  IntColumn get patientId => integer().nullable()();
  //是否是质控
  BoolColumn get isQc => boolean().withDefault(Constant(false))();
  //数据类型 1:手动新增 2:设备上传
  IntColumn get dataSource => integer()();
  //设备类型
  TextColumn get equipmentType => text().nullable()();
  //时段
  TextColumn get measurePeriod => text()();
  //数据id
  IntColumn get glucoseId => integer().nullable()();

  //是否需要上传
  BoolColumn get needUpload => boolean().withDefault(Constant(true))();
}