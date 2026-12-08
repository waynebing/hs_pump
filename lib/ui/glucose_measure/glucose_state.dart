import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/entity/bluetooth_device_entity.dart';

class GlucoseMeasureState {
  GlucoseMeasureState() {
    ///Initialize variables
  }

  //初始化时间, 单位:秒 ; 一小时60分钟*60秒
  int initTime = 60*60;
  //CGM设备类型
  int sensorType = 0;
  //探头状态
  int? cgmState;
  String? cgmSN;
  //蓝牙CGMmac地址
  String? cgmMac;
  //Libre2鉴权key值
  String? longKey;
  var sensorState = '';
  var realGlucose = '--';
  var measureTime = '';
  var measureColor = COLOR_666666;
  bool iconClockVisible = false;
  String iconClockImage = ImageConfig.icon_clock;
  var inRange = '--';
  var glucoseAverage = '--';
  HSPatientModelData? patient;
  List<CgmDataData> mCgmDataList = [];
  CgmDataData? mRealTimeData;
  String? imageUrl;
  //正在获取CGM报告
  bool isGetReportUrl = false;
  //正在获取CGM数据
  bool isGetCGMData = false;
  //是否重复播放声音
  bool isLoop = true;
  //是否正在同步数据
  bool isSyncCgmData = false;
  //绑定的CGM设备
  List<BindDeviceData> mBindDeviceList = [];
  //iOS是否自动弹出NFC扫描的弹窗
  bool isAutoOpenSensor = true;

  //趋势图时间范围(小时): 3 / 6 / 12 / 24
  int chartHours = 6;

  //预热期间数据最后一条的序号
  int warmUpLastIndex = 20;
  //Eaglenos CGM
  BluetoothDeviceEntity? bluetoothDevice;
}
