import 'dart:ui';

import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/entity/blue_data_entity.dart';

class BiochemicalState {
  BiochemicalState() {
    ///Initialize variables
  }

  //数据包头
  static final int PACKET_HEADER = 0x02;
  //数据包尾
  static final int PACKET_END = 0x03;
  //命令字--测量数据
  final int CMD_MEASURE_DATA = 0x01;
  //命令字--步骤状态
  final int CMD_STEP = 0x02;
  //命令字--异常信息
  final int CMD_ABNORMAL_INFO = 0x03;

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
  //血脂测量结果
  BloodLipidRecordData? lipidRecordData;
  //尿酸测量结果
  UricAcidRecordData? uricAcidRecordData;
  //血酮测量结果
  KetoneRecordData? ketoneData;

  //总胆固醇颜色
  Color? tcColor;
  //总胆固醇显示值
  String tcValue = '';
  //甘油三酯颜色
  Color? tgColor;
  //甘油三酯显示值
  String tgValue = '';
  //高密度胆固醇颜色
  Color? hdlColor;
  //高密度胆固醇显示值
  String hdlValue = '';
  //低密度胆固醇颜色
  Color? ldlColor;
  //低密度胆固醇显示值
  String ldlValue = '';
  //TC/HDL颜色
  Color? tcHdlColor;
  //TC/HDL显示值
  String tcHdlValue = '';
  //尿酸值颜色
  Color? uricAcidColor;
  //尿酸显示值
  String uricAcidValue = '';
  //血酮颜色
  Color? ketoneColor;
  //血酮显示值
  String ketoneValue = '';
  Map<String,BleDataEntity> bleDataMap = {};
}
