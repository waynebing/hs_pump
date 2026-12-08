import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:flutter/material.dart';

class BgmGlucoseState {
  BgmGlucoseState() {
    ///Initialize variables
  }

  //已绑定的设备
  BindDeviceData? device;
  //绑定的生化分析仪设备名
  String mDeviceName = '';
  //绑定的生化分析仪设备SN
  String mDeviceSn = '';
  //绑定的生化分析仪设备mac
  String mDeviceMac = '';
  //绑定的生化分析仪是否是蓝牙设备
  bool isBluetoothDevice = false;
  //患者
  HSPatientModelData? patient;

  //血糖测量数据
  BloodGlucoseRecordData? glucoseRecordData;
  //血糖值字体颜色
  Color? glucoseColor;
  //圆环颜色
  Color? ringColor;
  //血糖显示值
  String glucoseValue = '-.-';
  //时段
  String glucosePeriod = '';
  String glucosePeriodName = '';
  double periodMin = 0;
  double periodMax = 0;
  //时段集合
  List<MeasurePeriodModelData> measurePeriodList = [];
  //是否手动选择时段
  bool isManualChangePeriod = false;

  //血糖历史数据页码
  int pageSize = 100;
  int pageNum = 1;

  //最新一条血糖数据页码
  int latestPageSize = 1;
  int latestPageNum = 1;

  //BGM血糖历史
  List<BloodGlucoseRecordData> mBGMDataList = [];
  //测量时间
  String measureTime = '';

  //当前时段选中下标
  int selectPeriodIndex = 0;

  String launcherTime = '';

  //图表纵坐标最大值
  double maxY = 25;
  //图表纵坐标间隔
  double intervalY = 5;
}
