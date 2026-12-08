import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bluetooth_low_energy/bluetooth_low_energy.dart';
import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_widget/loading_dialog.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/permission_utils.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:bluetooth_low_energy/bluetooth_low_energy.dart' as ble;

import 'upload_data_state.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';

import 'upload_hospital_protocol_mapper.dart';
import 'package:ecare_health_flutter/pump/utouch/status/pump_basal_segment_live_rate.dart';

class UploadDataLogic extends BaseGetxController {
  final String TAG = 'UploadDataLogic';
  final UploadDataState state = UploadDataState();

  //蓝牙外设相关
  late final PeripheralManager _manager;

  //是否启用
  bool _advertising = false;

  //蓝牙状态监听
  late final StreamSubscription _stateChangedSubscription;

  //读
  late final StreamSubscription _characteristicReadRequestedSubscription;

  //写
  late final StreamSubscription _characteristicWriteRequestedSubscription;

  //通知
  late final StreamSubscription _characteristicNotifyStateChangedSubscription;

  late BuildContext context;

  void setContext(BuildContext context) {
    this.context = context;
  }

  @override
  void onInit() {
    super.onInit();
    WakelockPlus.enable();
  }

  @override
  void onReady() async {
    super.onReady();
    state.uploadTimeout = state.TIME_OUT;
    await _getPatientInfo(); //患者信息
    await _getPumpInfo(); //胰岛素泵信息
    await _getCGMInfo(); //CGM信息
    String mobile = state.patient?.mobile ?? '';
    if (mobile.isNotEmpty) {
      state.mobileLast = mobile.length > 4 ? mobile.substring(mobile.length - 4) : mobile;
    }
    String milliseconds = '${DateTime.now().millisecondsSinceEpoch}';
    if (milliseconds.isNotEmpty) {
      state.millLast = milliseconds.length > 4 ? milliseconds.substring(milliseconds.length - 4) : milliseconds;
    }
    state.bluetoothName = state.appName + state.mobileLast + state.millLast;
    update();

    //Android 需要打开位置服务
    if(Platform.isAndroid) {
      //第一次初始化 显示权限说明弹窗
      String firstUpload = await LocalStorage.get(LocalStorageKey.FIRST_REQUEST_PERMISSION) ?? '';
      if(firstUpload.isEmpty) {
        List<Permission> permissions = [];
        var bluetoothStatus = await Permission.bluetooth.status;
        if(!bluetoothStatus.isGranted) {
          permissions.add(Permission.bluetooth);
        }

        var locationStatus = await Permission.location.status;
        if(!locationStatus.isGranted) {
          permissions.add(Permission.location);
        }
        await PermissionUtils.checkPermissionTip([Permission.bluetooth,Permission.location], () async {
          //初始化蓝牙
          initBluetooth();
        });
        //检测位置开关
        bool isEnabled = await Geolocator.isLocationServiceEnabled();
        if (!isEnabled) {
          _showGpsRequiredDialog();
        }
        LocalStorage.save(LocalStorageKey.FIRST_REQUEST_PERMISSION,'1');
      } else {
        //初始化蓝牙
        initBluetooth();
        //检测位置开关
        bool isEnabled = await Geolocator.isLocationServiceEnabled();
        if (!isEnabled) {
          _showGpsRequiredDialog();
        }
      }
    } else {
      //初始化蓝牙
      initBluetooth();
    }
  }

  @override
  void onClose() {
    LogUtil().logE(tag: TAG, msg: 'onClose');
    //释放资源
    unInitListener();
    stopAdvertising(true);
    _stopTimer();
    _stopTimeoutTimer();
    WakelockPlus.disable();
    super.onClose();
  }

  Future<void> initBluetooth() async {
    _manager = PeripheralManager();
    initListener();
    if(bluetoothState == BluetoothLowEnergyState.poweredOn) {
      LogUtil().logE(tag: TAG, msg: 'onReady bluetoothState = poweredOn, startAdvertising()');
      startAdvertising();
    }
    update();
  }

