import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ecare_health_flutter/ble_platform/core/ble_orchestrator.dart';
import 'package:ecare_health_flutter/ble_platform/core/ble_scan_lease.dart';
import 'package:ecare_health_flutter/ble_platform/core/device_kind.dart';
import 'package:ecare_health_flutter/ble_platform/bridge/cgm_sdk_bridge_channel.dart';
import 'package:ecare_health_flutter/ble_platform/transport/ble_platform_channel.dart';
import 'package:ecare_health_flutter/ble_platform/devices/biochemical/biochemical_analyzer_bridge.dart';
import 'package:ecare_health_flutter/ble_platform/devices/biochemical/biochemical_data_pipeline.dart';
import 'package:ecare_health_flutter/ble_platform/devices/cgm/cgm_slot_coordinator.dart';
import 'package:ecare_health_flutter/ble_platform/devices/eaglenos_cgm/eaglenos_cgm_bridge.dart';
import 'package:ecare_health_flutter/ble_platform/devices/libre2_cgm/libre2_cgm_bridge.dart';
import 'package:ecare_health_flutter/channels/channel_name.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/eaglenos/eaglenos_cgm_operator.dart';
import 'package:ecare_health_flutter/entity/algorithm_results_entity.dart';
import 'package:ecare_health_flutter/entity/bluetooth_device_entity.dart';
import 'package:ecare_health_flutter/entity/bluetooth_service_entity.dart';
import 'package:ecare_health_flutter/entity/descriptor_result_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/ble_scan_coordinator.dart';
import 'package:ecare_health_flutter/utils/byte_utils.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

enum _LegacyNotifyOwner { biochemical, libre2, eaglenos, skip, unknown }

//蓝牙通信通道
class BleChannel {
  final String TAG = 'BleFlutterChannel';

  //Flutter->原生 调用方法
  static const String bleStartScan = 'ble_startScan'; //开始扫描
  static const String bleStopScan = 'ble_stopScan'; //结束扫描
  static const String bleConnect = 'ble_connect'; //连接设备
  static const String bleDisconnect = 'ble_disconnect'; //断开连接
  static const String bleDiscoverServices = 'ble_discoverServices'; //发现已连接设备的服务
  static const String bleEnableNotification = 'ble_enableNotification'; //启用通知
  static const String bleReadCharacteristic = 'ble_readCharacteristic'; //读
  static const String bleWriteCharacteristic = 'ble_writeCharacteristic'; //写
  static const String bleRequestMtu = 'ble_requestMtu'; //设置Mtu
  static const String bleAuthenticateStream = 'ble_authenticateStream'; //Libre2鉴权
  static const String bleCheckContactInt = 'ble_checkContactInt'; //Libre2验证鉴权
  static const String bleParseGluData = 'ble_parseGluData'; //Libre2解析血糖
  static const String bleCorrectGluData = 'ble_correctGluData'; //Eaglenos修正血糖值
  static const String bleGetConnectedDevice = 'ble_getConnectedDevice'; //获取当前已连接的设备(仅iOS)
  static const String bleIsConnecting = 'isConnecting'; //蓝牙设备是否在连接中
  static const String bleIsConnected = 'isConnected'; //蓝牙设备是否已连接
  static const String bleIsScanning = 'isScanning'; //蓝牙设备是否正在扫描
  static const String releaseBleDevice = 'releaseBle'; //释放蓝牙资源

  //原生->Flutter 蓝牙通知
  static const String deviceScanResult = 'deviceScanResult';  //扫描结果
  static const String connectionStateChange = 'connectionStateChange'; //连接状态
  static const String discoverServicesResult = 'discoverServicesResult'; //发现服务结果
  static const String descriptorWriteResult = 'descriptorWriteResult'; //描述符写入结果
  static const String readCharacteristicResult = 'readCharacteristicResult'; //读取结果
  static const String characteristicChanged = 'characteristicChanged'; //蓝牙通知结果
  static const String writeCharacteristicResult = 'writeCharacteristicResult'; //写入结果
  static const String authenticateStreamResult = 'authenticateStreamResult'; //鉴权结果
  static const String checkContactIntResult = 'checkContactIntResult'; //验证鉴权结果
  static const String parseGlucoseResult = 'parseGlucoseResult'; //血糖结果
  static const String mtuChanged = 'onMtuChanged'; //mtu变化

  //Libre2相关
  int conphase = 0;
  int contactInt = 0;
  final Uint8List buf25 = Uint8List(25);
  bool pack1 = false;
  bool pack2 = false;
  final Uint8List packet = Uint8List(46);
  //设备已连接
  bool isLibre2Connected = false;
  /// Libre2 服务发现成功、可收发数据（用于 UI 蓝牙图标，区别于 GATT 已连接）
  bool isLibre2ServiceReady = false;
  //设备正在连接
  bool isLibre2Connecting = false;
  BluetoothDeviceEntity? mLibre2BluetoothDevice;
  Map<String, String> libre2DeviceParams = {};
  String mLibre2DeviceName = '';
  String mLibre2DeviceMac = '';
  Timer? mLibre2ConnectTimeoutTimer;
  //发现服务重试timer
  Timer? _libre2DiscoverServerTimer;
  //重试次数
  int libre2CountNum = 0;

  static final BleChannel _singleton = BleChannel._init();
  static const basicMessageChannel = BasicMessageChannel(ChannelName.BLE_RESPONSE_DATA_CHANNEL, StringCodec());
  late MethodChannel _methodChannel;

  factory BleChannel() {
    return _singleton;
  }

  Map<String,Map<String,String>> connectDeviceMap = {};
  //正在扫描设备
  bool isScanning = false;
  Timer? mScanTimer;
  //设备已连接
  bool isAnalyzerConnected = false;
  //设备正在连接
  bool isAnalyzerConnecting = false;
  BluetoothDeviceEntity? mConnectedAnalyzer;
  //生化分析仪蓝牙连接超时倒计时
  Timer? mAnalyzerConnectTimeoutTimer;
  //发现服务重试timer
  Timer? _analyzerDiscoverServiceTimer;
  //重试次数
  int analyzerDiscoverCountNum = 0;
  Map<String, String> analyzerParams = {};
  String mAnalyzerName = '';
  String mAnalyzerMac = '';

  StreamSubscription<Map<String, dynamic>>? _platformScanSubscription;
  bool _platformDiscoveryScanActive = false;

