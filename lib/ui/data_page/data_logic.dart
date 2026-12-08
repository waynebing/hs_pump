import 'dart:async';
import 'dart:io';

import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/channels/ble_channel.dart';
import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/channels/notification_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/eaglenos/eaglenos_cgm_operator.dart';
import 'package:ecare_health_flutter/entity/blue_data_entity.dart';
import 'package:ecare_health_flutter/entity/bluetooth_device_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/ui/bgm_glucose/bgm_glucose_page.dart';
import 'package:ecare_health_flutter/ui/biochemical/biochemical_page.dart';
import 'package:ecare_health_flutter/ui/glucose_measure/glucose_view.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/utouch_insulin_pump_logic.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/utouch_insulin_pump_view.dart';
import 'package:ecare_health_flutter/utils/ble_permission_manager.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_connection_coordinator.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:ecare_health_flutter/utils/permission_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import 'data_state.dart';

class DataLogic extends BaseGetxController {
  static const String TAG = 'DataLogic';
  final DataState state = DataState();

  bool _pendingEnableNotificationAfterSettings = false;

  late PageController pageController;
  late BuildContext context;
  void setContext(BuildContext context) {
    this.context = context;
  }

  void setPageViewScrollEnabled(bool enabled) {
    if (state.pageViewScrollEnabled == enabled) {
      return;
    }
    state.pageViewScrollEnabled = enabled;
    update();
  }

  Future<bool> _hasAndroidLibre2BleBinding() async {
    if (!Platform.isAndroid) return false;
    final String libre2BluetoothName = await LocalStorage.get(LocalStorageKey.LIBRE2_BLE_NAME) ?? '';
    final String libre2MacAddress = await LocalStorage.get(LocalStorageKey.LIBRE2_MAC_ADDRESS) ?? '';
    return libre2BluetoothName.isNotEmpty && libre2MacAddress.isNotEmpty;
  }

  @override
  void onInit() {
    super.onInit();
    pageController =
        PageController(initialPage: state.currentIndex, keepPage: false);
    EventBus().on(EventBusName.REFRESH_DATA_PAGE, _refreshPage);
    EventBus().on(EventBusName.BIND_SERVICE_DEVICE_CONNECT, _bindServiceDevice);
  }

  @override
  void onReady() {
    super.onReady();
    //检测是否绑定有胰岛素设备和生化分析仪设备
    _checkHasDevice();
    if(Platform.isAndroid) {
      Future.delayed(Duration(milliseconds: 500),() {
        requestNotificationPermission();
      });
    }
    //蓝牙开关的监听
    initBluetoothStateListener();
  }

  @override
  void onClose() {
    pageController.dispose();
    EventBus().off(EventBusName.REFRESH_DATA_PAGE, _refreshPage);
    EventBus().off(EventBusName.BIND_SERVICE_DEVICE_CONNECT, _bindServiceDevice);
    unInitBluetoothEventBus();
    _releaseBle();
    LocalStorage.save(LocalStorageKey.TIME_START_SCAN_DEVICE, '');
    super.onClose();
  }

  //刷新页面展示
  Future _refreshPage(arg) async {
    LogUtil().logE(tag: TAG, msg: 'bind or unbind insulin, refresh');
    //检测是否绑定有设备
    _checkHasDevice();
  }

  //绑定设备后去连接
  Future _bindServiceDevice(arg) async {
    LogUtil().logE(tag: TAG, msg: 'bind service device');
    Future.delayed(const Duration(milliseconds: 1000), () async {
      if (!await BluetoothPermissionManager().hasBoundBleDevice()) {
        LogUtil().logI(tag: TAG, msg: 'bind service device: no ble device');
        return;
      }
      _checkPermission();
    });
  }

  /// 设备绑定变化后，尽量保留当前子 Tab；若原 Tab 已移除则回到 CGM。
  int _resolveIndexAfterPagesChanged({
    required List<Widget> oldPages,
    required List<Widget> newPages,
    required int oldIndex,
  }) {
    if (newPages.isEmpty) {
      return 0;
    }
    if (oldIndex >= 0 && oldIndex < oldPages.length) {
      final Type previousType = oldPages[oldIndex].runtimeType;
      final int sameTypeIndex =
          newPages.indexWhere((page) => page.runtimeType == previousType);
      if (sameTypeIndex != -1) {
        return sameTypeIndex;
      }
    }
    final int cgmIndex =
        newPages.indexWhere((page) => page is GlucoseMeasurePage);
    return cgmIndex != -1 ? cgmIndex : 0;
  }

