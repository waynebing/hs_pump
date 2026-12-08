import 'package:drift/drift.dart';

class CgmData extends Table {
  IntColumn get id => integer().autoIncrement().nullable()();
  IntColumn get appId => integer().nullable()();
  IntColumn get patientId => integer()();
  IntColumn get deptId => integer().nullable()();
  IntColumn get index => integer()();
  //测量值
  RealColumn get value => real()();
  TextColumn get measureTime => text()();
  TextColumn get startTime => text().nullable()();
  //数据类型：1-正常测量值；2-测量值为0的计算值；3-补充数据的值；5-当前CGM血糖值；6-已添加到BGM的当前CGM血糖值
  IntColumn get dataType => integer()();
  TextColumn get cgmSN => text()();
  TextColumn get readerSN => text().nullable()();
  TextColumn get manufactor => text()();
  //判断是否需要上传的数据
  BoolColumn get needUpload => boolean().withDefault(Constant(false))();

  //原始值
  RealColumn get originalValue => real().nullable()();
}