  BleChannel._init() {
    _methodChannel = MethodChannel(ChannelName.BLE_COMMUNICATION_CHANNEL);
    CgmSdkBridgeChannel.instance.bindLegacyBleMethodChannel(_methodChannel);
    BiochemicalAnalyzerBridge.instance.attach(this);
    Libre2CgmBridge.instance.attach(this);
    EaglenosCgmBridge.instance.attach(this);
    _ensurePlatformScanListener();
    basicMessageChannel.setMessageHandler((String? result) async {
      try {
        Map responseData = json.decode(result!);
        String status = responseData['status'];
        String message = responseData['message'];
        String method = responseData['method'];
        var data = responseData['data'];
        switch(method) {
          case deviceScanResult: //蓝牙扫描结果
            BluetoothDeviceEntity? scannedDevice = JsonConvert.fromJsonAsT<BluetoothDeviceEntity>(json.decode(data));
            _handleDiscoveryScanResult(scannedDevice);
            break;
          case connectionStateChange://蓝牙连接状态变化
            LogUtil().logE(tag: TAG, msg: result);
            BluetoothDeviceEntity? deviceEntity = JsonConvert.fromJsonAsT<BluetoothDeviceEntity>(json.decode(data));
            if(deviceEntity == null) {
              break;
            }

            Map<String,String> connectMap = {};
            connectMap['macAddress'] = deviceEntity.macAddress ?? '';
            connectMap['bluetoothName'] =  deviceEntity.bluetoothName ?? '';
            if(mAnalyzerMac.toLowerCase() == deviceEntity.macAddress?.toLowerCase()) {
              if (deviceEntity.bluetoothName == null) {
                connectMap['bluetoothName'] =  mAnalyzerName ?? '';
                deviceEntity.bluetoothName = mAnalyzerName ?? '';
              } else {
                mAnalyzerName = deviceEntity.bluetoothName ?? '';
              }

              if(isAnalyzerConnected && deviceEntity.state == 2) {
                LogUtil().logE(tag: TAG, msg: 'device is already connected');
                break;
              }

              await _refreshConnectingState(connectMap);
              await _refreshConnectedState(connectMap);
              if(isAnalyzerConnected) {
                mConnectedAnalyzer = deviceEntity;
                mAnalyzerName = deviceEntity.bluetoothName ?? '';
                mAnalyzerMac = deviceEntity.macAddress ?? '';
                analyzerParams['bluetoothName'] =  deviceEntity.bluetoothName ?? '';
                analyzerParams['macAddress'] = deviceEntity.macAddress ?? '';
                discoverServices(analyzerParams,1);
              } else {
                _stopConnectAnalyzerTimer();
                _stopAnalyzerDiscoverTimer();
                BiochemicalDataPipeline.instance.clearBuffer();
                EventBus().emit(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE,deviceEntity);
              }
            } else if (mEaglenosCgmMac.toLowerCase() == deviceEntity.macAddress?.toLowerCase()) {
              if (EaglenosCgmBridge.instance.isSupported) {
                break;
              }
              if(isEaglenosConnected && deviceEntity.state == 2) {
                LogUtil().logE(tag: TAG, msg: 'cgm device is already connected');
                break;
              }

              await _refreshConnectingState(connectMap);
              await _refreshConnectedState(connectMap);
              if(isEaglenosConnected) {
                mCgmBluetoothDevice = deviceEntity;
                mEaglenosCgmName = deviceEntity.bluetoothName ?? '';
                mEaglenosCgmMac = deviceEntity.macAddress ?? '';

                Map<String,dynamic> dataMap = {};
                dataMap['bluetoothName'] =  deviceEntity.bluetoothName ?? '';
                dataMap['macAddress'] = deviceEntity.macAddress ?? '';
                dataMap['mtu'] = 255 ;
                requestMtu(dataMap);
              } else {
                _stopConnectEaglenosCGMTimer();
                _stopCgmDiscoverTimer();
                EventBus().emit(EventBusName.EAGLENOS_CGM_DEVICE_STATE_CHANGE,deviceEntity);
              }
            } else {
              String libre2Mac = await LocalStorage.get(LocalStorageKey.LIBRE2_MAC_ADDRESS) ?? '';
              //Libre2
              if(libre2Mac == deviceEntity.macAddress) {
                if (Libre2CgmBridge.instance.isSupported) {
                  break;
                }
                String libre2Name = await LocalStorage.get(LocalStorageKey.LIBRE2_BLE_NAME) ?? '';
                if (deviceEntity.bluetoothName == null) {
                  connectMap['bluetoothName'] = libre2Name;
                }

                if(isLibre2Connected && deviceEntity.state == 2) {
                  LogUtil().logE(tag: TAG, msg: 'libre2 device is already connected');
                  break;
                }

                await _refreshConnectingState(connectMap);
                await _refreshConnectedState(connectMap);
                if(isLibre2Connected) {
                  isLibre2ServiceReady = false;
                  stopConnectLibre2Timer();
                  mLibre2BluetoothDevice = deviceEntity;

                  if((deviceEntity.bluetoothName ?? '').isEmpty) {
                    libre2DeviceParams['bluetoothName'] =  libre2Name;
                    deviceEntity.bluetoothName = libre2Name;
                  } else {
                    libre2DeviceParams['bluetoothName'] =  deviceEntity.bluetoothName ?? '';
                  }

                  if((deviceEntity.macAddress ?? '').isEmpty) {
                    libre2DeviceParams['macAddress'] = libre2Mac;
                    deviceEntity.macAddress = libre2Mac;
                  } else {
                    libre2DeviceParams['macAddress'] = deviceEntity.macAddress ?? '';
                  }
                  mLibre2DeviceName = deviceEntity.bluetoothName ?? '';
                  mLibre2DeviceMac = deviceEntity.macAddress ?? '';
                  discoverServices(libre2DeviceParams,2);
                } else {
                  _stopLibre2DiscoverTimer();
                  isLibre2ServiceReady = false;
                  EventBus().emit(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE_LIBRE2,deviceEntity);
                }
              }
            }
            break;
          case mtuChanged:
            if (EaglenosCgmBridge.instance.isSupported) {
              break;
            }
            LogUtil().logE(tag: TAG, msg: 'mtuChanged = $result');
            cgmDeviceParams['bluetoothName'] = mEaglenosCgmName;
            cgmDeviceParams['macAddress'] = mEaglenosCgmMac;
            discoverServices(cgmDeviceParams, 3);
            break;
          case discoverServicesResult://发现设备服务
            List<BluetoothServiceEntity>? serviceList = JsonConvert.fromJsonAsT<List<BluetoothServiceEntity>>(json.decode(data));
            print('tag:$TAG, msg: discoverServices == $serviceList');
            if((serviceList ?? []).isNotEmpty) {
              bool isLibre2Service = false;
              bool isEaglenosCgmService = false;
              bool isAnalyzerService = false;
              BluetoothServiceEntity? serviceEntity;
              for (var service in serviceList!) {
                if(service.serviceUUID?.toLowerCase() == Libre2BleUUID.SERVICE_UUID
                    && service.characteristicUUID?.toLowerCase() == Libre2BleUUID.BLE_LOGIN_UUID) {
                  isLibre2Service = true;
                  break;
                } else if((service.serviceUUID?.length ?? 0) >= 8
                    && service.serviceUUID?.substring(4,8).toLowerCase() == EaglenosCgmBleUUID.SERVICE_UUID.substring(4,8)) {
                  if((service.characteristicUUID?.length ?? 0) >= 8) {
                    if(service.characteristicUUID?.substring(4,8).toLowerCase() == EaglenosCgmBleUUID.BLE_NOTIFY_UUID.substring(4,8)) {
                      isEaglenosCgmService = true;
                      serviceEntity = service;
                    } else if(service.characteristicUUID?.substring(4,8).toLowerCase() == EaglenosCgmBleUUID.BLE_WRITE_UUID.substring(4,8)) {
                      cgmWriteServiceEntity = service;
                    }
                  }
                } else if(service.characteristicUUID?.toLowerCase() == AnalyzerBleUUID.android_notifyCharacteristic
                    || service.characteristicUUID?.toLowerCase() == AnalyzerBleUUID.iOS_notifyCharacteristic) {
                  isAnalyzerService = true;
                }
              }

              if(isLibre2Service) {
                isLibre2ServiceReady = true;
                CgmSlotCoordinator.instance.onSessionReady(
                  deviceKind: DeviceKind.libre2Cgm,
                  mac: mLibre2DeviceMac,
                  legacySession: !Libre2CgmBridge.instance.isSupported,
                );
                //蓝牙连接状态变化,通知UI刷新
                EventBus().emit(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE_LIBRE2,mLibre2BluetoothDevice);
                _stopLibre2DiscoverTimer();
                //启用蓝牙通知服务
                _startEnableNotification(serviceList, isLibre2Service);
              } else if(isEaglenosCgmService) {
                _stopCgmDiscoverTimer();
                //启用蓝牙通知服务
                _startEnableCgmNotification(serviceEntity);
              } else if(isAnalyzerService) {
                //蓝牙连接状态变化,通知UI刷新
                EventBus().emit(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE, mConnectedAnalyzer);
                _stopConnectAnalyzerTimer();
                _stopAnalyzerDiscoverTimer();
                //启用蓝牙通知服务
                _startEnableNotification(serviceList, isLibre2Service);

                //从待连接列表移除生化分析仪
                if(connectDeviceMap.containsKey(mConnectedAnalyzer?.macAddress)) {
                  connectDeviceMap.remove(mConnectedAnalyzer?.macAddress);
                }

                //检查是否有晶捷CGM待连接
                if(connectDeviceMap.containsKey(mEaglenosCgmMac)) {
                  print('$TAG: startScanCgm --1');
                  startScanCgm(deviceName: mEaglenosCgmName,deviceMac: mEaglenosCgmMac,bindDevice: isCgmBind,showDialog: isShowDialog);
                }
              }
            }
            break;
          case descriptorWriteResult:
            LogUtil().logE(tag: TAG, msg: result);
            DescriptorResultEntity? descriptorResult = JsonConvert.fromJsonAsT<DescriptorResultEntity>(json.decode(data));
            if(descriptorResult?.characteristicUUID?.toLowerCase() == Libre2BleUUID.BLE_LOGIN_UUID) {
              if(descriptorResult?.state == 0) {
                conphase = 2;
                Map<String,String> writeMap = {};
                writeMap['bluetoothName'] =  mLibre2DeviceName;
                writeMap['macAddress'] =  mLibre2DeviceMac;
                writeMap['serviceUUID'] = Libre2BleUUID.SERVICE_UUID;
                writeMap['characteristicUUID'] = descriptorResult?.characteristicUUID ?? '';
                writeMap['command'] = ByteUtil.bytesToHexString([32]);
                writeCharacteristic(writeMap);
              }
            } else if((descriptorResult?.characteristicUUID?.length == 4
                && descriptorResult?.characteristicUUID?.toLowerCase() == EaglenosCgmBleUUID.BLE_NOTIFY_UUID.substring(4,8)) //iOS 特征值为4位
                || ((descriptorResult?.characteristicUUID?.length ?? 0) >= 8
                    && descriptorResult?.characteristicUUID?.substring(4,8).toLowerCase() == EaglenosCgmBleUUID.BLE_NOTIFY_UUID.substring(4,8))) { //Android特征值
              _stopConnectEaglenosCGMTimer();

              //从待连接列表移除cgm
              if(connectDeviceMap.containsKey(mCgmBluetoothDevice?.macAddress)) {
                connectDeviceMap.remove(mCgmBluetoothDevice?.macAddress);
              }

              //检查是否有生化分析仪设备待连接
              if(connectDeviceMap.containsKey(mAnalyzerMac)) {
                print('$TAG: startScanAnalyzer --1');
                startScanAnalyzer(deviceName: mAnalyzerName,deviceMac: mAnalyzerMac);
              }

              if(descriptorResult?.state == 0) {
                CgmSlotCoordinator.instance.onSessionReady(
                  deviceKind: DeviceKind.eaglenosCgm,
                  mac: mEaglenosCgmMac,
                  legacySession: !EaglenosCgmBridge.instance.isSupported,
                );
                if(isCgmBind) {
                  EventBus().emit(EventBusName.EAGLENOS_CGM_DEVICE_STATE_CHANGE_BIND, mCgmBluetoothDevice);
                } else {
                  EventBus().emit(EventBusName.EAGLENOS_CGM_DEVICE_STATE_CHANGE, mCgmBluetoothDevice);
                }
              }
            }
            break;
          case readCharacteristicResult: //蓝牙读取结果
            LogUtil().logE(tag: TAG, msg: result);
            break;
          case characteristicChanged: //蓝牙数据更新
            await _handleLegacyCharacteristicChanged(data);
            break;
          case writeCharacteristicResult:
            LogUtil().logE(tag: TAG, msg: result);
            break;
          case authenticateStreamResult:
            LogUtil().logE(tag: TAG, msg: 'authenticateStreamResult = $result');
            Map<String, dynamic> authDataMap = json.decode(data);
            if (Libre2CgmBridge.instance.isSupported) {
              await Libre2CgmBridge.instance.handleAuthenticateStreamResult(authDataMap);
              break;
            }
            String bArr3Hex = authDataMap['bArr3Hex'] ?? '';
            contactInt = authDataMap['contactInt'] ?? 0;
            if(bArr3Hex.isNotEmpty) {
              conphase = 3;
              Map<String,String> writeMap = {};
              writeMap['bluetoothName'] =  mLibre2DeviceName;
              writeMap['macAddress'] =  mLibre2DeviceMac;
              writeMap['serviceUUID'] = Libre2BleUUID.SERVICE_UUID;
              writeMap['characteristicUUID'] = Libre2BleUUID.BLE_LOGIN_UUID;
              writeMap['command'] = bArr3Hex;
              writeCharacteristic(writeMap);
            } else {
              disconnectBle(libre2DeviceParams, isLibre2Device: true);
            }
            break;
          case checkContactIntResult:
            LogUtil().logE(tag: TAG, msg: 'checkContactIntResult = $result');
            Map<String, dynamic> checkDataMap = json.decode(data);
            if (Libre2CgmBridge.instance.isSupported) {
              await Libre2CgmBridge.instance.handleCheckContactIntResult(checkDataMap);
              break;
            }
            contactInt = checkDataMap['contactInt'] ?? 0;
            if(contactInt > 0) {
              conphase = 4;
              Map<String, dynamic> params = {};
              params['bluetoothName'] = mLibre2DeviceName;
              params['macAddress'] = mLibre2DeviceMac;
              params['serviceUUID'] = Libre2BleUUID.SERVICE_UUID;
              params['characteristicUUID'] = Libre2BleUUID.BLE_DATA_UUID;
              params['descriptorUUID'] = Libre2BleUUID.DESCRIPTOR_UUID;
              params['property'] = 1;
              params['enable'] = true;
              enableNotification(params);
            } else {
              disconnectBle(libre2DeviceParams, isLibre2Device: true);
            }
            break;
          case parseGlucoseResult:
            AlgorithmResultsData? glucoseData = JsonConvert.fromJsonAsT<AlgorithmResultsData>(json.decode(data));
            if (Libre2CgmBridge.instance.isSupported) {
              Libre2CgmBridge.instance.handleParseGlucoseResult(glucoseData);
              break;
            }
            EventBus().emit(EventBusName.BLE_GLUCOSE_RESULT,glucoseData);
            break;
          default:
            break;
        }

      } catch (e) {
        LogUtil().logE(tag: TAG, msg: e.toString());
      }
      return '';
    });
  }

