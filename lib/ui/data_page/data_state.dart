import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/entity/blue_data_entity.dart';
import 'package:flutter/material.dart';

class DataState {
  DataState() {
    ///Initialize variables
  }

  //命令字--测量数据
  final int CMD_MEASURE_DATA = 0x01;
  //命令字--步骤状态
  final int CMD_STEP = 0x02;
  //命令字--异常信息
  final int CMD_ABNORMAL_INFO = 0x03;
  StringBuffer mRawDataTemp = StringBuffer();

  //是否有顶部tab
  bool hasTab = false;
  int currentIndex = 0;
  /// 为 false 时禁止 PageView 横向滑动（如图表触摸中）。
  bool pageViewScrollEnabled = true;
  List<Widget> pages = [];
  //已绑定的联影蓝牙胰岛素泵
  List<BindDeviceData> mUtouchPumpDeviceList = [];
  //已绑定的生化分析仪
  List<BindDeviceData> mBloodLipidDeviceList = [];
  //生化分析仪
  BindDeviceData? mBloodLipidDevice;
  //是否需要进行缓存
  bool needTempBleData = true;
  //缓存的测量数据
  Map<String,BleDataEntity> bleDataMap = {};
}
