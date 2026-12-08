import 'package:drift/drift.dart';

class BindDevice extends Table {
  IntColumn get id => integer().autoIncrement()();
  //患者id
  IntColumn get patientId => integer()();
  //设备SN号
  TextColumn get deviceSN => text()();
  //类别名称,CGM血糖、胰岛素泵、BGM血糖、血脂等
  TextColumn get categoryName => text()();
  //类别类型,cgm、pump、bgm、bloodLipid
  TextColumn get categoryType => text()();
  //设备名称全称，例如联影550S
  TextColumn get equipmentName => text()();
  //设备厂商
  TextColumn get manufacturer => text()();
  //设备类型，例如 uAP_550s
  TextColumn get equipmentType => text()();
  //设备绑定时间
  TextColumn get bindTime => text()();
  //通讯方式 1:4G 2:蓝牙 3:NFC
  IntColumn get communicationMethod => integer()();

  //1:绑定 2:解绑
  TextColumn get status => text().withDefault(const Constant('1'))();
  //解绑时间
  TextColumn get unBindTime => text().nullable()();
  //设备名
  TextColumn get deviceName => text().nullable()();
  //设备mac地址
  TextColumn get deviceMac => text().nullable()();
  // 离线绑定设备, 是否需要上传
  BoolColumn get needUpload => boolean().withDefault(Constant(false))();
}