  //检测是否绑定有胰岛素设备和生化分析仪设备
  Future _checkHasDevice() async {
    final allPumpDevices = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_PUMP);
    state.mUtouchPumpDeviceList = [];
    for (final device in allPumpDevices.where(UtouchPumpHelper.isUtouchPump)) {
      // Tab：本地仍有绑定即保留（含配对失败 status=1、「我的」解绑 status=2、SN 占位 status=3）。
      // 「我的 / 我的设备」列表是否展示仍由 shouldShowInMineDeviceList 单独控制。
      if (device.status == '1' ||
          device.status == '2' ||
          device.status == '3') {
        state.mUtouchPumpDeviceList.add(device);
      }
    }
    state.mBloodLipidDeviceList = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_ANALYZER);

    bool hasBloodLipidDevices = state.mBloodLipidDeviceList.isNotEmpty;
    bool hasUtouchPumpDevices = state.mUtouchPumpDeviceList.isNotEmpty;

    // 更新tab显示状态
    state.hasTab = hasBloodLipidDevices || hasUtouchPumpDevices;
    // 构建页面顺序
    List<Widget> newPages = [];
    if (hasBloodLipidDevices) {
      newPages.add(BgmGlucosePage()); // BGM血糖
    }

    int glucoseMeasurePageIndex = state.pages.indexWhere((page) => page is GlucoseMeasurePage);
    if(glucoseMeasurePageIndex != -1) {
      newPages.add(state.pages[glucoseMeasurePageIndex]); // CGM血糖(默认显示)
    } else {
      newPages.add(GlucoseMeasurePage());
    }

    if (hasUtouchPumpDevices) {
      int utouchPageIndex = state.pages.indexWhere((page) => page is UtouchInsulinPumpPage);
      if (utouchPageIndex != -1) {
        newPages.add(state.pages[utouchPageIndex]);
      } else {
        newPages.add(const UtouchInsulinPumpPage());
      }
      registerUtouchInsulinPumpLogicIfNeeded();
      unawaited(Get.find<UtouchInsulinPumpLogic>().refreshLocalDisplay());
    }
    if (hasBloodLipidDevices) {
      newPages.add(BiochemicalPage()); // 血脂
    }

    // PageView 懒构建：须先于 state.pages 赋值注册，否则未滑到 CGM 页时 GlucoseMeasureLogic 可能未初始化
    registerGlucoseMeasureLogicIfNeeded();

    final List<Widget> oldPages = List<Widget>.from(state.pages);
    final int nextIndex = _resolveIndexAfterPagesChanged(
      oldPages: oldPages,
      newPages: newPages,
      oldIndex: state.currentIndex,
    );

    state.pages = newPages;
    state.currentIndex = nextIndex;
    if (pageController.hasClients && newPages.isNotEmpty) {
      final int safeIndex = nextIndex.clamp(0, newPages.length - 1);
      state.currentIndex = safeIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (pageController.hasClients) {
          pageController.jumpToPage(state.currentIndex);
        }
      });
    }
    if(hasBloodLipidDevices) {
      state.mBloodLipidDevice = state.mBloodLipidDeviceList[0];
      if(state.mBloodLipidDevice?.communicationMethod == 2 && state.mBloodLipidDevice?.status == '1') { //设备为蓝牙且未解绑
        unInitBluetoothEventBus();
        //设置蓝牙监听
        initBluetoothEventBus();
      }
    } else {
      state.mBloodLipidDevice = null;
    }

    if (hasUtouchPumpDevices && UtouchPumpChannel.instance.isNativeSupported) {
      Future.delayed(const Duration(milliseconds: 800), () {
        UtouchPumpConnectionCoordinator.instance.ensureConnectedIfBound();
      });
    }

    update();
  }

  void initBluetoothEventBus() {
    //蓝牙数据更新通知
    EventBus().on(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE, _deviceStateChange);
    EventBus().on(EventBusName.CHARACTERISTIC_CHANGED, _onCharacteristicChanged);
  }

  void unInitBluetoothEventBus() {
    EventBus().off(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE, _deviceStateChange);
    EventBus().off(EventBusName.CHARACTERISTIC_CHANGED, _onCharacteristicChanged);
  }

  //蓝牙连接状态发生变化
  Future<void> _deviceStateChange(device) async {
    BluetoothDeviceEntity? bluetoothDevice = device;
    if (bluetoothDevice?.state == 0) {
      //蓝牙断开, 重新扫描蓝牙设备
      Future.delayed(Duration(seconds: 3), () {
        startScanAndConnect();
      });
    }
  }

  //蓝牙设备数据更新通知
  Future<void> _onCharacteristicChanged(data) async {
    BleDataEntity bleData = data;
    if(bleData.type == 1) { // 血糖测量结果 或 血糖质控结果
      jumpToBGMGlucosePage(bleData);
    } else if(bleData.type == 2) { // 血脂测量结果或 血脂质控结果
      jumpToBiochemicalPage(bleData);
    } else if(bleData.type == 3) { // 尿酸测量结果 或 尿酸质控结果
      jumpToBiochemicalPage(bleData);
    } else if(bleData.type == 4) { // 血酮测量结果
      jumpToBiochemicalPage(bleData);
    }
  }

  //跳转到血脂界面
  Future<void> jumpToBiochemicalPage(BleDataEntity bleData) async {
    if(!(bleData.isQC ?? false)) {
      int biochemicalPageIndex = state.pages.indexWhere((page) => page is BiochemicalPage);
      //当前不是血脂页面, 跳转到血脂界面
      if (biochemicalPageIndex != -1 && state.currentIndex != biochemicalPageIndex) {
        state.currentIndex = biochemicalPageIndex;
        if (pageController.hasClients) {
          pageController.jumpToPage(biochemicalPageIndex);
        }
      }
      if(state.needTempBleData) {
        state.bleDataMap[bleData.measureTime ?? ''] = bleData;
      }
      Future.delayed(Duration(milliseconds: 500),(){
        EventBus().emit(EventBusName.REFRESH_BLOOD_LIPID,bleData);
      });
    }
  }

  //跳转到血糖界面
  Future<void> jumpToBGMGlucosePage(BleDataEntity bleData) async {
    if (!(bleData.isQC ?? false)) {
      int bgmPageIndex = state.pages.indexWhere((page) => page is BgmGlucosePage);
      //当前不是BGM血糖页面, 跳转到BGM血糖界面
      if (bgmPageIndex != -1 && state.currentIndex != bgmPageIndex) {
        state.currentIndex = bgmPageIndex;
        if (pageController.hasClients) {
          pageController.jumpToPage(bgmPageIndex);
        }
      }
      Future.delayed(Duration(milliseconds: 500),(){
        EventBus().emit(EventBusName.REFRESH_BGM_GLUCOSE,bleData);
      });
    }
  }

  Future<void> _checkPermission() async {
    if (Platform.isAndroid) {
      if (await BluetoothPermissionManager().ensureAndroidBleReady(
        locationServiceContext: context.mounted ? context : null,
      )) {
        startScanAndConnect();
      }
      return;
    }
    LogUtil().logE(tag: TAG, msg: 'ios startScan _checkPermission');
    startScanAndConnect();
  }

  Future<void> startScanAndConnect() async {
    String libre2BluetoothName = await LocalStorage.get(LocalStorageKey.LIBRE2_BLE_NAME) ?? '';
    String libre2MacAddress = await LocalStorage.get(LocalStorageKey.LIBRE2_MAC_ADDRESS) ?? '';
    String eaglenosBluetoothName = await LocalStorage.get(LocalStorageKey.EAGLENOS_BLE_NAME) ?? '';
    String eaglenosAddress = await LocalStorage.get(LocalStorageKey.EAGLENOS_MAC_ADDRESS) ?? '';

    if(eaglenosBluetoothName.isNotEmpty && eaglenosAddress.isNotEmpty) {
      BleChannel().startScanCgm(deviceName: eaglenosBluetoothName, deviceMac: eaglenosAddress);
    }

    if(state.mBloodLipidDevice?.communicationMethod == 2 && state.mBloodLipidDevice?.status == '1') {
      BleChannel().startScanAnalyzer(deviceName: state.mBloodLipidDevice?.deviceName, deviceMac: state.mBloodLipidDevice?.deviceMac);
    }

    if (Platform.isAndroid && libre2BluetoothName.isNotEmpty && libre2MacAddress.isNotEmpty) {
      Map<String, String> deviceMap = {};
      deviceMap['bluetoothName'] = libre2BluetoothName;
      deviceMap['macAddress'] = libre2MacAddress;
      BleChannel().connectBle(deviceMap, isLibre2Device: true);
    }

    if (UtouchPumpChannel.instance.isNativeSupported) {
      UtouchPumpConnectionCoordinator.instance.ensureConnectedIfBound();
    }
  }

  //获取手机已连接的设备
  Future<void> getConnectedDevice(String eaglenosBluetoothName, String eaglenosAddress) async {
    if(state.mBloodLipidDevice?.communicationMethod == 2 && state.mBloodLipidDevice?.status == '1') {
      Future.delayed(Duration(seconds: 3),(){ //iOS蓝牙初始化中,延迟3秒后获取设备
        BleChannel().getConnectedDevice(state.mBloodLipidDevice?.deviceName ?? '', state.mBloodLipidDevice?.deviceMac ?? '');
      });
    }

    if(eaglenosBluetoothName.isNotEmpty && eaglenosAddress.isNotEmpty) {
      Future.delayed(Duration(seconds: 3),(){ //iOS蓝牙初始化中,延迟3秒后获取设备
        BleChannel().getConnectedDevice(eaglenosBluetoothName, eaglenosAddress);
      });
    }
  }

  void _releaseBle() async {
    if(state.mBloodLipidDevice != null) {
      BleChannel().stopScan();
      Map<String, String> params = {};
      params['bluetoothName'] = state.mBloodLipidDevice?.deviceName ?? '';
      params['macAddress'] = state.mBloodLipidDevice?.deviceMac ?? '';
      BleChannel().disconnectBle(params);
      BleChannel().clearAnalyzerCache();
      BleChannel().releaseBle(params);
      state.mBloodLipidDevice = null;
    }

    if (Platform.isAndroid) {
      final String bluetoothName = await LocalStorage.get(LocalStorageKey.LIBRE2_BLE_NAME) ?? '';
      final String macAddress = await LocalStorage.get(LocalStorageKey.LIBRE2_MAC_ADDRESS) ?? '';
      if (bluetoothName.isNotEmpty && macAddress.isNotEmpty) {
        final Map<String, String> deviceMap = {
          'bluetoothName': bluetoothName,
          'macAddress': macAddress,
        };
        BleChannel().releaseLibre2Ble(deviceMap);
      }
    }

    final String mCGMName = await LocalStorage.get(LocalStorageKey.EAGLENOS_BLE_NAME) ?? '';
    final String mCGMAddress = await LocalStorage.get(LocalStorageKey.EAGLENOS_MAC_ADDRESS) ?? '';
    if (mCGMName.isNotEmpty && mCGMAddress.isNotEmpty) {
      BleChannel().stopScan();
      final Map<String, String> eaglenosDeviceMap = {
        'bluetoothName': mCGMName,
        'macAddress': mCGMAddress,
      };
      BleChannel().disconnectCgmBle(deviceMap: eaglenosDeviceMap);
      BleChannel().clearCgmCache();
      BleChannel().releaseCgmBle(eaglenosDeviceMap);
    }
  }

  Future<void> requestNotificationPermission() async {
    String eaglenosBluetoothName = await LocalStorage.get(LocalStorageKey.EAGLENOS_BLE_NAME) ?? '';
    String eaglenosAddress = await LocalStorage.get(LocalStorageKey.EAGLENOS_MAC_ADDRESS) ?? '';
    final bool hasAndroidLibre2Ble = await _hasAndroidLibre2BleBinding();
    if((eaglenosBluetoothName.isNotEmpty && eaglenosAddress.isNotEmpty) ||
        hasAndroidLibre2Ble) {
      final result = await PermissionUtils.requestNotificationPermissions();
      if (result == PermissionRequestResult.cancelled) {
        return;
      }
      if (result == PermissionRequestResult.denied) {
        _pendingEnableNotificationAfterSettings = true;
        await PermissionUtils.promptSettingsIfDenied(
          result: result,
          settingsKey: 'notification',
          title: '通知权限',
          content: '为了更好地为您提供服务，需要您打开允许通知开关',
        );
        return;
      }
      NotificationChannel().enableNotification();
    }
  }

  void initBluetoothStateListener() {
    FlutterBluePlus.adapterState.listen((onData) async{
      if (Platform.isIOS) {
        if (!await BluetoothPermissionManager().hasBoundBleDevice()) {
          return;
        }
        if (BluetoothAdapterState.on == onData) {
          Future.delayed(const Duration(seconds: 3), () {
            _checkPermission();
          });
        } else if (BluetoothAdapterState.off == onData) {
          ToastUtil.showToast('请打开蓝牙');
        }
        return;
      }
      if (!Platform.isAndroid) {
        return;
      }
      if (!await BluetoothPermissionManager().hasBoundBleDevice()) {
        LogUtil().logE(tag: TAG, msg: 'flutterBluePlus change, no ble device bind');
        return;
      }

      if(BluetoothAdapterState.on == onData) {
        Future.delayed(const Duration(seconds: 3),(){
          _checkPermission();
        });
      } else if(BluetoothAdapterState.off == onData) {
        ToastUtil.showToast('请打开蓝牙');
        final libre2BluetoothName = await LocalStorage.get(LocalStorageKey.LIBRE2_BLE_NAME) ?? '';
        final libre2MacAddress = await LocalStorage.get(LocalStorageKey.LIBRE2_MAC_ADDRESS) ?? '';
        final eaglenosBluetoothName = await LocalStorage.get(LocalStorageKey.EAGLENOS_BLE_NAME) ?? '';
        final eaglenosAddress = await LocalStorage.get(LocalStorageKey.EAGLENOS_MAC_ADDRESS) ?? '';
        final analyzerBluetoothName = state.mBloodLipidDevice?.deviceName ?? '';
        final analyzerAddress = state.mBloodLipidDevice?.deviceMac ?? '';

        if(Platform.isAndroid && libre2BluetoothName.isNotEmpty && libre2MacAddress.isNotEmpty) {
            Map<String, String> deviceMap = {};
            deviceMap['bluetoothName'] = libre2BluetoothName;
            deviceMap['macAddress'] = libre2MacAddress;
            BleChannel().stopConnectLibre2Timer();
            BleChannel().releaseLibre2Ble(deviceMap);
          }

          if(eaglenosBluetoothName.isNotEmpty && eaglenosAddress.isNotEmpty) {
            Map<String, String> params = {};
            params['bluetoothName'] = eaglenosBluetoothName;
            params['macAddress'] = eaglenosAddress;
            BleChannel().releaseCgmBle(params);
            EaglenosCgmOperator.instance.readHistoricalGlucoseFinish([]);
          }

          if(analyzerBluetoothName.isNotEmpty && analyzerAddress.isNotEmpty) {
            Map<String, String> params = {};
            params['bluetoothName'] = analyzerBluetoothName;
            params['macAddress'] = analyzerAddress;
            BleChannel().releaseBle(params);
          }
          EventBus().emit(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE_OFF);
      }
    });
  }

  Future screenResumed() async{
    String lastStartTime = await LocalStorage.get(LocalStorageKey.TIME_START_SCAN_DEVICE) ?? '';
    int lastFrom = MyDateUtil.getSecondsFromCurrent(lastStartTime);
    LogUtil().logE(tag: TAG, msg: 'screenResumed, time since last scan：$lastFrom seconds');
    if(lastStartTime.isEmpty || lastFrom == -1 || lastFrom >= 30) {
      startScanAndConnect();
      LocalStorage.save(LocalStorageKey.TIME_START_SCAN_DEVICE, MyDateUtil.formatyDateMdHmss(DateTime.now()));
    }

    if (state.mUtouchPumpDeviceList.isNotEmpty &&
        Get.isRegistered<UtouchInsulinPumpLogic>()) {
      unawaited(Get.find<UtouchInsulinPumpLogic>().refreshLocalDisplay());
    }

    // 从系统设置返回后：如果用户已开启通知权限，则自动启用前台通知服务
    if (_pendingEnableNotificationAfterSettings) {
      final status = await Permission.notification.status;
      if (status.isGranted) {
        _pendingEnableNotificationAfterSettings = false;
        NotificationChannel().enableNotification();
      }
    }
  }
}
