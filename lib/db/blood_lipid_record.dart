//血脂
import 'package:drift/drift.dart';

class BloodLipidRecord extends Table {
  //数据库表id
  IntColumn get id => integer().autoIncrement().nullable()();
  //测量序号
  IntColumn get index => integer().nullable()();
  //测量时间
  TextColumn get measureTime => text()();
  //总胆固醇 2位小数（mmol/l）
  RealColumn get mTc =>real().nullable()();
  //甘油三酯 2位小数 （mmol/l）
  RealColumn get mTg =>real().nullable()();
  //高密度脂蛋白胆固醇 2位小数 （mmol/l）
  RealColumn get mHdlC =>real().nullable()();
  //低密度脂蛋白胆固醇 2位小数 （mmol/l）
  RealColumn get mLdlC =>real().nullable()();
  //总胆固醇除以高密度脂蛋白胆固醇 2位小数
  RealColumn get mTcHdlC =>real().nullable()();
  //测量温度 1位小数
  RealColumn get mTemperature =>real().nullable()();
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
  //是否需要上传
  BoolColumn get needUpload => boolean().withDefault(Constant(true))();
}