  Future<void> _refreshConnectingState(Map<String, String> params) async {
    try {
      final connectingResult =
          await _methodChannel.invokeMethod<String>(bleIsConnecting, params);
      if (connectingResult == null || connectingResult.isEmpty) return;
      final responseData = json.decode(connectingResult) as Map;
      final resultData = responseData['data'];
      if (resultData == null) return;
      final resultMap = json.decode(resultData as String) as Map;
      final macAddress = resultMap['macAddress'] as String? ?? '';
      final dynamic connectingRaw = resultMap['connecting'];
      final bool connecting = connectingRaw == 1 || connectingRaw == true;
      if (macAddress == mAnalyzerMac) {
        isAnalyzerConnecting = connecting;
      } else if (macAddress == mLibre2DeviceMac) {
        isLibre2Connecting = connecting;
      } else if (macAddress == mEaglenosCgmMac) {
        isEaglenosConnecting = connecting;
      }
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '_refreshConnectingState ex=$e');
    }
  }

  Future<void> _refreshConnectedState(Map<String, String> params) async {
    try {
      final connectedResult =
          await _methodChannel.invokeMethod<String>(bleIsConnected, params);
      if (connectedResult == null || connectedResult.isEmpty) return;
      final responseData = json.decode(connectedResult) as Map;
      final resultData = responseData['data'];
      if (resultData == null) return;
      final resultMap = json.decode(resultData as String) as Map;
      final macAddress = resultMap['macAddress'] as String? ?? '';
      final dynamic connectedRaw = resultMap['connected'];
      final bool connected = connectedRaw == 1 || connectedRaw == true;
      if (macAddress == mAnalyzerMac) {
        isAnalyzerConnected = connected;
      } else if (macAddress == mLibre2DeviceMac) {
        isLibre2Connected = connected;
      } else if (macAddress == mEaglenosCgmMac) {
        isEaglenosConnected = connected;
      }
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '_refreshConnectedState ex=$e');
    }
  }

  Future<void> _isScanning() async {
    if(Platform.isAndroid) {
      String scanningResult = await _methodChannel.invokeMethod(bleIsScanning);
      Map responseData = json.decode(scanningResult);
      String resultData = responseData['data'];
      Map resultMap = json.decode(resultData);
      isScanning = resultMap['scanning'];
    }
  }

  bool get _usesPlatformDiscoveryScan =>
      BlePlatformChannel.instance.isNativeSupported;

  void _ensurePlatformScanListener() {
    if (!_usesPlatformDiscoveryScan || _platformScanSubscription != null) {
      return;
    }
    _platformScanSubscription =
        BlePlatformChannel.instance.events.listen(_onPlatformBleEvent);
  }

  void _onPlatformBleEvent(Map<String, dynamic> event) {
    if (event['type'] != 'scanResult') return;
    final mac = (event['mac'] as String?)?.trim() ?? '';
    if (mac.isEmpty) return;
    _handleDiscoveryScanResult(
      BluetoothDeviceEntity()
        ..bluetoothName = event['name'] as String? ?? ''
        ..macAddress = mac
        ..rssi = event['rssi'] as int?,
    );
  }

  void _handleDiscoveryScanResult(BluetoothDeviceEntity? scannedDevice) {
    if ((scannedDevice?.bluetoothName ?? '').startsWith(AnalyzerValue.NAME_FILTER)) {
      if (mAnalyzerName.isNotEmpty && mAnalyzerMac.isNotEmpty) {
        _scanAnalyzerResult(scannedDevice);
      } else {
        EventBus().emit(EventBusName.SCAN_RESULT, scannedDevice);
      }
    }

    if (mEaglenosCgmName.isNotEmpty &&
        mEaglenosCgmName.startsWith(EaglenosCgmConstant.NAME_FILTER)) {
      if (EaglenosCgmBridge.instance.isSupported) {
        return;
      }
      if (isShowDialog) {
        EventBus().emit(EventBusName.EAGLENOS_SCAN_RESULT, scannedDevice);
      } else {
        _scanEaglenosResult(scannedDevice);
      }
    }
  }

  Future<void> startScan() async {
    if (BleScanCoordinator.instance.isPumpBindScanActive) {
      LogUtil().logE(tag: TAG, msg: 'startScan skipped, pump bind active');
      return;
    }
    if (await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
      LogUtil().logE(tag: TAG, msg: 'bluetooth off, cannot scan');
      isScanning = false;
      _platformDiscoveryScanActive = false;
      return;
    }
    await BleScanCoordinator.instance.prepareLegacyDiscoveryScan();
    LogUtil().logE(tag: TAG, msg: 'invoke => startScan');
    isScanning = true;
    _stopScanTimer();
    _startScanTimer();
    try {
      if (_usesPlatformDiscoveryScan) {
        final started = await BleOrchestrator.shared.startScan();
        _platformDiscoveryScanActive = started;
        if (!started) {
          isScanning = false;
        }
      } else {
        _platformDiscoveryScanActive = false;
        await _methodChannel.invokeMethod(bleStartScan);
      }
      LocalStorage.save(
        LocalStorageKey.TIME_BLE_START_SCAN,
        MyDateUtil.formatyDateMdHmss(DateTime.now()),
      );
    } catch (e) {
      isScanning = false;
      _platformDiscoveryScanActive = false;
      LogUtil().logE(tag: TAG, msg: 'startScan failed: $e');
    }
  }

  //结束扫描；[force] 用于绑泵等需要强制释放原生扫描槽位的场景
  Future<void> stopScan({bool force = false}) async {
    LogUtil().logE(tag: TAG, msg: 'invoke => stopScan, isScanning = $isScanning, length = ${connectDeviceMap.length}, force = $force');
    if (!isScanning && !force) {
      return;
    }
    isScanning = false;
    _stopScanTimer();
    if (_usesPlatformDiscoveryScan && (_platformDiscoveryScanActive || force)) {
      await BleOrchestrator.shared.stopScan();
      await BleOrchestrator.shared.releaseScanLease(BleScanLease.generalDiscovery);
      _platformDiscoveryScanActive = false;
    }
    if (!_usesPlatformDiscoveryScan || force) {
      await _methodChannel.invokeMethod(bleStopScan);
    }
  }

  //当前有设备待连接, 每60秒重新开始一次蓝牙扫描
  Future<void> _startScanTimer() async {
    mScanTimer ??= Timer.periodic(Duration(seconds: 60), (time) async {
      String lastStartTime = await LocalStorage.get(LocalStorageKey.TIME_BLE_START_SCAN) ?? '';
      int lastFrom = MyDateUtil.getSecondsFromCurrent(lastStartTime);
      LogUtil().logE(tag: TAG, msg: 'scan timer, last scan time = $lastFrom seconds, deviceMap length = ${connectDeviceMap.length}');
      if(connectDeviceMap.isNotEmpty) {
        if((lastStartTime.isEmpty || lastFrom == -1 || lastFrom >= 60)) {
          await stopScan();
          Future.delayed(Duration(seconds: 3),() async {
            if (await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
              LogUtil().logE(tag: TAG, msg: 'scan timer, ble off, return');
              isScanning = false;
              return;
            }
            if (BleScanCoordinator.instance.isPumpBindScanActive) {
              LogUtil().logE(tag: TAG, msg: 'scan timer, pump bind active');
              return;
            }
            await startScan();
          });
        }
      } else {
        _stopScanTimer();
      }
    });
  }

  void _stopScanTimer() {
    mScanTimer?.cancel();
    mScanTimer = null;
  }

  //开始扫描蓝牙(生化分析仪)
  Future<void> startScanAnalyzer({String? deviceName, String? deviceMac}) async {
    if (BiochemicalAnalyzerBridge.instance.isSupported) {
      await BiochemicalAnalyzerBridge.instance.startScanAnalyzer(
        deviceName: deviceName,
        deviceMac: deviceMac,
      );
      return;
    }
    //将设备加入连接列表
    if((deviceName ?? '').isNotEmpty && (deviceMac ?? '').isNotEmpty) {
      Map<String, String> deviceMap = {};
      deviceMap['bluetoothName'] = deviceName ?? '';
      deviceMap['macAddress'] = deviceMac ?? '';

      await _refreshConnectingState(deviceMap);
      await _refreshConnectedState(deviceMap);
      if(isAnalyzerConnecting || isAnalyzerConnected) {
        return;
      } else {
        mAnalyzerName = deviceName ?? '';
        mAnalyzerMac = deviceMac ?? '';
        connectDeviceMap[mAnalyzerMac] = deviceMap;
      }
    }
    await startScan();
  }

  //获取手机已自动连接的仪器(仅iOS)
  Future<void> getConnectedDevice(String deviceName, String macAddress) async {
    Map<String, String> params = {};
    params['bluetoothName'] = deviceName;
    params['macAddress'] = macAddress;
    params['serviceUUID'] = AnalyzerBleUUID.iOS_serviceUUID;
    print('$TAG: invoke => getConnectedDevice');
    _methodChannel.invokeMethod(bleGetConnectedDevice,params);
  }

  //开始连接
  Future<void> connectBle(Map<String,String> deviceMap,{bool isLibre2Device = false}) async {
    if(await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
      LogUtil().logE(tag: TAG,msg: 'libre2 connect, but bluetooth off');
      return;
    }

    if(isLibre2Device) {
      await _refreshConnectingState(deviceMap);
      await _refreshConnectedState(deviceMap);
      if(isLibre2Connected || isLibre2Connecting) {
        print('$TAG: Libre2 isConnecting=$isLibre2Connecting, isConnected=$isLibre2Connected');
        return;
      }
      isLibre2ServiceReady = false;
      conphase = 1;
      mLibre2BluetoothDevice = null;
      mLibre2DeviceName = deviceMap['bluetoothName'] ?? '';
      mLibre2DeviceMac = deviceMap['macAddress'] ?? '';
      if (Libre2CgmBridge.instance.isSupported) {
        print('$TAG: invoke => libre2 bridge connect');
        await Libre2CgmBridge.instance.connect(deviceMap);
        return;
      }
      startConnectLibre2Timer();
      print('$TAG: invoke => ble_connect(Libre2)');
      _methodChannel.invokeMethod(bleConnect,deviceMap);
    } else {
      await _refreshConnectingState(deviceMap);
      await _refreshConnectedState(deviceMap);
      if(isAnalyzerConnected || isAnalyzerConnecting) {
        LogUtil().logD(tag: TAG, msg: 'analyzer isConnecting=$isAnalyzerConnecting, isConnected=$isAnalyzerConnected');
        return;
      }
      mConnectedAnalyzer = null;
      mAnalyzerName = deviceMap['bluetoothName'] ?? '';
      mAnalyzerMac = deviceMap['macAddress'] ?? '';
      BiochemicalDataPipeline.instance.clearBuffer();
      if (BiochemicalAnalyzerBridge.instance.isSupported) {
        _startConnectAnalyzerTimer();
        print('$TAG: invoke => biochemical connect(analyzer)');
        await BiochemicalAnalyzerBridge.instance.connect(
          macAddress: mAnalyzerMac,
          bluetoothName: mAnalyzerName,
        );
        return;
      }
      //停止扫描
      await stopScan();
      _startConnectAnalyzerTimer();
      print('$TAG: invoke => ble_connect(analyzer)');
      _methodChannel.invokeMethod(bleConnect,deviceMap);
    }
  }

  //断开连接
  Future<void> disconnectBle(Map<String,String> deviceMap,{bool isLibre2Device = false}) async {
    await _refreshConnectingState(deviceMap);
    await _refreshConnectedState(deviceMap);
    if(isLibre2Device) {
      if (Libre2CgmBridge.instance.isSupported) {
        await Libre2CgmBridge.instance.disconnect(notifyUi: isLibre2ServiceReady);
        return;
      }
      final bool notifyUi = isLibre2ServiceReady;
      isLibre2ServiceReady = false;
      CgmSlotCoordinator.instance.onDisconnected();
      if(isLibre2Connected || isLibre2Connecting) {
        isLibre2Connected = false;
        isLibre2Connecting = false;
        mLibre2BluetoothDevice = null;
        stopConnectLibre2Timer();
        print('$TAG: invoke => disconnectLibre2Ble');
        _methodChannel.invokeMethod(bleDisconnect,deviceMap);
      }
      if (notifyUi) {
        _emitLibre2UiRefresh(state: 0);
      }
    } else {
      if(isAnalyzerConnected || isAnalyzerConnecting) {
        isAnalyzerConnected = false;
        isAnalyzerConnecting = false;
        mConnectedAnalyzer = null;
        BiochemicalDataPipeline.instance.clearBuffer();
        print('$TAG: invoke => disConnectBle');
        if (BiochemicalAnalyzerBridge.instance.isSupported) {
          await BiochemicalAnalyzerBridge.instance.disconnect();
        } else {
          _methodChannel.invokeMethod(bleDisconnect,deviceMap);
        }
      }
    }
  }

  Future<void> requestMtu(Map<String,dynamic> deviceMap) async {
    print('$TAG: invoke => requestMtu');
    _methodChannel.invokeMethod(bleRequestMtu,deviceMap);
  }

  //发现当前已连接的设备服务 type: 1:生化分析仪，2:Libre2，3:eaglenos cgm
  Future<void> discoverServices(Map<String,String> deviceMap, int type) async {
    if(type == 1) {
      _startAnalyzerDiscoverTimer();
    } else if(type == 2) {
      _startLibre2DiscoverTimer();
    } else if(type == 3) {
      _startCgmDiscoverTimer();
    }
    print('$TAG: invoke => discoverServices');
    _methodChannel.invokeMethod(bleDiscoverServices,deviceMap);
  }

  //启用服务
  Future<void> enableNotification(Map<String,dynamic> characteristicMap) async {
    LogUtil().logE(tag: TAG, msg: 'invoke => enableNotification $characteristicMap');
    _methodChannel.invokeMethod(bleEnableNotification,characteristicMap);
  }

  //读指定的characteristic
  Future<void> readCharacteristic(Map<String,dynamic> characteristicMap) async {
    print('$TAG: invoke => readCharacteristic');
    _methodChannel.invokeMethod(bleReadCharacteristic,characteristicMap);
  }

  //向指定的characteristic写数据
  Future<void> writeCharacteristic(Map<String,dynamic> characteristicMap) async {
    print('$TAG: invoke => writeCharacteristic');
    if (EaglenosCgmBridge.instance.isPlatformManaged) {
      final command = characteristicMap['command'] as String? ?? '';
      if (command.isNotEmpty) {
        await EaglenosCgmBridge.instance.writeCharacteristic(command);
        return;
      }
    }
    await _methodChannel.invokeMethod(bleWriteCharacteristic, characteristicMap);
  }

  //清除生化分析仪缓存数据
  void clearAnalyzerCache() {
    mAnalyzerName = '';
    mAnalyzerMac = '';
  }

  //释放蓝牙资源
  Future<void> releaseBle(Map<String,String> deviceMap) async {
    if(connectDeviceMap.containsKey(deviceMap['macAddress'] ?? '')) {
      connectDeviceMap.remove(deviceMap['macAddress']);
    }

    if(connectDeviceMap.isEmpty) {
      isScanning = false;
    }

    isAnalyzerConnected = false;
    isAnalyzerConnecting = false;
    mConnectedAnalyzer = null;
    BiochemicalDataPipeline.instance.clearBuffer();
    String bluetoothName = deviceMap['bluetoothName'] ?? '';
    String macAddress = deviceMap['macAddress'] ?? '';
    if(bluetoothName.isNotEmpty && macAddress.isNotEmpty) {
      print('$TAG: invoke => releaseBle');
      _methodChannel.invokeMethod(releaseBleDevice, deviceMap);
    }
  }

  //释放蓝牙资源
  Future<void> releaseLibre2Ble(Map<String,String> deviceMap) async {
    final bool notifyUi = isLibre2ServiceReady;
    isLibre2Connected = false;
    isLibre2Connecting = false;
    isLibre2ServiceReady = false;
    mLibre2BluetoothDevice = null;
    if (notifyUi) {
      _emitLibre2UiRefresh(state: 0);
    }
    String bluetoothName = deviceMap['bluetoothName'] ?? '';
    String macAddress = deviceMap['macAddress'] ?? '';
    if(bluetoothName.isNotEmpty && macAddress.isNotEmpty) {
      print('$TAG: invoke => releaseLibre2Ble');
      _methodChannel.invokeMethod(releaseBleDevice, deviceMap);
    }
  }

  //生化分析仪连接超时处理
  void _startConnectAnalyzerTimer() {
    //先停止之前的定时器
    _stopConnectAnalyzerTimer();
    mAnalyzerConnectTimeoutTimer = Timer.periodic(Duration(seconds: 45), (timer) async {
      LogUtil().logE(tag: TAG, msg: 'connect analyzer timeout');
      mAnalyzerConnectTimeoutTimer?.cancel();
      mAnalyzerConnectTimeoutTimer = null;
      await _refreshConnectingState(analyzerParams);
      await _refreshConnectedState(analyzerParams);
      if(isAnalyzerConnected || isAnalyzerConnecting) {
        _stopAnalyzerDiscoverTimer();
        disconnectBle(analyzerParams);
      }
      mAnalyzerName = '';
      mAnalyzerMac = '';
      if(connectDeviceMap.isNotEmpty) {
        startScanAnalyzer();
      }
    });
  }

  void _stopConnectAnalyzerTimer() {
    mAnalyzerConnectTimeoutTimer?.cancel();
    mAnalyzerConnectTimeoutTimer = null;
  }

  //Libre2蓝牙连接超时处理
  Future<void> startConnectLibre2Timer() async {
    mLibre2ConnectTimeoutTimer ??= Timer.periodic(Duration(seconds: 65), (time) async {
      LogUtil().logE(tag: TAG, msg: 'connect Libre2 timeout');
      String bluetoothName = await LocalStorage.get(LocalStorageKey.LIBRE2_BLE_NAME) ?? '';
      String macAddress = await LocalStorage.get(LocalStorageKey.LIBRE2_MAC_ADDRESS) ?? '';
      if(bluetoothName.isNotEmpty && macAddress.isNotEmpty) {
        Map<String, String> deviceMap = {};
        deviceMap['bluetoothName'] = bluetoothName;
        deviceMap['macAddress'] = macAddress;
        await releaseLibre2Ble(deviceMap);
        Future.delayed(Duration(milliseconds: 500),() async {
          if(await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
            LogUtil().logE(tag: TAG,msg: 'libre2 connect, but bluetooth off');
            return;
          }
          await _refreshConnectingState(deviceMap);
          await _refreshConnectedState(deviceMap);
          if(isLibre2Connected || isLibre2Connecting) {
            print('$TAG: Libre2 isConnecting=$isLibre2Connecting, isConnected=$isLibre2Connected');
            return;
          }
          conphase = 1;
          mLibre2BluetoothDevice = null;
          print('$TAG: invoke => ble_connect(Libre2)');
          _methodChannel.invokeMethod(bleConnect, deviceMap);
        });
      } else {
        LogUtil().logE(tag: TAG, msg: 'connect Libre2 timeout, no Libre2 device');
      }
    });
  }

  void stopConnectLibre2Timer() {
    mLibre2ConnectTimeoutTimer?.cancel();
    mLibre2ConnectTimeoutTimer = null;
  }

  //生化分析仪发现服务定时器
  void _startAnalyzerDiscoverTimer() {
    _analyzerDiscoverServiceTimer ??= Timer.periodic(Duration(milliseconds: 1500), (time) {
      _methodChannel.invokeMethod(bleDiscoverServices, analyzerParams);
      analyzerDiscoverCountNum++;
      if (analyzerDiscoverCountNum >= 2) {
        _stopAnalyzerDiscoverTimer();
        disconnectBle(analyzerParams);
      }
    });
  }

  void _stopAnalyzerDiscoverTimer() {
    _analyzerDiscoverServiceTimer?.cancel();
    analyzerDiscoverCountNum = 0;
    _analyzerDiscoverServiceTimer = null;
  }

  //Libre2蓝牙发现服务超时处理
  void _startLibre2DiscoverTimer() {
    _libre2DiscoverServerTimer ??= Timer.periodic(Duration(milliseconds: 1500), (time) {
      _methodChannel.invokeMethod(bleDiscoverServices,libre2DeviceParams);
      libre2CountNum++;
        if(libre2CountNum >= 5) {
          _stopLibre2DiscoverTimer();
          isLibre2ServiceReady = false;
          _emitLibre2UiRefresh(state: 0);
          disconnectBle(libre2DeviceParams, isLibre2Device: true);
          //通知界面刷新并且重新连接
          Future.delayed(Duration(seconds: 3),() {
            EventBus().emit(EventBusName.BLUETOOTH_CONNECT_CHANGE_LIBRE2);
          });
        }
    });
  }

  void _stopLibre2DiscoverTimer() {
    _libre2DiscoverServerTimer?.cancel();
    libre2CountNum = 0;
    _libre2DiscoverServerTimer = null;
  }

  /// 通知 CGM 页刷新 Libre2 蓝牙图标（服务就绪 / 断连 / 发现失败）
  void _emitLibre2UiRefresh({required int state}) {
    final BluetoothDeviceEntity entity = BluetoothDeviceEntity()
      ..bluetoothName = mLibre2DeviceName.isNotEmpty
          ? mLibre2DeviceName
          : mLibre2BluetoothDevice?.bluetoothName
      ..macAddress = mLibre2DeviceMac.isNotEmpty
          ? mLibre2DeviceMac
          : mLibre2BluetoothDevice?.macAddress
      ..state = state;
    EventBus().emit(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE_LIBRE2, entity);
  }

  //处理扫描结果
  Future<void> _scanAnalyzerResult(BluetoothDeviceEntity? bluetoothDevice) async {
    //没有绑定仪器，不需要处理扫描结果
    if (mAnalyzerMac.isEmpty) {
      return;
    }

    if ((bluetoothDevice?.bluetoothName ?? '').isEmpty) {
      return;
    }

    //不是绑定的设备不处理
    if (mAnalyzerMac.toLowerCase() != (bluetoothDevice?.macAddress ?? '').toLowerCase()) {
      return;
    }
    Map<String, String> params = {};
    params['bluetoothName'] = mAnalyzerName;
    params['macAddress'] = mAnalyzerMac;

    //设备已连接或者正在连接,不需要继续连接
    await _refreshConnectingState(params);
    await _refreshConnectedState(params);
    if (isAnalyzerConnected || isAnalyzerConnecting) {
      LogUtil().logE(tag: TAG, msg: 'onBleScan isConnected = ${isAnalyzerConnected || isAnalyzerConnecting}');
      return;
    }
    LogUtil().logE(
        tag: TAG, msg: 'onBleScan ${bluetoothDevice?.bluetoothName}(${bluetoothDevice?.macAddress}), start auto connect');
    //连接蓝牙设备
    await connectBle(params);
  }

  //启用蓝牙通知
  Future<void> _startEnableNotification(List<BluetoothServiceEntity> serviceList, bool isLibre2Service) async {
    String notifyCharacteristic;
    String descriptorUUID;
    String bluetoothName;
    String macAddress;
    if(isLibre2Service) {
      notifyCharacteristic = Libre2BleUUID.BLE_LOGIN_UUID;
      descriptorUUID = Libre2BleUUID.DESCRIPTOR_UUID;
      bluetoothName = mLibre2DeviceName;
      macAddress = mLibre2DeviceMac;
    } else {
      bluetoothName = mAnalyzerName;
      macAddress = mAnalyzerMac;
      if(Platform.isAndroid) {
        notifyCharacteristic = AnalyzerBleUUID.android_notifyCharacteristic;
        descriptorUUID = AnalyzerBleUUID.android_descriptorUUID;
      } else {
        notifyCharacteristic = AnalyzerBleUUID.iOS_notifyCharacteristic;
        descriptorUUID = AnalyzerBleUUID.iOS_descriptorUUID;
      }
    }

    for (var service in serviceList) {
      if (service.characteristicUUID?.toLowerCase() == notifyCharacteristic) {
        Map<String, dynamic> params = {};
        params['bluetoothName'] = bluetoothName;
        params['macAddress'] = macAddress;
        params['serviceUUID'] = service.serviceUUID ?? '';
        params['characteristicUUID'] = notifyCharacteristic;
        params['descriptorUUID'] = descriptorUUID;
        params['property'] = 1;
        params['enable'] = true;
        enableNotification(params);
      }
    }
  }

  //解析生化分析仪接收到的蓝牙数据
  Future<void> _handleLegacyCharacteristicChanged(String data) async {
    try {
      final Map<String, dynamic> valueMap = json.decode(data);
      final String characteristicUuid = valueMap['characteristicUUID'] ?? '';
      if (characteristicUuid.isEmpty) return;

      switch (_resolveLegacyNotifyOwner(valueMap, characteristicUuid)) {
        case _LegacyNotifyOwner.skip:
          return;
        case _LegacyNotifyOwner.biochemical:
          await _parseAnalyzerResult(data);
          return;
        case _LegacyNotifyOwner.libre2:
          if (characteristicUuid.toLowerCase() ==
              Libre2BleUUID.BLE_LOGIN_UUID) {
            await _parseLibre2Auth(data);
          } else if (characteristicUuid.toLowerCase() ==
              Libre2BleUUID.BLE_DATA_UUID) {
            await _parseLibre2Data(data);
          }
          return;
        case _LegacyNotifyOwner.eaglenos:
          if (_isEaglenosNotifyCharacteristic(characteristicUuid)) {
            EaglenosCgmOperator.instance.parseEaglenosCGMData(
              valueMap['value'] ?? '',
              isCgmBind,
            );
          }
          return;
        case _LegacyNotifyOwner.unknown:
          LogUtil().logD(
            tag: TAG,
            msg: 'legacy notify ignored uuid=$characteristicUuid',
          );
          return;
      }
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '_handleLegacyCharacteristicChanged ex=$e');
    }
  }

  _LegacyNotifyOwner _resolveLegacyNotifyOwner(
    Map<String, dynamic> valueMap,
    String characteristicUuid,
  ) {
    final mac = _normalizeBleMac(valueMap['macAddress'] as String?);
    final name = (valueMap['bluetoothName'] as String?) ?? '';

    if (BiochemicalAnalyzerBridge.instance.isSupported) {
      if (_macMatches(mac, mAnalyzerMac) ||
          (mac.isEmpty && isAnalyzerConnected && mAnalyzerMac.isNotEmpty)) {
        return _LegacyNotifyOwner.skip;
      }
    }

    if (EaglenosCgmBridge.instance.isSupported) {
      if (_macMatches(mac, mEaglenosCgmMac) ||
          (mac.isEmpty && isEaglenosConnected && mEaglenosCgmMac.isNotEmpty)) {
        return _LegacyNotifyOwner.skip;
      }
    }

    if (Libre2CgmBridge.instance.isSupported) {
      if (_macMatches(mac, mLibre2DeviceMac) ||
          (mac.isEmpty && isLibre2Connected && mLibre2DeviceMac.isNotEmpty)) {
        return _LegacyNotifyOwner.skip;
      }
    }

    if (mac.isNotEmpty) {
      if (_macMatches(mac, mLibre2DeviceMac)) {
        return _LegacyNotifyOwner.libre2;
      }
      if (_macMatches(mac, mEaglenosCgmMac)) {
        return _LegacyNotifyOwner.eaglenos;
      }
      if (_macMatches(mac, mAnalyzerMac)) {
        return _LegacyNotifyOwner.biochemical;
      }
    }

    if (_isAnalyzerNotifyCharacteristic(characteristicUuid)) {
      if (isAnalyzerConnected && mAnalyzerMac.isNotEmpty) {
        return _LegacyNotifyOwner.biochemical;
      }
      if (name.toUpperCase().startsWith('HS8')) {
        return _LegacyNotifyOwner.biochemical;
      }
    }

    if (characteristicUuid.toLowerCase() == Libre2BleUUID.BLE_LOGIN_UUID ||
        characteristicUuid.toLowerCase() == Libre2BleUUID.BLE_DATA_UUID) {
      if (isLibre2Connected && mLibre2DeviceMac.isNotEmpty) {
        return _LegacyNotifyOwner.libre2;
      }
    }

    if (_isEaglenosNotifyCharacteristic(characteristicUuid)) {
      if (isEaglenosConnected && mEaglenosCgmMac.isNotEmpty) {
        return _LegacyNotifyOwner.eaglenos;
      }
      if (name.toLowerCase().contains('eaglenos cgm')) {
        return _LegacyNotifyOwner.eaglenos;
      }
    }

    return _LegacyNotifyOwner.unknown;
  }

  String _normalizeBleMac(String? mac) => mac?.trim().toUpperCase() ?? '';

  bool _macMatches(String left, String right) {
    if (left.isEmpty || right.isEmpty) return false;
    return left == _normalizeBleMac(right);
  }

  bool _isAnalyzerNotifyCharacteristic(String characteristicUuid) {
    final lower = characteristicUuid.toLowerCase();
    return lower == AnalyzerBleUUID.android_notifyCharacteristic ||
        lower == AnalyzerBleUUID.iOS_notifyCharacteristic;
  }

  bool _isEaglenosNotifyCharacteristic(String characteristicUuid) {
    if (characteristicUuid.length < 8) return false;
    return characteristicUuid.substring(4, 8).toLowerCase() ==
        EaglenosCgmBleUUID.BLE_NOTIFY_UUID.substring(4, 8);
  }

  Future<void> _parseAnalyzerResult(String result) async {
    try {
      Map<String, dynamic> valueMap = json.decode(result);
      String characteristicUuid = valueMap['characteristicUUID'] ?? '';
      String value = valueMap['value'] ?? '';
      String notifyCharacteristic;
      if(Platform.isAndroid) {
        notifyCharacteristic = AnalyzerBleUUID.android_notifyCharacteristic;
      } else {
        notifyCharacteristic = AnalyzerBleUUID.iOS_notifyCharacteristic;
      }

      if (characteristicUuid.toLowerCase() != notifyCharacteristic) {
        LogUtil().logE(tag: TAG, msg: '$characteristicUuid != $notifyCharacteristic');
        return;
      }

      await BiochemicalDataPipeline.instance.handleNotifyHex(value);
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '_parseResult ex = ${e.toString()}');
    }
  }

  //解析Libre2鉴权数据
  Future<void> _parseLibre2Auth(String data) async {
    Map<String, dynamic> valueMap = json.decode(data);
    String value = valueMap['value'] ?? '';
    List<int> dataArray = ByteUtil.hexStringToBytes(value);
    if (conphase == 2) {
      if (dataArray.length != 14) {
        disconnectBle(libre2DeviceParams, isLibre2Device: true);
        return;
      }
      String sensorAuthKey = await LocalStorage.get(LocalStorageKey.LIBRE2_AUTH_KEY) ?? '';
      String tagId = await LocalStorage.get(LocalStorageKey.NFC_TAG_ID) ?? '';
      if(sensorAuthKey.isNotEmpty && tagId.isNotEmpty) {
        Map<String,dynamic> dataMap = {};
        dataMap['bluetoothName'] = mLibre2DeviceName;
        dataMap['macAddress'] = mLibre2DeviceMac;
        dataMap['value'] = value;
        dataMap['tagId'] = tagId;
        dataMap['sensorAuthKey'] = sensorAuthKey;
        dataMap['contactInt'] = contactInt;
        authenticateStream(dataMap);
      } else {
        disconnectBle(libre2DeviceParams, isLibre2Device: true);
      }
    } else if (conphase == 3) {
      List<int> valueArray = ByteUtil.hexStringToBytes(value);
      if(valueArray.length == 7) {
        buf25.setRange(0, valueArray.length, valueArray);
      } else {
        if(valueArray.length == 18) {
          buf25.setRange(7, 7 + valueArray.length, valueArray);

          Map<String,dynamic> dataMap = {};
          dataMap['bluetoothName'] = mLibre2DeviceName;
          dataMap['macAddress'] = mLibre2DeviceMac;
          dataMap['value'] = ByteUtil.bytesToHexString(buf25);
          dataMap['contactInt'] = contactInt;
          checkContactInt(dataMap);
        } else {
          disconnectBle(libre2DeviceParams, isLibre2Device: true);
        }
      }
    }
  }

  //Libre2鉴权
  Future<void> authenticateStream(Map<String,dynamic> dataMap) async {
    print('$TAG: invoke => authenticateStream');
    await CgmSdkBridgeChannel.instance.authenticateStream(dataMap);
  }

  //验证鉴权结果
  Future<void> checkContactInt(Map<String,dynamic> dataMap) async {
    print('$TAG: invoke => checkContactInt');
    await CgmSdkBridgeChannel.instance.checkContactInt(dataMap);
  }

  Future<void> _parseLibre2Data(String data) async {
    Map<String, dynamic> valueMap = json.decode(data);
    String value = valueMap['value'] ?? '';
    List<int> dataArray = ByteUtil.hexStringToBytes(value);
    int length = dataArray.length;
    if (length == 20) {
      packet.setRange(0, dataArray.length, dataArray);
      pack1 = true;
      pack2 = false;
    } else if (length == 18) {
      if (pack1) {
        packet.setRange(20, 20+dataArray.length, dataArray);
        pack2 = true;
      }
    } else if (length == 8) {
      if (pack1 && pack2) {
        pack1 = false;
        pack2 = false;
        packet.setRange(38, 38+dataArray.length, dataArray);

        HSPatientModelData? patient = await DBUtil().getSinglePatient();
        int activeTimeSeconds = MyDateUtil.getMillisecondsTime(patient?.cgmStartTime ?? '') ~/ 1000;
        String cgmSN = patient?.cgmSn ?? '';
        if (cgmSN.isEmpty) {
          cgmSN = await LocalStorage.get(LocalStorageKey.CGM_SN_KEY) ?? '';
        }
        double lastMeasureValue = await _resolveLibre2LastMeasureValue(packet, activeTimeSeconds, cgmSN);
        String calibration = await LocalStorage.get(LocalStorageKey.NFC_CALIBRATION) ?? '';
        Map<String,dynamic> dataMap = {};
        dataMap['bluetoothName'] = mLibre2DeviceName;
        dataMap['macAddress'] = mLibre2DeviceMac;
        dataMap['value'] = ByteUtil.bytesToHexString(packet);
        dataMap['contactInt'] = contactInt;
        dataMap['calibration'] = calibration;
        dataMap['sensorType'] = SensorType.LIBRE2_TYPE;
        dataMap['activeTimeSeconds'] = activeTimeSeconds;
        dataMap['lastMeasureValue'] = lastMeasureValue;
        parseLibre2Glu(dataMap);
      }
    }
  }

  //Libre2解析血糖
  Future<void> parseLibre2Glu(Map<String,dynamic> dataMap) async {
    print('$TAG: invoke => parseGluData');
    await CgmSdkBridgeChannel.instance.parseGluData(dataMap);
  }

  /// 上一分钟测量血糖值
  Future<double> _resolveLibre2LastMeasureValue(
      Uint8List bleData, int activeTimeSeconds, String cgmSN) async {
    if (bleData.length < 44 || cgmSN.isEmpty) {
      return 0;
    }
    int runTimeBleMin = ByteUtil.unsignedBytesToInt(bleData[42], bleData[43]);
    final int curTimeMin = DateTime.now().millisecondsSinceEpoch ~/ 60000;
    final int startTimeMin = activeTimeSeconds ~/ 60;
    int startTimeBleSec = (curTimeMin - runTimeBleMin) * 60;
    if (startTimeMin > 0) {
      runTimeBleMin = curTimeMin - startTimeMin;
      startTimeBleSec = startTimeMin * 60;
    }
    final int idTimeSec = startTimeBleSec + runTimeBleMin * 60;
    final String oneMinAgoGluTime = MyDateUtil.formatyDateMdHmss(DateTime.fromMillisecondsSinceEpoch((idTimeSec - 60) * 1000));
    final double lastValue = await DBUtil().getCgmGlucoseValueByMeasureTime(cgmSN, oneMinAgoGluTime);
    LogUtil().logE(
        tag: TAG,
        msg: lastValue > 0
            ? 'Libre2 oneMinAgo sn=$cgmSN time=$oneMinAgoGluTime value=$lastValue runTimeMin=$runTimeBleMin'
            : 'Libre2 oneMinAgo sn=$cgmSN time=$oneMinAgoGluTime none runTimeMin=$runTimeBleMin');
    return lastValue;
  }

  bool isEaglenosConnected = false;
  bool isEaglenosConnecting = false;
  Map<String, String> cgmDeviceParams = {};
  String mEaglenosCgmName = '';
  String mEaglenosCgmMac = '';
  BluetoothDeviceEntity? mCgmBluetoothDevice;
  //晶捷CGM蓝牙连接超时倒计时
  Timer? _eaglenosConnectTimer;
  //发现服务超时timer
  Timer? eaglenosDiscoverServerTimer;
  BluetoothServiceEntity? cgmWriteServiceEntity;
  //是否是绑定设备
  bool isCgmBind = false;
  //扫描到Eaglenos CGM自动弹窗
  bool isShowDialog = false;

  //开始扫描CGM蓝牙
  Future<void> startScanCgm({String? deviceName, String? deviceMac, bool bindDevice = false,bool showDialog = false}) async {
    mEaglenosCgmName = deviceName ?? '';
    mEaglenosCgmMac = deviceMac ?? '';
    //将设备加入连接列表
    if((deviceName ?? '').isNotEmpty && (deviceMac ?? '').isNotEmpty) {
      Map<String, String> deviceMap = {};
      deviceMap['bluetoothName'] = deviceName ?? '';
      deviceMap['macAddress'] = deviceMac ?? '';

      await _refreshConnectingState(deviceMap);
      await _refreshConnectedState(deviceMap);
      if(isEaglenosConnecting || isEaglenosConnected) {
        return;
      } else {
        mEaglenosCgmName = deviceName ?? '';
        mEaglenosCgmMac = deviceMac ?? '';
        connectDeviceMap[mEaglenosCgmMac] = deviceMap;
      }
    }

    isCgmBind = bindDevice;
    isShowDialog = showDialog;
    if (EaglenosCgmBridge.instance.isSupported) {
      await EaglenosCgmBridge.instance.startScan(
        deviceName: deviceName,
        deviceMac: deviceMac,
        bindDevice: bindDevice,
        showDialog: showDialog,
      );
      return;
    }
    await startScan();
  }

  //处理扫描结果
  Future<void> _scanEaglenosResult(BluetoothDeviceEntity? bluetoothDevice) async {
    //不是绑定的设备不处理
    if (mEaglenosCgmMac.isNotEmpty && mEaglenosCgmMac.toLowerCase() != (bluetoothDevice?.macAddress ?? '').toLowerCase()) {
      return;
    } else if(mEaglenosCgmMac.isEmpty && mEaglenosCgmName.toLowerCase() != (bluetoothDevice?.bluetoothName ?? '').toLowerCase()) {
      return;
    }

    Map<String, String> params = {};
    params['bluetoothName'] = bluetoothDevice?.bluetoothName ?? mEaglenosCgmName;
    params['macAddress'] = bluetoothDevice?.macAddress ?? mEaglenosCgmMac;
    //设备已连接或者正在连接,不需要继续连接
    await _refreshConnectingState(params);
    if(isEaglenosConnecting) {
      LogUtil().logE(tag: TAG, msg: 'onBleScan cgm isConnecting = $isEaglenosConnecting');
      return;
    }

    await _refreshConnectedState(params);
    if(isEaglenosConnected) {
      LogUtil().logE(tag: TAG, msg: 'onBleScan cgm isConnected = $isEaglenosConnected');
      return;
    }
    LogUtil().logE(
        tag: TAG, msg: 'onBleScan ${bluetoothDevice?.bluetoothName}(${bluetoothDevice?.macAddress}), cgm start auto connect');
    //连接蓝牙设备
    await connectCgmBle(params);
  }

  Future<void> connectCgmBle(Map<String,String> deviceMap) async {
    await _refreshConnectingState(deviceMap);
    if(isEaglenosConnecting) {
      LogUtil().logE(tag: TAG, msg: 'eaglenos cgm isConnecting=$isEaglenosConnecting');
      return;
    }

    await _refreshConnectedState(deviceMap);
    if(isEaglenosConnected) {
      LogUtil().logE(tag: TAG, msg: 'eaglenos cgm isConnected=$isEaglenosConnected');
      return;
    }

    mEaglenosCgmName = deviceMap['bluetoothName'] ?? '';
    mEaglenosCgmMac = deviceMap['macAddress'] ?? '';
    mCgmBluetoothDevice = null;

    if (EaglenosCgmBridge.instance.isSupported) {
      _startConnectEaglenosCGMTimer();
      print('$TAG: invoke => eaglenos bridge connect');
      await EaglenosCgmBridge.instance.connect(deviceMap);
      return;
    }

    //停止扫描
    await stopScan();
    _startConnectEaglenosCGMTimer();

    print('$TAG: invoke => ble_connect(eaglenos cgm)');
    _methodChannel.invokeMethod(bleConnect,deviceMap);
  }

  //启动发现服务定时器
  void _startCgmDiscoverTimer() {
    eaglenosDiscoverServerTimer ??= Timer.periodic(Duration(seconds: 20), (time) {
      _stopCgmDiscoverTimer();
      disconnectCgmBle(deviceMap: cgmDeviceParams);
    });
  }

  void _stopCgmDiscoverTimer() {
    eaglenosDiscoverServerTimer?.cancel();
    eaglenosDiscoverServerTimer = null;
  }

  //启用蓝牙通知
  Future<void> _startEnableCgmNotification(BluetoothServiceEntity? service) async {
    String descriptorUUID;
    String bluetoothName = mEaglenosCgmName;
    String macAddress = mEaglenosCgmMac;
    if(Platform.isAndroid) {
      descriptorUUID = EaglenosCgmBleUUID.DESCRIPTOR_UUID;
    } else {
      descriptorUUID = EaglenosCgmBleUUID.DESCRIPTOR_UUID_IOS;
    }

    Map<String, dynamic> params = {};
    params['bluetoothName'] = bluetoothName;
    params['macAddress'] = macAddress;
    params['serviceUUID'] = service?.serviceUUID;
    params['characteristicUUID'] = service?.characteristicUUID;
    params['descriptorUUID'] = descriptorUUID;
    params['property'] = 1;
    params['enable'] = true;
    enableNotification(params);
  }

  //断开连接
  Future<void> disconnectCgmBle({Map<String,String>? deviceMap}) async {
    if (EaglenosCgmBridge.instance.isSupported) {
      await EaglenosCgmBridge.instance.disconnect();
      isEaglenosConnected = false;
      isEaglenosConnecting = false;
      mCgmBluetoothDevice = null;
      cgmDeviceParams.clear();
      return;
    }
    CgmSlotCoordinator.instance.onDisconnected();
    if(deviceMap == null) {
      Map<String, String> params = {};
      params['bluetoothName'] =  mEaglenosCgmName;
      params['macAddress'] = mEaglenosCgmMac;
      print('$TAG: invoke => disconnectBle');
      _methodChannel.invokeMethod(bleDisconnect,params);
      isEaglenosConnected = false;
      isEaglenosConnecting = false;
      mCgmBluetoothDevice = null;
      cgmDeviceParams.clear();
    } else {
      print('$TAG: invoke => disconnectBle');
      _methodChannel.invokeMethod(bleDisconnect,deviceMap);
      isEaglenosConnected = false;
      isEaglenosConnecting = false;
      mCgmBluetoothDevice = null;
      cgmDeviceParams.clear();
    }
  }

  //释放蓝牙资源
  Future<void> releaseCgmBle(Map<String,String> deviceMap) async {
    if (EaglenosCgmBridge.instance.isSupported) {
      await EaglenosCgmBridge.instance.release(deviceMap);
      return;
    }
    CgmSlotCoordinator.instance.onDisconnected();
    if(connectDeviceMap.containsKey(deviceMap['macAddress'] ?? '')) {
      connectDeviceMap.remove(deviceMap['macAddress']);
    }
    if(connectDeviceMap.isEmpty) {
      isScanning = false;
    }
    isEaglenosConnected = false;
    isEaglenosConnecting = false;
    mCgmBluetoothDevice = null;
    String bluetoothName = deviceMap['bluetoothName'] ?? '';
    String macAddress = deviceMap['macAddress'] ?? '';
    if(bluetoothName.isNotEmpty && macAddress.isNotEmpty) {
      print('$TAG: invoke => releaseCgmBle $bluetoothName');
      _methodChannel.invokeMethod(releaseBleDevice,deviceMap);
    }
  }

  //清除CGM缓存数据
  void clearCgmCache() {
    mEaglenosCgmName = '';
    mEaglenosCgmMac = '';
    isCgmBind = false;
    isShowDialog = false;
  }

  //修正血糖值
  Future<String> correctEaglenosGlu(Map<String,dynamic> dataMap) async {
    print('$TAG: invoke =>  correctGluData');
    final result = await CgmSdkBridgeChannel.instance.correctGlucose(dataMap);
    return result?.toString() ?? '';
  }

  Future _startConnectEaglenosCGMTimer() async {
    //先停止之前的定时器
    _stopConnectEaglenosCGMTimer();
    _eaglenosConnectTimer = Timer.periodic(Duration(seconds: 45), (timer) async {
      _eaglenosConnectTimer?.cancel();
      _eaglenosConnectTimer = null;
      Map<String, String> deviceMap = {};
      deviceMap['bluetoothName'] =  mEaglenosCgmName;
      deviceMap['macAddress'] = mEaglenosCgmMac;
      await _refreshConnectingState(deviceMap);
      await _refreshConnectedState(deviceMap);
      if(isEaglenosConnected || isEaglenosConnecting) {
        _stopCgmDiscoverTimer();
        disconnectCgmBle();
      }
      mEaglenosCgmName = '';
      mEaglenosCgmMac = '';
      if(connectDeviceMap.isNotEmpty) {
        startScanCgm();
      }
    });
  }

  void _stopConnectEaglenosCGMTimer() {
    _eaglenosConnectTimer?.cancel();
    _eaglenosConnectTimer = null;
  }
}