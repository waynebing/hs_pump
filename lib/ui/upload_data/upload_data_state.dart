import 'dart:async';

import 'package:bluetooth_low_energy/bluetooth_low_energy.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';

class UploadDataState {
  UploadDataState() {
    ///Initialize variables
  }
  // Bluetooth UUIDs
  final String uuidServer = "0000fff0-0000-1000-8000-00805f9b34fb";
  final String uuidCharNotify = "0000fff1-0000-1000-8000-00805f9b34fb";
  final String uuidCharWrite = "0000fff2-0000-1000-8000-00805f9b34fb";
  final String uuidDescriptor = "00002902-0000-1000-8000-00805f9b34fb";
  //蓝牙名称
  String bluetoothName = '';
  final String appName = 'eCare';
  //二维码时间戳后四位
  String millLast = '';
  //手机号后四位
  String mobileLast = '';
  //厂家信息,需重新自定义,505是其他厂家信息
  final int manufacturerId = 505;
  final List<int> manufacturerSpecificData = [0x00, 0x4d, 0x6f, 0x62, 0x69, 0x6c, 0x65, 0x20, 0x4d, 0x30, 0x30, 0x30, 0x31, 0x00];
  //包头
  final int packetHead = 0x02;
  //包尾
  final int packetEnd = 0x03;
  //命令字
  final int cgmBaseInfoCommand = 0x01;//CGM基本信息
  final int glucoseInfoCommand = 0x02;//CGM血糖数据
  final int pumpBaseInfoCommand = 0x03;//胰岛素泵基本信息
  final int pumpBasalCommand = 0x04;//基础率记录
  final int pumpBolusCommand = 0x05;//大剂量记录
  final int pumpAlertCommand = 0x06;//胰岛素泵报警记录
  final int endCommand = 0xFF;//通知数据传输结束
  //CGM设备状态
  final int cgmInitState = 0x01; //初始化
  final int cgmRunningState = 0x02; //运行中
  final int cgmEndedState = 0x03; //已结束
  final int cgmErrorState = 0x04; //探头异常

  // 协议 v1.0 胰岛素泵设备状态（命令 0x03）
  final int pauseState = 0x01; // 暂停输注
  final int linJiState = 0x02; // 临基输注中
  final int squareState = 0x03; // 方波输注中
  final int basicState = 0x04; // 基础输注中
  final int manualBolusState = 0x05; // 手动大剂量中
  final int noMedicineState = 0x06; // 药完
  final int lowBatteryState = 0x07; // 低电量
  final int exceedDailyState = 0x08; // 超出日总量
  final int screwResetState = 0x09; // 螺杆复位中
  final int exhaustState = 0x0A; // 排气中
  final int blockState = 0x0B; // 阻塞
  // 大剂量类型（命令 0x05，v1.2）
  final int manualBolus = 0x01; // 手动大剂量（7 字节/条）
  final int squareBolus = 0x02; // 方波大剂量（13 字节/条）
  final int dualBolus = 0x03; // 双波大剂量（13 字节/条）
  final int TIME_OUT = 30;

  HSPatientModelData? patient;
  BindDeviceData? bindCGMDevice;
  // 协议 v1.0：每包最多 5 条
  int limitGlucoseCount = 5;
  //每次蓝牙传输的胰岛素数据条数
  int limitPumpCount = 5;
  //已绑定的CGM血糖数据
  List<CgmDataData> mCgmDataList = [];
  //已绑定的胰岛素泵
  BindDeviceData? bindPumpDevice;
  //胰岛素泵基础信息
  PumpStatusInfoData? pumpStatusInfo;
  //当前基础率 U/h（联影泵实时缓存，对齐 HTTP basalRate）
  double? pumpCurrentBasalRate;
  //基础率信息
  List<PumpBasalRecord> pumpBasalList = [];
  //大剂量信息
  List<PumpBolusRecord> pumpBolusList = [];
  //报警记录
  List<PumpAlertData> pumpAlertList = [];

  //上传状态 0:空闲 1:正在上传 2:上传成功 3:上传失败
  int uploadState = 0;
  //上传结果倒计时,单位:秒
  int uploadResultTime = 10;
  //上传成功或失败后自动关闭倒计时
  Timer? timer;
  //上传超时倒计时,单位:秒
  int uploadTimeout = 30;
  //上传成功或失败后自动关闭倒计时
  Timer? timeoutTimer;
  //蓝牙中心设备相关
  Central? notifyCentral;
  GATTCharacteristic? notifyCharacteristic;
  bool notifyState = false;
}
