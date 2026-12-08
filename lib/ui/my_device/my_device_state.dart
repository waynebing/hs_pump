import 'package:dio/dio.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/entity/bluetooth_device_entity.dart';
import 'package:ecare_health_flutter/entity/cgm_algorithm_data_entity.dart';
import 'package:ecare_health_flutter/entity/device_entity.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:wheel_picker/wheel_picker.dart';

class MyDeviceState {
  MyDeviceState() {
    ///Initialize variables
  }

  List<DeviceEntity> mDeviceList = []; //配置中的设备列表
  List<BindDeviceData> mBindUtouchPumpDeviceList = []; //已绑定的联影蓝牙泵
  List<WheelPickerController> mWheelControllerList = [];
  final wheelStyle = WheelPickerStyle(
    itemExtent: 35.w, //item高度
    squeeze: 1.0,
    diameterRatio: 3,//曲率
    surroundingOpacity: 0.2,//未选中项的不透明度
    magnification: 1.06,//选中项的放大系数
  );
  //下一步按钮是否可点击
  bool nextButtonEnable = true;
  //是否选中胰岛素泵选项
  bool pumpSelect = false;
  //是否点击了下一步
  bool clickNextButton = false;
  //是否点击了绑定
  bool clickBindButton = false;

  List<BindDeviceData> mBindBloodLipidList = []; //已绑定的血脂设备
  //下一步按钮是否可点击
  bool nextBloodLipidButtonEnable = true;
  //是否选中血脂选项
  bool bloodLipidSelect = false;
  //是否点击了下一步
  bool clickBloodLipidNextButton = false;
  //是否点击绑定了4G生化分析仪
  bool clickBind4GButton = false;
  //选中的血脂设备通信的方式 1:4G 2:蓝牙 3:NFC
  int bloodLipidMethod = 1;
  //是否已绑定了生化分析仪
  bool isBindBloodLipid = false;
  //是否连接蓝牙生化分析仪
  bool isConnected = false;
  //绑定的生化分析仪设备名
  String mDeviceName = '';
  //绑定的生化分析仪设备SN
  String mDeviceSn = '';
  //绑定的生化分析仪设备mac
  String mDeviceMac = '';
  //设备类型
  String analyzerEquipmentType = '';
  //绑定生化分析仪倒计时文字
  String bindBloodLipidCompleteText = '完成（10s）';
  //选中的设备下标
  int selectDeviceIndex = 0;
  //选中的生化分析仪下标
  int selectBloodLipidIndex = 0;
  //是否显示蓝牙连接弹窗
  bool showBleConnectDialog = false;

  //绑定的CGM SN号
  String cgmSN = '';
  String cgmDeviceName = '';
  //选中CGM血糖选项
  bool cgmSelect = false;
  List<BindDeviceData> mBindCgmList = []; //已绑定的CGM设备
  //Eaglenos CGM
  BluetoothDeviceEntity? bluetoothDevice;
  //CGM启动时间
  String? mStartTime;
  //绑定CGM设备成功
  bool bindCgmSuccess = false;
  //CGM绑定弹窗显示返回按钮
  RxBool showBackButton = false.obs;
  //CGM绑定弹窗文字提示
  RxString bindCGMContent = ''.obs;
  //CGM绑定错误信息显示
  RxBool showErrorInfo = false.obs;
  //绑定成功
  RxBool showSuccessInfo = false.obs;
  //接口获取到的CGM设备参数
  CgmAlgorithmDataEntity? cgmAlgorithmData;
  //取消网络请求
  CancelToken? getConnCodeCancel;
  //显示CGM绑定弹窗
  bool showBindEaglenosDialog = false;
  //点击右上角关闭按钮, 显示停止连接提醒弹窗
  bool canShowCloseDialog = false;
  //晶捷CGM断开重连次数
  int reConnectCount = 0;
}
