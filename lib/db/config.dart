import 'package:drift/drift.dart';

//设备表
class Device extends Table {
  //数据库表id
  IntColumn get id => integer().autoIncrement().nullable()();

  //设备类型：cgm、pump、bgm、bloodLipid
  TextColumn get categoryType => text()();

  //设备类型名称（与设备类型对应，界面显示用）：CGM血糖、胰岛素泵、BGM血糖、血脂
  TextColumn get categoryName => text()();

  //设备型号
  TextColumn get equipmentType => text()();

  //设备型号名称（与设备型号对应，界面显示用）
  TextColumn get equipmentName => text()();

  //设备厂商
  TextColumn get manufacturer => text()();

  //设备通讯方式：4G，蓝牙，NFC
  TextColumn get communicationMethod => text()();
}

class MeasurePeriodModel extends Table {
  //数据库表id
  IntColumn get id => integer().autoIncrement().nullable()();

  //时段
  TextColumn get measurePeriod => text()();

  //显示时段名
  TextColumn get displayName => text()();

  //开始时间，格式HH:mm
  TextColumn get startTime => text()();

  //结束时间，格式HH:mm
  TextColumn get endTime => text()();

  //范围值最大值
  RealColumn get maxValue => real()();

  //范围值最小值
  RealColumn get minValue => real()();

  //偏高值颜色
  TextColumn get highColor => text()();

  //偏低值颜色
  TextColumn get lowColor => text()();
}