  Future<void> _showGpsRequiredDialog() async {
    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8.w),
        ),
        title: Text(
          "位置服务",
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            fontWeight: FontWeight.bold,
            color: COLOR_333333,
          ),
        ),
        content: Text(
          "连接蓝牙设备需要开启位置服务",
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_14,
            color: COLOR_333333,
          ),
        ),
        actionsPadding: EdgeInsets.zero,
        actions: [
          Column(
            children: [
              Container(height: 1.w, width: double.infinity, color: COLOR_CDCDCD),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      splashColor: Colors.transparent,
                      highlightColor: Colors.transparent,
                      onTap: () {
                        Navigator.pop(context);
                      },
                      child: Container(
                        height: 55.w,
                        alignment: Alignment.center,
                        child: Text(
                          '取消',
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_14,
                            color: COLOR_999999,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Container(height: 55.w, width: 1.w, color: COLOR_CDCDCD),
                  Expanded(
                    child: InkWell(
                      splashColor: Colors.transparent,
                      highlightColor: Colors.transparent,
                      onTap: () async {
                        Navigator.pop(context);
                        await Geolocator.openLocationSettings();
                        //检查开启了GPS
                        // Future.delayed(Duration(seconds: 1), () {
                        //   if (context.mounted) {
                        //     _checkGpsStatus(context);
                        //   }
                        // });
                      },
                      child: Container(
                        height: 55.w,
                        alignment: Alignment.center,
                        child: Text(
                          '去设置',
                          style: TextStyle(
                            color: COLOR_PRIMARY,
                            fontSize: CommonTextStyles.TEXT_SIZE_14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  void initListener() {
    _stateChangedSubscription = _manager.stateChanged.listen((eventArgs) async {
      if (eventArgs.state == BluetoothLowEnergyState.unauthorized &&
          Platform.isAndroid) {
        await _manager.authorize();
      }
      if (bluetoothState == BluetoothLowEnergyState.poweredOn) {
        LogUtil().logE(
            tag: TAG, msg: 'bluetoothState = poweredOn, startAdvertising()');
        startAdvertising();
      } else {
        LogUtil().logE(tag: TAG, msg: '$bluetoothState, uploadState = ${state.uploadState}');
        if(state.uploadState == 1) {
          state.uploadState = 3;
          _stopTimeoutTimer();
        }
        _advertising = false;
      }
      update();
    });

    //read listener
    _characteristicReadRequestedSubscription =
        _manager.characteristicReadRequested.listen((eventArgs) async {
      final central = eventArgs.central;
      final characteristic = eventArgs.characteristic;
      final request = eventArgs.request;
      final offset = request.offset;
      LogUtil().logE(
          tag: TAG,
          msg:
              'Characteristic read requested = ${central.uuid}, ${characteristic.uuid}, $offset');
      final elements = List.generate(100, (i) => i % 256);
      final value = Uint8List.fromList(elements);
      final trimmedValue = value.sublist(offset);
      await _manager.respondReadRequestWithValue(
        request,
        value: trimmedValue,
      );
    });

    //write listener
    _characteristicWriteRequestedSubscription =
        _manager.characteristicWriteRequested.listen((eventArgs) async {
          await stopAdvertising(false);
      final central = eventArgs.central;
      final characteristic = eventArgs.characteristic;
      final request = eventArgs.request;
      final offset = request.offset;
      final value = request.value;
      LogUtil().logE(
          tag: TAG,
          msg:
              'Characteristic write requested = [${value.length}] ${central.uuid}, ${characteristic.uuid}, $offset, $value');
      await _manager.respondWriteRequest(request);

      //解析蓝牙命令
      _parseWriteRequest(central,characteristic,value);
    });

    //notify listener
    _characteristicNotifyStateChangedSubscription =
        _manager.characteristicNotifyStateChanged.listen((eventArgs) async {
      state.notifyCentral = eventArgs.central;
      state.notifyCharacteristic = eventArgs.characteristic;
      state.notifyState = eventArgs.state;
      LogUtil().logE(
          tag: TAG,
          msg:
              'Characteristic notify state changed = ${eventArgs.central.uuid}, ${eventArgs.characteristic.uuid}, ${eventArgs.state}');
      update();
    });

    if(Platform.isAndroid) {
      _manager.connectionStateChanged.listen((eventArgs) async {
        LogUtil().logE(tag: TAG, msg: 'connectionStateChanged = ${eventArgs.state}, isClosed = $isClosed, state = ${state.uploadState}');
        if(!isClosed) {
          if(eventArgs.state == ble.ConnectionState.disconnected) {
            if(state.uploadState == 1) {
              state.uploadState = 3;
              update();
              _stopTimeoutTimer();
              await stopAdvertising(true);
            }
          } else if(eventArgs.state == ble.ConnectionState.connected) {
            await stopAdvertising(false);
          }
        }
      });
    }
  }

  BluetoothLowEnergyState get bluetoothState {
    try {
      return _manager.state;
    } catch (e) {
      return BluetoothLowEnergyState.unknown;
    }
  }

  void unInitListener() {
    _stateChangedSubscription.cancel();
    _characteristicReadRequestedSubscription.cancel();
    _characteristicWriteRequestedSubscription.cancel();
    _characteristicNotifyStateChangedSubscription.cancel();
  }

  //启用蓝牙外设
  Future<void> startAdvertising() async {
    LogUtil().logE(tag: TAG, msg: 'startAdvertising, advertising = $_advertising');
    if (_advertising) {
      return;
    }
    await _manager.removeAllServices();
    final service = GATTService(
      uuid: UUID.fromString(state.uuidServer),
      isPrimary: true,
      includedServices: [],
      characteristics: [
        GATTCharacteristic.mutable(
          uuid: UUID.fromString(state.uuidCharNotify),
          properties: [
            GATTCharacteristicProperty.notify,
            GATTCharacteristicProperty.indicate,
          ],
          permissions: [
            GATTCharacteristicPermission.write,
          ],
          descriptors: [
            // GATTDescriptor.mutable(
            //     uuid: UUID.fromString(state.uuidDescriptor),
            //     permissions: [GATTCharacteristicPermission.write])
          ],
        ),
        GATTCharacteristic.mutable(
          uuid: UUID.fromString(state.uuidCharWrite),
          properties: [
            GATTCharacteristicProperty.writeWithoutResponse,
            GATTCharacteristicProperty.indicate,
          ],
          permissions: [
            GATTCharacteristicPermission.write,
          ],
          descriptors: [],
        ),
      ],
    );
    await _manager.addService(service);
    final advertisement = Advertisement(
      name: state.bluetoothName,
      manufacturerSpecificData: Platform.isIOS
          ? []
          : [
              // ManufacturerSpecificData(
              //   id: state.manufacturerId,
              //   data: Uint8List.fromList(state.manufacturerSpecificData),
              // )
            ],
      serviceUUIDs: [UUID.fromString(state.uuidServer)],
    );
    try {
      await _manager.startAdvertising(advertisement);
    } catch(e) {
      LogUtil().logE(tag: TAG, msg: 'startAdvertising, ex = $e');
    }
    _advertising = true;
    update();
  }

  Future<void> stopAdvertising(bool removeService) async {
    LogUtil().logE(tag: TAG, msg: 'stopAdvertising, advertising = $_advertising');
    if (!_advertising) {
      return;
    }
    await _manager.stopAdvertising();
    if(removeService) {
      await _manager.removeAllServices();
    }
    _advertising = false;
  }

  //获取患者信息
  Future _getPatientInfo() async {
    state.patient = await DBUtil().getSinglePatient();
  }

  //获取绑定的胰岛素泵信息（仅联影泵）
  Future _getPumpInfo() async {
    List<BindDeviceData> bindDeviceList = await DBUtil().getBindDeviceList(
        categoryType: DeviceCategoryType.DEVICE_PUMP, status: '1');
    bindDeviceList =
        bindDeviceList.where(UtouchPumpHelper.isUtouchPump).toList();
    if (bindDeviceList.isNotEmpty) {
      state.bindPumpDevice = bindDeviceList[0];
      state.pumpStatusInfo =
      await DBUtil().getPumpBaseInfo(state.bindPumpDevice?.deviceSN ?? '');
      state.pumpBasalList =
      await DBUtil().getPumpBasal(state.bindPumpDevice?.deviceSN ?? '');
      state.pumpBasalList.sort(_compareBasalByExecutionTimeDesc);
      state.pumpBolusList =
      await DBUtil().getPumpBolus(state.bindPumpDevice?.deviceSN ?? '');
      state.pumpBolusList.sort(_compareBolusByTimeDesc);
      state.pumpAlertList =
      await DBUtil().getPumpAlert(state.bindPumpDevice?.deviceSN ?? '');
      state.pumpAlertList.sort(_compareAlertByTimeDesc);
      final sn = state.bindPumpDevice?.deviceSN ?? '';
      if (sn.isNotEmpty) {
        final liveBasal =
            await PumpBasalSegmentLiveRate.resolveDisplayRateForPump(sn);
        state.pumpCurrentBasalRate = liveBasal >= 0 ? liveBasal : null;
      }
    }
  }

  //获取已绑定的CGM设备信息和血糖数据
  Future _getCGMInfo() async {
    List<BindDeviceData> bindDeviceList = await DBUtil().getBindDeviceList(
        categoryType: DeviceCategoryType.DEVICE_CGM, status: '1');
    if (bindDeviceList.isNotEmpty) {
      state.bindCGMDevice = bindDeviceList[0];
    }
    state.mCgmDataList = await DBUtil().getCgmDataList(state.patient?.cgmSn??'', true);
  }

  //显示个人信息二维码
  String generateQRData() {
    String mobile = state.patient?.mobile ?? '';
    String qrString = '${state.bluetoothName}|$mobile|${state.uuidServer}';
    return qrString;
  }

  //跳转设置界面
  Future<void> showAppSettings() async {
    // await _manager.showAppSettings();
    // update();
  }

  //解析收到的蓝牙指令
  Future<void> _parseWriteRequest(Central central, GATTCharacteristic characteristic, Uint8List value) async {
    if (value.length >= 6) { // 最小包长度
      // 验证包头和包尾
      if (value[0] == state.packetHead && value[value.length - 1] == state.packetEnd) {
        // 获取数据长度
        int length = (value[1] << 8) | value[2];
        // 验证长度字段与实际接收到的数据长度
        if (length == value.length) {
          // 计算校验和
          int checksum = 0;
          for (int i = 0; i < value.length; i++) {
            if (i != value.length - 2) {
              checksum += value[i];
            }
          }
          int calculatedChecksum = checksum & 0xFF;
          // 验证校验和
          if (calculatedChecksum == value[value.length - 2]) {
            //命令字
            int command = value[3];
            if(command == state.cgmBaseInfoCommand) { //CGM基本信息
              //状态设置为上传中
              state.uploadState = 1;
              update();
              //开始上传超时倒计时
              startTimeoutTimer();
              _notifyCGMBaseInfo(central,characteristic);
            } else if(command == state.glucoseInfoCommand) { //CGM血糖数据
              state.uploadState = 1;
              update();
              //开始上传超时倒计时
              startTimeoutTimer();
              _notifyCGMGlucose(central,characteristic);
            } else if(command == state.pumpBaseInfoCommand) { //胰岛素泵基本信息
              state.uploadState = 1;
              update();
              //开始上传超时倒计时
              startTimeoutTimer();
              _notifyPumpBaseInfo(central,characteristic);
            } else if(command == state.pumpBasalCommand) { //基础率记录
              state.uploadState = 1;
              update();
              //开始上传超时倒计时
              startTimeoutTimer();
              _notifyPumpBasal(central,characteristic);
            } else if(command == state.pumpBolusCommand) { //大剂量记录
              state.uploadState = 1;
              update();
              //开始上传超时倒计时
              startTimeoutTimer();
              _notifyPumpBolus(central,characteristic);
            } else if(command == state.pumpAlertCommand) { //胰岛素泵报警记录
              state.uploadState = 1;
              update();
              startTimeoutTimer();
              _notifyPumpAlert(central, characteristic);
            } else if(command == state.endCommand) { //数据传输结束
              LogUtil().logE(tag: TAG, msg: 'upload success end command: $command');
              await stopAdvertising(true);
              //状态设置为上传成功
              state.uploadState = 2;
              update();
              _stopTimeoutTimer();
              //开始倒计时
              _startTimer();
            } else {
              LogUtil().logE(tag: TAG, msg: 'Unknown command: $command');
            }
          } else {
            LogUtil().logE(tag: TAG, msg: 'packet checksum verification failed');
          }
        } else {
          LogUtil().logE(tag: TAG, msg: 'packet length not match, length = $length');
        }
      } else {
        LogUtil().logE(tag: TAG, msg: 'Invalid packet header or footer');
      }
    }
  }

  //蓝牙传输CGM基本信息
  Future _notifyCGMBaseInfo(Central central, GATTCharacteristic characteristic) async {
    LogUtil().logE(tag: TAG, msg: '_notifyCGMBaseInfo start');
    // 构建数据部分
    final dataBytes = _buildCGMBaseInfo(state.bindCGMDevice);
    // 创建完整的数据包
    final packet = _packetData(dataBytes,state.cgmBaseInfoCommand);
    //发送数据
    await _sendBlueData(packet, central, characteristic);
    LogUtil().logE(tag: TAG, msg: '_notifyCGMBaseInfo end');
  }

  //构建CGM基础信息
  Uint8List _buildCGMBaseInfo(BindDeviceData? bindCGMDevice) {
    final parts = <Uint8List>[];

    // 设备类型
    final deviceTypeBytes =
        Uint8List.fromList(UploadHospitalProtocolMapper.encodeDeviceType(bindCGMDevice));
    parts.add(deviceTypeBytes);

    // 设备状态
    final statusByte = _parseCGMState(state.patient?.cgmStatus ?? 0);
    parts.add(Uint8List.fromList([statusByte]));

    // 时间 (4字节)
    final timeBytes = _encodePumpTime(state.patient?.cgmStartTime ?? '');
    parts.add(timeBytes);

    // 分隔符 + cgmSN + 分隔符 + 患者ID + 分隔符
    parts.add(Uint8List.fromList([0x7c])); // 分隔符

    if((state.patient?.cgmSn ?? '').isNotEmpty) {
      parts.add(
          Uint8List.fromList(utf8.encode(state.patient?.cgmSn ?? '')));
    } else { //无绑定设备
      parts.add(Uint8List.fromList([0xFF]));
    }

    parts.add(Uint8List.fromList([0x7c])); // 分隔符

    if((state.patient?.patientId ?? 0) > 0) {
      final patientIdBytes = _intToBytes(state.patient?.patientId ?? 0);
      parts.add(patientIdBytes);
    } else {
      parts.add(Uint8List.fromList([0xFF])); //无绑定设备
    }

    parts.add(Uint8List.fromList([0x7c])); // 分隔符

    // 合并所有部分
    final totalLength = parts.fold(0, (sum, part) => sum + part.length);
    final result = Uint8List(totalLength);
    var offset = 0;
    for (final part in parts) {
      result.setRange(offset, offset + part.length, part);
      offset += part.length;
    }

    return result;
  }

  //转换CGM状态
  int _parseCGMState(int cgmStatus) {
    switch (cgmStatus) {
      case 2: //启动中
        return state.cgmInitState;
      case 3: //运行中
        return state.cgmRunningState;
      case 5: //已结束
        return state.cgmEndedState;
      case 4: //已过期
      case 6: //探头异常
      case 7: //读取数据异常
      case 8: //不识别的nfc设备
      case 9: //实时血糖无效(App层，对齐 cgm_dev ERROR_CURRENT_INVALID)
        return state.cgmErrorState;
      default: //无绑定设备
        return 0xFF;
    }
  }

  //蓝牙传输CGM血糖数据
  Future _notifyCGMGlucose(Central central, GATTCharacteristic characteristic) async {
    LogUtil().logE(tag: TAG, msg: '_notifyCGMGlucose start');
    int totalCount = state.mCgmDataList.length;
    int batchSize = state.limitGlucoseCount;
    if(totalCount > 0) {
      for (int batchStart = 0; batchStart < totalCount; batchStart += batchSize) {
        //计算当前批次的结束位置
        int batchEnd = batchStart + batchSize;
        if (batchEnd > totalCount) {
          batchEnd = totalCount;
        }
        //要发送的数据
        final batchData = state.mCgmDataList.sublist(batchStart, batchEnd);
        // 构建CGM血糖数据部分
        final dataBytes = _buildCGMGlucoseData(batchData, batchStart);
        // 创建完整的数据包
        final packet = _packetData(dataBytes,state.glucoseInfoCommand);
        //发送数据
        await _sendBlueData(packet, central, characteristic);
      }
    } else {
      //要发送的数据
      List<CgmDataData> batchData = [];
      // 构建CGM血糖数据部分
      final dataBytes = _buildCGMGlucoseData(batchData, 0);
      // 创建完整的数据包
      final packet = _packetData(dataBytes,state.glucoseInfoCommand);
      //发送数据
      await _sendBlueData(packet, central, characteristic);
    }
    LogUtil().logE(tag: TAG, msg: '_notifyCGMGlucose end totalCount= $totalCount');
  }

  //构建CGM血糖信息
  Uint8List _buildCGMGlucoseData(List<CgmDataData> batchData, int startIndex) {
    final parts = <Uint8List>[];
    int totalSize = batchData.length;
    parts.add(Uint8List.fromList([totalSize]));

    //传输标志 0x00表示传输未结束 0x01表示传输已结束
    if(startIndex + state.limitGlucoseCount >= state.mCgmDataList.length) {
      parts.add(Uint8List.fromList([0x01]));
    } else {
      parts.add(Uint8List.fromList([0x00]));
    }

    for (int i = 0; i < batchData.length; i++) {
      var cgmData = batchData[i];
      // 序号(CGM数据的index)
      final indexBytes = Uint8List(2)
        ..[0] = ((cgmData.index) >> 8) & 0xFF
        ..[1] = (cgmData.index) & 0xFF;
      parts.add(indexBytes);

      // 值类型 (1字节) 0x01：实测值  0x02：实测值为0时，模拟计算出的值  0x03：补充值
      parts.add(Uint8List.fromList([cgmData.dataType]));

      // 血糖值 (2字节) - 将血糖值乘以10后转换为整数
      double glucoseValue = cgmData.value;
      int glucoseIntValue = (glucoseValue * 10).round();
      final glucoseBytes = Uint8List(2)
        ..[0] = (glucoseIntValue >> 8) & 0xFF
        ..[1] = glucoseIntValue & 0xFF;
      parts.add(glucoseBytes);

      // 时间 (4字节)
      final timeBytes = _encodePumpTime(cgmData.measureTime);
      parts.add(timeBytes);
    }

    // 合并所有部分
    final totalLength = parts.fold(0, (sum, part) => sum + part.length);
    final result = Uint8List(totalLength);
    var offset = 0;
    for (final part in parts) {
      result.setRange(offset, offset + part.length, part);
      offset += part.length;
    }

    return result;
  }

  //蓝牙传输胰岛素泵基本信息
  Future _notifyPumpBaseInfo(Central central, GATTCharacteristic characteristic) async {
    LogUtil().logE(tag: TAG, msg: '_notifyPumpBaseInfo start');
    // 构建数据部分
    final dataBytes = _buildBaseInfoData(state.bindPumpDevice);
    // 创建完整的数据包
    final packet = _packetData(dataBytes,state.pumpBaseInfoCommand);
    //发送数据
    await _sendBlueData(packet, central, characteristic);
    LogUtil().logE(tag: TAG, msg: '_notifyPumpBaseInfo end');
  }

  //构建胰岛素泵基础信息
  Uint8List _buildBaseInfoData(BindDeviceData? bindPumpDevice) {
    final parts = <Uint8List>[];

    // 设备类型
    final deviceTypeBytes =
        Uint8List.fromList(UploadHospitalProtocolMapper.encodeDeviceType(bindPumpDevice));
    parts.add(deviceTypeBytes);

    // 设备状态
    final statusByte = UploadHospitalProtocolMapper.mapPumpStatus(
      state.pumpStatusInfo?.pumpStatus ?? -1,
    );
    parts.add(Uint8List.fromList([statusByte]));

    // 电量 - 转换为0-100的整数值
    final batteryByte = (state.pumpStatusInfo?.pumpBattery ?? 0xFF).round();
    parts.add(Uint8List.fromList([batteryByte]));

    // 泵当前时间 (4字节)
    final timeBytes = _encodePumpTime(state.pumpStatusInfo?.pumpTime ?? '');
    parts.add(timeBytes);

    // 开始时间 (4字节)
    final startTimeBytes = _encodePumpTime(bindPumpDevice?.bindTime ?? '');
    parts.add(startTimeBytes);

    // 结束时间 (4字节)
    final endTimeBytes = _encodePumpTime(bindPumpDevice?.unBindTime ?? '');
    parts.add(endTimeBytes);

    //总量药量 (2字节)
    if(state.pumpStatusInfo != null) {
      final totalValue = UploadHospitalProtocolMapper.encodeDosageUnits(
        state.pumpStatusInfo?.pumpTotalDosage,
      );
      if (totalValue == 0xFFFF) {
        parts.add(Uint8List.fromList([0xFF, 0xFF]));
      } else {
        final totalValueBytes = Uint8List(2)
          ..[0] = (totalValue >> 8) & 0xFF
          ..[1] = totalValue & 0xFF;
        parts.add(totalValueBytes);
      }
    } else { //无绑定设备
      parts.add(Uint8List.fromList([0xFF,0xFF]));
    }

    // 剩余药量 (2字节，÷10 → U，1 位小数)
    if(state.pumpStatusInfo != null) {
      final dosageValue = UploadHospitalProtocolMapper.encodeDosageTimes10(
        state.pumpStatusInfo?.pumpRemainingDosage,
      );
      if (dosageValue == 0xFFFF) {
        parts.add(Uint8List.fromList([0xFF, 0xFF]));
      } else {
        final dosageBytes = Uint8List(2)
          ..[0] = (dosageValue >> 8) & 0xFF
          ..[1] = dosageValue & 0xFF;
        parts.add(dosageBytes);
      }
    } else { //无绑定设备
      parts.add(Uint8List.fromList([0xFF,0xFF]));
    }

    parts.add(Uint8List.fromList(
      UploadHospitalProtocolMapper.encodeBasalRateTimes1000(
        state.pumpCurrentBasalRate,
      ),
    ));
    parts.add(Uint8List.fromList([
      UploadHospitalProtocolMapper.mapCommunicationMethod(
        bindPumpDevice?.communicationMethod,
      ),
    ]));

    // 分隔符 + 泵SN + 分隔符 + 患者ID + 分隔符
    parts.add(Uint8List.fromList([0x7c])); // 分隔符

    if((state.pumpStatusInfo?.pumpSN ?? '').isNotEmpty) {
      parts.add(
          Uint8List.fromList(utf8.encode(state.pumpStatusInfo?.pumpSN ?? '')));
    } else { //无绑定设备
      parts.add(Uint8List.fromList([0xFF]));
    }

    parts.add(Uint8List.fromList([0x7c])); // 分隔符

    if((state.patient?.patientId ?? 0) > 0) {
      final patientIdBytes = _intToBytes(state.patient?.patientId ?? 0);
      parts.add(patientIdBytes);
    } else {
      parts.add(Uint8List.fromList([0xFF])); //无绑定设备
    }

    parts.add(Uint8List.fromList([0x7c])); // 分隔符

    // 合并所有部分
    final totalLength = parts.fold(0, (sum, part) => sum + part.length);
    final result = Uint8List(totalLength);
    var offset = 0;
    for (final part in parts) {
      result.setRange(offset, offset + part.length, part);
      offset += part.length;
    }

    return result;
  }

  //蓝牙传输基础率信息
  Future _notifyPumpBasal(Central central, GATTCharacteristic characteristic) async {
    LogUtil().logE(tag: TAG, msg: '_notifyPumpBasal start pumpBasalList length = ${state.pumpBasalList.length}');
    //按执行时间（结束时间优先）所在自然日分组
    Map<String, List<PumpBasalRecord>> basalGroupedByDate = {};
    for (var basal in state.pumpBasalList) {
      try {
        final executionTime = PumpDateUtils.basalExecutionTime(
              startTime: basal.startTime,
              endTime: basal.endTime,
            ) ??
            basal.startTime;
        DateTime executionDate = DateTime.parse(executionTime);
        String dateKey = DateFormat('yyyy-MM-dd').format(executionDate);

        if (!basalGroupedByDate.containsKey(dateKey)) {
          basalGroupedByDate[dateKey] = [];
        }
        basalGroupedByDate[dateKey]?.add(basal);
      } catch (e) {
        LogUtil().logE(
          tag: TAG,
          msg: 'Error parsing basal execution time: start=${basal.startTime} end=${basal.endTime}',
        );
      }
    }

    // 按日期倒序排列
    List<String> sortedDates = basalGroupedByDate.keys.toList()
      ..sort((a, b) {
        DateTime dateA = DateTime.parse(a);
        DateTime dateB = DateTime.parse(b);
        return dateB.compareTo(dateA);
      });

    LogUtil().logE(tag: TAG, msg: 'sortedDates length: ${sortedDates.length}');

    if(sortedDates.isEmpty) {
      List<PumpBasalRecord> basalRecordList = [];
      bool finish = true;
      // 构建基础率数据部分
      final dataBytes = _buildPumpBasalData(basalRecordList,finish);
      // 创建完整的数据包
      final batchPacket = _packetData(dataBytes,state.pumpBasalCommand);
      //发送数据
      await _sendBlueData(batchPacket, central, characteristic);
    } else {
      for(int i = 0; i < sortedDates.length; i++) {
        try {
          List<PumpBasalRecord>? basalRecordList = basalGroupedByDate[sortedDates[i]];
          basalRecordList?.sort(_compareBasalByExecutionTimeDesc);

          bool finish = false;
          if(i + 1 >= sortedDates.length) {
            finish = true;
          }
          // 构建基础率数据部分
          final dataBytes = _buildPumpBasalData(basalRecordList ?? [],finish);
          // 创建完整的数据包
          final batchPacket = _packetData(dataBytes,state.pumpBasalCommand);
          //发送数据
          await _sendBlueData(batchPacket, central, characteristic);
        } catch (e) {
          LogUtil().logE(tag: TAG, msg: '_notifyPumpBasal: ${e.toString()}');
        }
      }
    }

    LogUtil().logE(tag: TAG, msg: '_notifyPumpBasal end');
  }

  //构建基础率数据部分
  Uint8List _buildPumpBasalData(List<PumpBasalRecord> basalRecordList,bool finish) {
    final parts = <Uint8List>[];

    //传输标志 0x00表示传输未结束 0x01表示传输已结束
    if(finish) {
      parts.add(Uint8List.fromList([0x01]));
    } else {
      parts.add(Uint8List.fromList([0x00]));
    }

    for (var basal in basalRecordList) {

      // 开始时间 (4字节)
      final startTimeBytes = _encodePumpTime(basal.startTime);
      parts.add(startTimeBytes);
      // 结束时间 (4字节)
      final endTimeBytes = _encodePumpTime(basal.endTime);
      parts.add(endTimeBytes);

      // 基础率 (2字节, ÷1000 → U/h，3 位小数)
      parts.add(Uint8List.fromList(
        UploadHospitalProtocolMapper.encodeBasalRateTimes1000(basal.baseRate),
      ));

      parts.add(Uint8List.fromList([
        UploadHospitalProtocolMapper.mapBasalType(basal.basalType),
      ]));
      // recordIndex (4字节大端，v1.3.5)
      parts.add(Uint8List.fromList(
        UploadHospitalProtocolMapper.encodeRecordIndex(basal.recordIndex),
      ));
    }

    final totalLength = parts.fold(0, (sum, part) => sum + part.length);
    final result = Uint8List(totalLength);
    var offset = 0;
    for (final part in parts) {
      result.setRange(offset, offset + part.length, part);
      offset += part.length;
    }
    return result;
  }

  //蓝牙传输大剂量信息
  Future _notifyPumpBolus(Central central, GATTCharacteristic characteristic) async {
    LogUtil().logE(tag: TAG, msg: '_notifyPumpBolus start');
    int totalCount = state.pumpBolusList.length;
    int batchSize = state.limitPumpCount;
    if(totalCount > 0) {
      for (int batchStart = 0; batchStart < totalCount; batchStart += batchSize) {
        //计算当前批次的结束位置
        int batchEnd = batchStart + batchSize;
        if (batchEnd > totalCount) {
          batchEnd = totalCount;
        }
        //要发送的数据
        final batchData = state.pumpBolusList.sublist(batchStart, batchEnd);
        // 构建大剂量数据部分
        final dataBytes = _buildPumpBolusData(batchData,batchStart);
        // 创建完整的数据包
        final packet = _packetData(dataBytes,state.pumpBolusCommand);
        // 发送数据
        await _sendBlueData(packet, central, characteristic);
      }
    } else {
      //要发送的数据
      List<PumpBolusRecord> batchData = [];
      // 构建大剂量数据部分
      final dataBytes = _buildPumpBolusData(batchData,0);
      // 创建完整的数据包
      final packet = _packetData(dataBytes,state.pumpBolusCommand);
      // 发送数据
      await _sendBlueData(packet, central, characteristic);
    }
    LogUtil().logE(tag: TAG, msg: '_notifyPumpBolus end totalCount = $totalCount');
  }

  //构建大剂量数据部分
  Uint8List _buildPumpBolusData(List<PumpBolusRecord> batchData, int startIndex) {
    final parts = <Uint8List>[];

    //记录条数
    int totalSize = batchData.length;
    parts.add(Uint8List.fromList([totalSize]));

    //传输标志 0x00表示传输未结束 0x01表示传输已结束
    if(startIndex + state.limitPumpCount >= state.pumpBolusList.length) {
      parts.add(Uint8List.fromList([0x01]));
    } else {
      parts.add(Uint8List.fromList([0x00]));
    }

    for (int i = 0; i < batchData.length; i++) {
      var bolus = batchData[i];

      final type = UploadHospitalProtocolMapper.mapBolusType(bolus.bolusType);
      final isExtended = UploadHospitalProtocolMapper.usesExtendedBolusRecord(type);

      // v1.0「执行时间」= 结束时间；常规大剂量无结束时间时回退开始时间
      final executionTime = PumpDateUtils.bolusDisplayTime(
            measureTime: bolus.measureTime,
            measureEndTime: bolus.measureEndTime,
          ) ??
          bolus.measureTime;

      parts.add(_encodePumpTime(isExtended ? bolus.measureTime : executionTime));
      parts.add(Uint8List.fromList(
        UploadHospitalProtocolMapper.encodeBolusDoseTimes1000(bolus.dose),
      ));
      parts.add(Uint8List.fromList([type]));

      if (isExtended) {
        final endTime = (bolus.measureEndTime ?? '').trim();
        parts.add(_encodePumpTime(endTime, emptyFallback: true));
        parts.add(Uint8List.fromList(
          UploadHospitalProtocolMapper.encodeBolusTargetDoseTimes1000(
            bolus.targetDosage,
            bolus.dose,
          ),
        ));
      }
      // recordIndex (4字节大端，v1.3.5；常规 11 字节/条，方波/双波 17 字节/条)
      parts.add(Uint8List.fromList(
        UploadHospitalProtocolMapper.encodeRecordIndex(bolus.recordIndex),
      ));
    }

    final totalLength = parts.fold(0, (sum, part) => sum + part.length);
    final result = Uint8List(totalLength);
    var offset = 0;
    for (final part in parts) {
      result.setRange(offset, offset + part.length, part);
      offset += part.length;
    }
    return result;
  }

  //蓝牙传输胰岛素泵报警记录
  Future _notifyPumpAlert(Central central, GATTCharacteristic characteristic) async {
    LogUtil().logE(tag: TAG, msg: '_notifyPumpAlert start total=${state.pumpAlertList.length}');
    final totalCount = state.pumpAlertList.length;
    final batchSize = state.limitPumpCount;
    if (totalCount > 0) {
      for (int batchStart = 0; batchStart < totalCount; batchStart += batchSize) {
        int batchEnd = batchStart + batchSize;
        if (batchEnd > totalCount) {
          batchEnd = totalCount;
        }
        final batchData = state.pumpAlertList.sublist(batchStart, batchEnd);
        final dataBytes = _buildPumpAlertData(batchData, batchStart);
        final packet = _packetData(dataBytes, state.pumpAlertCommand);
        await _sendBlueData(packet, central, characteristic);
      }
    } else {
      final dataBytes = _buildPumpAlertData([], 0);
      final packet = _packetData(dataBytes, state.pumpAlertCommand);
      await _sendBlueData(packet, central, characteristic);
    }
    LogUtil().logE(tag: TAG, msg: '_notifyPumpAlert end');
  }

  //构建报警记录数据（协议 v1.0：条数 + 传输标志 + 记录）
  Uint8List _buildPumpAlertData(List<PumpAlertData> batchData, int startIndex) {
    final parts = <Uint8List>[];
    parts.add(Uint8List.fromList([batchData.length]));
    if (startIndex + state.limitPumpCount >= state.pumpAlertList.length) {
      parts.add(Uint8List.fromList([0x01]));
    } else {
      parts.add(Uint8List.fromList([0x00]));
    }

    for (final alert in batchData) {
      parts.add(_encodePumpTime(alert.alertTime));
      final type = UploadHospitalProtocolMapper.mapAlertType(alert.alertType);
      parts.add(Uint8List.fromList([type]));
      parts.add(Uint8List.fromList([alert.alarmStatus & 0xFF]));
    }

    final totalLength = parts.fold(0, (sum, part) => sum + part.length);
    final result = Uint8List(totalLength);
    var offset = 0;
    for (final part in parts) {
      result.setRange(offset, offset + part.length, part);
      offset += part.length;
    }
    return result;
  }

  int _compareBasalByExecutionTimeDesc(PumpBasalRecord a, PumpBasalRecord b) {
    final ta = DateTime.tryParse(
      PumpDateUtils.basalExecutionTime(
            startTime: a.startTime,
            endTime: a.endTime,
          ) ??
          a.startTime,
    );
    final tb = DateTime.tryParse(
      PumpDateUtils.basalExecutionTime(
            startTime: b.startTime,
            endTime: b.endTime,
          ) ??
          b.startTime,
    );
    if (ta == null && tb == null) {
      return 0;
    }
    if (ta == null) {
      return 1;
    }
    if (tb == null) {
      return -1;
    }
    return tb.compareTo(ta);
  }

  int _compareBolusByTimeDesc(PumpBolusRecord a, PumpBolusRecord b) {
    final ta = DateTime.tryParse(
      PumpDateUtils.bolusDisplayTime(
            measureTime: a.measureTime,
            measureEndTime: a.measureEndTime,
          ) ??
          a.measureTime,
    );
    final tb = DateTime.tryParse(
      PumpDateUtils.bolusDisplayTime(
            measureTime: b.measureTime,
            measureEndTime: b.measureEndTime,
          ) ??
          b.measureTime,
    );
    if (ta == null && tb == null) {
      return 0;
    }
    if (ta == null) {
      return 1;
    }
    if (tb == null) {
      return -1;
    }
    return tb.compareTo(ta);
  }

  int _compareAlertByTimeDesc(PumpAlertData a, PumpAlertData b) {
    final ta = DateTime.tryParse(a.alertTime);
    final tb = DateTime.tryParse(b.alertTime);
    if (ta == null && tb == null) {
      return 0;
    }
    if (ta == null) {
      return 1;
    }
    if (tb == null) {
      return -1;
    }
    return tb.compareTo(ta);
  }

  /// 解析时间；[emptyFallback] 为 true 且字符串为空时返回 FFFFFFFF。
  Uint8List _encodePumpTime(String timeString, {bool emptyFallback = false}) {
    if (timeString.trim().isEmpty) {
      if (emptyFallback) {
        return Uint8List.fromList([0xFF, 0xFF, 0xFF, 0xFF]);
      }
      return Uint8List.fromList([0xFF, 0xFF, 0xFF, 0xFF]);
    }
    try {
      final dateTime = DateTime.parse(timeString);
      int secondsSinceEpoch = dateTime.millisecondsSinceEpoch ~/ 1000;
      Uint8List bytes = Uint8List(4);
      bytes[0] = (secondsSinceEpoch >> 24) & 0xFF;
      bytes[1] = (secondsSinceEpoch >> 16) & 0xFF;
      bytes[2] = (secondsSinceEpoch >> 8) & 0xFF;
      bytes[3] = secondsSinceEpoch & 0xFF;
      return bytes;
    } catch (e) {
      return Uint8List.fromList([0xFF, 0xFF, 0xFF, 0xFF]);
    }
  }

  Uint8List _intToBytes(int value) {
    if (value == 0) {
      return Uint8List.fromList([0]);
    }

    // 计算所需字节数
    int byteCount = 0;
    int tempValue = value;
    while (tempValue > 0) {
      tempValue >>= 8;
      byteCount++;
    }

    // 创建字节数组并填充（大端序）
    final bytes = Uint8List(byteCount);
    for (int i = 0; i < byteCount; i++) {
      bytes[byteCount - 1 - i] = (value >> (8 * i)) & 0xFF;
    }

    return bytes;
  }

  //创建完整的数据包
  Uint8List _packetData(Uint8List dataBytes, int command) {
    // 计算总长度（数据部分长度 + 固定部分长度）
    final totalLength =
        1 + 2 + 1 + dataBytes.length + 1 + 1; // 包头+长度+命令字+数据+校验和+包尾
    final packet = Uint8List(totalLength);
    var offset = 0;

    // 包头 (0x02)
    packet[offset++] = state.packetHead;

    // 长度 (整个数据包字节数)
    packet[offset++] = (totalLength >> 8) & 0xFF;
    packet[offset++] = totalLength & 0xFF;

    // 命令字
    packet[offset++] = command;

    // 数据部分
    packet.setRange(offset, offset + dataBytes.length, dataBytes);
    offset += dataBytes.length;

    // 校验和 (从包头到包尾的所有字节(除校验位)之和，取低位字节)
    int checksum = 0;
    for (int i = 0; i < offset; i++) {
      checksum += packet[i];
    }
    packet[offset++] = (checksum + state.packetEnd) & 0xFF;

    // 包尾 (0x03)
    packet[offset] = state.packetEnd;

    return packet;
  }

  //发送蓝牙数据
  Future<void> _sendBlueData(Uint8List packet, Central central, GATTCharacteristic characteristic) async{
    //一次性发送数据的最大长度
    final maximumNotifyLength = await _manager.getMaximumNotifyLength(central);
    int baseOffset = 0;
    while (baseOffset < packet.length) {
      // 计算当前块的大小
      final remainingLength = packet.length - baseOffset;
      final chunkSize = remainingLength > maximumNotifyLength ? maximumNotifyLength : remainingLength;

      final chunk = packet.sublist(baseOffset, baseOffset + chunkSize);
      //打印日志
      _logNotifyData(chunk);
      await _manager.notifyCharacteristic(state.notifyCentral??central, state.notifyCharacteristic??characteristic, value: chunk);
      baseOffset += chunkSize;
      //避免发送过快
      // await Future.delayed(Duration(milliseconds: 20));
    }
  }

  //打印蓝牙传输的数据
  _logNotifyData(Uint8List chunk) {
    List<String> hexList = chunk.map((byte) => byte.toRadixString(16).padLeft(2, '0')).toList();
    // print('$TAG: $hexList');
    LogUtil().logE(tag: TAG, msg: '$hexList');
  }

  //上传失败,点击关闭按钮,重置上传状态
  Future<void> resetQRView() async {
    state.uploadState = 0;
    if(bluetoothState == BluetoothLowEnergyState.poweredOn) {
      await stopAdvertising(false);
      await startAdvertising();
    }
    update();
  }

  Future<void> _startTimer() async {
    //先停止之前的定时器
    _stopTimer();
    state.timer = Timer.periodic(Duration(seconds: 1), (timer) async{
      state.uploadResultTime -= 1;
      update();
      // 计时器执行完成后释放资源
      if(state.uploadResultTime < 1) {
        state.timer?.cancel();
        state.timer = null;
        if(state.uploadState == 2) {
          //上传成功,退出界面
          Get.back();
        } else if(state.uploadState == 3) {
          //重置二维码显示
          resetQRView();
        }
      }
    });
  }

  void _stopTimer() {
    state.uploadResultTime = 10;
    state.timer?.cancel();
    state.timer = null;
  }

  //上传超时倒计时
  void startTimeoutTimer() {
    if(state.timeoutTimer?.isActive ?? false) {
      LogUtil().logE(tag: TAG, msg: 'timeout timer is active');
      return;
    }
    state.timeoutTimer = Timer.periodic(Duration(seconds: 1), (timer) async {
      state.uploadTimeout -= 1;
      // 计时器执行完成后释放资源
      if(state.uploadTimeout < 1) {
        state.uploadTimeout = state.TIME_OUT;
        state.timeoutTimer?.cancel();
        state.timeoutTimer = null;
        //上传超时，显示上传失败
        if(state.uploadState == 1) {
          state.uploadState = 3;
          update();
          await stopAdvertising(true);
        }
      }
    });
  }

  void _stopTimeoutTimer() {
    state.uploadTimeout = state.TIME_OUT;
    state.timeoutTimer?.cancel();
    state.timeoutTimer = null;
  }

  //点击返回按钮，检查上传状态
  void checkUpload(BuildContext context) {
    if(state.uploadState == 1) {
      LogUtil().logE(tag: TAG, msg: 'is uploading show dialog');
      showConfirmBackDialog(context);
    } else {
      Get.back();
    }
  }

  void showConfirmBackDialog(BuildContext context) {
    LoadingDialogUtil.instance.showLoading(
      '数据上传中，确认取消上传？',
      false,
      showCancel: true,
      onOkTap: () {
        LoadingDialogUtil.instance.hideLoading();
        Get.back();
      },
      onCancelTap: () {
        LoadingDialogUtil.instance.hideLoading();
      },
    );
  }
}
