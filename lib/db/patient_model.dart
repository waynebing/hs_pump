import 'package:drift/drift.dart';

class HSPatientModel extends Table{
  IntColumn get id => integer().autoIncrement()();
  IntColumn get patientId => integer()();
  TextColumn get patientName => text()();
  TextColumn get mobile => text().nullable()();
  TextColumn get bedNum => text().nullable()();
  IntColumn get doctorId => integer().nullable()();
  TextColumn get doctorName => text().nullable()();
  RealColumn get meatureValue => real().nullable()();
  //患者最新血糖值类型：1--当天最新的BGM血糖，2--当天最新的CGM血糖
  IntColumn get bloodGlucoseType => integer().nullable()();
  TextColumn get measureTime => text().nullable()();
  TextColumn get measurePeriod => text().nullable()();
  TextColumn get wristbandCode => text().nullable()();
  //住院号
  TextColumn get hospitalizedNum => text().nullable()();
  TextColumn get deptName => text().nullable()();
  IntColumn get parentDeptId => integer().nullable()();
  TextColumn get deptId => text().nullable()();
  TextColumn get measurePeriodName => text().nullable()();
  TextColumn get adviceName => text().nullable()();
  IntColumn get taskNumber => integer().nullable()();
  TextColumn get birth => text().nullable()();
  IntColumn get age => integer().nullable()();
  TextColumn get cgmSn => text()();
  TextColumn get cgmStartTime => text()();
  //当前cgmSn的疗程状态：1-疗程中，2-疗程结束
  IntColumn get cgmStudyStatus => integer()();
  //cgm血糖值最新一条数据的序列号，用于NFC扫描时传入读取血糖数据的起始点
  IntColumn get cgmDataOffset => integer()();
  //1:未启动  2:启动中 3:运行中 4:已过期 5:已结束 6:探头异常 7:读取数据异常 8:不识别的nfc设备 9:实时血糖无效(App层)
  IntColumn get cgmStatus => integer().nullable()();
  //性别 0:男 1:女 2:未知
  TextColumn get sex => text().nullable()();
  //身份证号
  TextColumn get idCard => text().nullable()();
  //患者识别码
  TextColumn get identificationCode => text().nullable()();
  //糖尿病类型,1:正常,2:糖尿病前期,3:1型糖尿病,4:2型糖尿病,5:妊娠糖尿病
  TextColumn get diabetesType => text().nullable()();
  //医院Id
  TextColumn get hospitalId => text().nullable()();
  //医院名称
  TextColumn get hospitalName => text().nullable()();
  //绑定的CGM类型 1:LibreH  2:Libre2
  IntColumn get sensorType => integer().nullable()();

  //AI用户登录id
  TextColumn get aiUserId => text().nullable()();
}