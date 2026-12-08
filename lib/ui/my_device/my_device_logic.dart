import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/channels/ble_channel.dart';
import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/common_widget/bind_eaglenos_cgm_dialog.dart';
import 'package:ecare_health_flutter/common_widget/loading_dialog.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/eaglenos/cgm/algorithm_struct.dart';
import 'package:ecare_health_flutter/eaglenos/cgm/api_algorithm_data.dart';
import 'package:ecare_health_flutter/eaglenos/cgm/cgm_api_helper.dart';
import 'package:ecare_health_flutter/eaglenos/cgm/device_status.dart';
import 'package:ecare_health_flutter/eaglenos/eaglenos_cgm_operator.dart';
import 'package:ecare_health_flutter/entity/bind_analyzer_entity.dart';
import 'package:ecare_health_flutter/entity/bind_pump_entity.dart';
import 'package:ecare_health_flutter/entity/bluetooth_device_entity.dart';
import 'package:ecare_health_flutter/entity/cgm_algorithm_data_entity.dart';
import 'package:ecare_health_flutter/entity/config_info_entity.dart';
import 'package:ecare_health_flutter/entity/device_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/ui/bgm_glucose/bgm_glucose_logic.dart';
import 'package:ecare_health_flutter/ui/biochemical/biochemical_logic.dart';
import 'package:ecare_health_flutter/utils/ble_permission_manager.dart';
import 'package:ecare_health_flutter/utils/permission_utils.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';
import 'package:ecare_health_flutter/pump/common/storage/pump_bind_time_helper.dart';
import 'package:ecare_health_flutter/pump/utouch/storage/utouch_pump_local_storage.dart';
import 'package:ecare_health_flutter/pump/utouch/utouch_pump_service.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_connection_coordinator.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_sn_local_bind.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_sn_bind_coordinator.dart';
import 'package:wheel_picker/wheel_picker.dart';
import 'package:drift/drift.dart' as drift;

import 'my_device_state.dart';

class MyDeviceLogic extends BaseGetxController {
  static const String TAG = 'MyDeviceLogic';
  final MyDeviceState state = MyDeviceState();
  var refreshController = RefreshController();
  late BuildContext context;

  void setContext(BuildContext context) {
    this.context = context;
  }

  String tempDeviceName = '';
  //蓝牙连接超时倒计时
  Timer? _timer;
  //绑定完成弹窗倒计时
  Timer? _dialogTimer;
  int countDownTime = 10;

  @override
  void onInit() {
    super.onInit();
    initEventBus();
  }

  @override
  void onClose() {
    BleChannel().isCgmBind = false;
    BleChannel().isShowDialog = false;
    unInitEventBus();
    unInitEaglenosEventBus();
    refreshController.dispose();
    stopTimer();
    stopEaglenosTimer();
    for (var controller in state.mWheelControllerList) {
      controller.dispose();
    }
    super.onClose();
  }

  Future<void> _disconnectBle(String deviceName, String deviceMac) async {
    Map<String,String> params = {};
    params['bluetoothName'] = deviceName;
    params['macAddress'] = deviceMac;
    await BleChannel().disconnectBle(params);
  }

  void initEventBus() {
    EventBus().on(EventBusName.SCAN_RESULT, _scanResult);
    //蓝牙设备连接状态通知
    EventBus().on(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE, _deviceStateChange);
    EventBus().on(EventBusName.REFRESH_MY_DEVICE, _refreshBindDevice);
  }

  void unInitEventBus() {
    EventBus().off(EventBusName.SCAN_RESULT, _scanResult);
    EventBus().off(EventBusName.BLUETOOTH_DEVICE_STATE_CHANGE, _deviceStateChange);
    EventBus().off(EventBusName.REFRESH_MY_DEVICE, _refreshBindDevice);
  }

  Future<void> _refreshBindDevice(arg) async {
    await _getBindDevice();
  }

  //绑定晶捷CGM设备的监听
  void initEaglenosEventBus() {
    EventBus().on(EventBusName.EAGLENOS_SCAN_RESULT, _eaglenosScanResult);
    EventBus().on(EventBusName.EAGLENOS_CGM_DEVICE_STATE_CHANGE_BIND, _cgmDeviceStateChange);
    EventBus().on(EventBusName.BIND_CGM_DEVICE_STATUS_RESULT, _eaglenosDeviceStatusResult);
    EventBus().on(EventBusName.BIND_CGM_START_TIME_RESULT, _eaglenosStartTimeResult);
    EventBus().on(EventBusName.BIND_CGM_RUN_TIME_RESULT, _eaglenosCGMGetRunTime);
    EventBus().on(EventBusName.CGM_WRITE_ALGORITHM_RESULT, _eaglenosAlgorithmResult);
    EventBus().on(EventBusName.HANDLE_COMMAND_ERROR, _handleCommandError);
    EventBus().on(EventBusName.CGM_READ_ALGORITHM_RESULT, _eaglenosReadAlgorithmResult);
  }

  void unInitEaglenosEventBus() {
    EventBus().off(EventBusName.EAGLENOS_SCAN_RESULT, _eaglenosScanResult);
    EventBus().off(EventBusName.EAGLENOS_CGM_DEVICE_STATE_CHANGE_BIND, _cgmDeviceStateChange);
    EventBus().off(EventBusName.BIND_CGM_DEVICE_STATUS_RESULT, _eaglenosDeviceStatusResult);
    EventBus().off(EventBusName.BIND_CGM_START_TIME_RESULT, _eaglenosStartTimeResult);
    EventBus().off(EventBusName.BIND_CGM_RUN_TIME_RESULT, _eaglenosCGMGetRunTime);
    EventBus().off(EventBusName.CGM_WRITE_ALGORITHM_RESULT, _eaglenosAlgorithmResult);
    EventBus().off(EventBusName.HANDLE_COMMAND_ERROR, _handleCommandError);
    EventBus().off(EventBusName.CGM_READ_ALGORITHM_RESULT, _eaglenosReadAlgorithmResult);
  }

  @override
  void onReady() async {
    super.onReady();
    //获取配置的设备列表
    _getDeviceLocal();
    //获取绑定的设备列表
    _getBindDevice();
    FlutterBluePlus.adapterState.listen((onData){
      if(BluetoothAdapterState.off == onData) {
        if(state.showBleConnectDialog && !state.isBindBloodLipid) {
          ToastUtil.showToast('请打开蓝牙');
          if (context.mounted) {
            Navigator.of(context).pop();
          }
        } else if(state.showBindEaglenosDialog && !state.bindCgmSuccess) {
          ToastUtil.showToast('请打开蓝牙');
          if (context.mounted) {
            Navigator.of(context).pop();
          }
        }
      }
    });
  }

  //初始化选中的胰岛素泵下标（默认联影 uAP_550s）
  int _getInitialIndex(List<DeviceCategoryDeviceList> categoryDeviceList) {
    for(int i = 0; i < categoryDeviceList.length; i++) {
      if(categoryDeviceList[i].equipmentType == EquipmentType.EQUIPMENT_UTOUCH_550S) {
        return i;
      }
    }
    return (categoryDeviceList.length / 2).ceil() - 1;
  }

  //获取配置的设备列表
  Future _getDeviceLocal() async {
    //数据库中查询设备列表
    List<DeviceData> deviceDataList = await DBUtil().getDeviceList();
    state.mDeviceList.clear();
    if (deviceDataList.isNotEmpty) {
      //将数据库中的设备分类
      Map<String, DeviceEntity> deviceMap = {};
      List<String> categoryTypeList = [];
      for (var device in deviceDataList) {
        if (device.categoryType == DeviceCategoryType.DEVICE_PUMP &&
            device.equipmentType != EquipmentType.EQUIPMENT_UTOUCH_550S) {
          continue;
        }
        if (!deviceMap.containsKey(device.categoryType)) {
          categoryTypeList.add(device.categoryType);
          DeviceEntity deviceEntity = DeviceEntity();
          deviceEntity.categoryType = device.categoryType;
          deviceEntity.categoryName = device.categoryName;
          deviceEntity.categoryDeviceList = [];
          deviceMap[device.categoryType] = deviceEntity;
        }
        DeviceCategoryDeviceList categoryDevice = DeviceCategoryDeviceList();
        categoryDevice.equipmentName = UtouchPumpHelper.catalogEquipmentName(
          device.equipmentType,
          device.equipmentName,
        );
        categoryDevice.manufacturer = device.manufacturer;
        categoryDevice.equipmentType = device.equipmentType;
        categoryDevice.communicationMethod =
            int.parse(device.communicationMethod);
        deviceMap[device.categoryType]!.categoryDeviceList!.add(categoryDevice);
      }
      // 旧迈世通型号被过滤后目录可能无泵：兜底写入联影项，保证「胰岛素泵」选项可见
      await _ensureUtouchPumpCategory(deviceMap, categoryTypeList);
      for (var type in categoryTypeList) {
        state.mDeviceList.add(deviceMap[type] ?? DeviceEntity());
      }
      state.mWheelControllerList.clear();
      for (var device in state.mDeviceList) {
        //创建滚动WheelView控制器
        int itemCount = device.categoryDeviceList?.length ?? 0;
        //胰岛素泵默认选中联影蓝牙泵; 其他设备默认选中列表中间的一项
        WheelPickerController controller = WheelPickerController(
            itemCount: itemCount,
            initialIndex: device.categoryType == DeviceCategoryType.DEVICE_PUMP ?
        _getInitialIndex(device.categoryDeviceList ?? []) : (itemCount / 2).ceil() - 1);

        if(device.categoryType == DeviceCategoryType.DEVICE_ANALYZER) {
          state.bloodLipidMethod = device.categoryDeviceList?[0].communicationMethod ?? 1;
        }
        state.mWheelControllerList.add(controller);
      }
      update();
    } else {
      //从服务器获取基本配置
      await _getConfig();
    }
  }

  /// 确保设备目录含联影胰岛素泵选项（配置未下发联影型号时兜底）。
  Future<void> _ensureUtouchPumpCategory(
    Map<String, DeviceEntity> deviceMap,
    List<String> categoryTypeList,
  ) async {
    if (deviceMap.containsKey(DeviceCategoryType.DEVICE_PUMP)) {
      return;
    }
    final fallback = UtouchPumpHelper.defaultCatalogDevice();
    categoryTypeList.add(DeviceCategoryType.DEVICE_PUMP);
    deviceMap[DeviceCategoryType.DEVICE_PUMP] = DeviceEntity()
      ..categoryType = fallback.categoryType
      ..categoryName = fallback.categoryName
      ..categoryDeviceList = [
        DeviceCategoryDeviceList()
          ..equipmentName = fallback.equipmentName
          ..manufacturer = fallback.manufacturer
          ..equipmentType = fallback.equipmentType
          ..communicationMethod =
              int.tryParse(fallback.communicationMethod) ?? 2,
      ];
    await DBUtil().insertDeviceList([fallback.toCompanion(false)]);
  }

  //从服务器获取基本配置
  Future _getConfig() async {
    _showProgress('正在获取数据...');
    PackageInfo packageInfo = await PackageInfo.fromPlatform();
    ResultBean ret = await HttpManager().post(CommonNetUrl.getConfig,params: {'appVersion':packageInfo.version});
    _dismissProgress();
    if(ret.isSuccess()) {
      ConfigInfoEntity configInfoEntity = JsonConvert.fromJsonAsT<ConfigInfoEntity>(ret.content) ?? ConfigInfoEntity();
      await LocalStorage.save(LocalStorageKey.REPORT_INTERVAL_KEY, '${configInfoEntity.cGMReportIntervalHours ?? 0}');
      List<DeviceCompanion> companionList = [];
      if(configInfoEntity.deviceList != null) {
        configInfoEntity.deviceList?.forEach((device){
          if (device.categoryType == DeviceCategoryType.DEVICE_PUMP) {
            // 胰岛素泵仅保留联影目录项（服务端若仍下发旧型号也替换为联影）
            companionList.add(
              UtouchPumpHelper.defaultCatalogDevice(
                categoryName: device.categoryName,
              ).toCompanion(false),
            );
            return;
          }
          List<DeviceCategoryDeviceList> categoryDeviceList = device.categoryDeviceList ?? [];
          if(categoryDeviceList.isNotEmpty) {
            for (var categoryDevice in categoryDeviceList) {
              DeviceData deviceData = DeviceData(
                  categoryType: device.categoryType ?? '',
                  categoryName: device.categoryName ?? '',
                  equipmentType: categoryDevice.equipmentType ?? '',
                  equipmentName: UtouchPumpHelper.catalogEquipmentName(
                    categoryDevice.equipmentType,
                    categoryDevice.equipmentName,
                  ),
                  manufacturer: categoryDevice.manufacturer ?? '',
                  communicationMethod:  '${categoryDevice.communicationMethod}');
              DeviceCompanion deviceCompanion = deviceData.toCompanion(false);
              companionList.add(deviceCompanion);
            }
          } else {
            DeviceData deviceData = DeviceData(
                categoryType: device.categoryType ?? '',
                categoryName: device.categoryName ?? '',
                equipmentType: '',
                equipmentName: '',
                manufacturer: '',
                communicationMethod: '0');
            DeviceCompanion deviceCompanion = deviceData.toCompanion(false);
            companionList.add(deviceCompanion);
          }
        });
      }
      if(companionList.isNotEmpty) {
        await DBUtil().clearDeviceList();
        await DBUtil().insertDeviceList(companionList);

        //更新列表
        List<DeviceData> deviceDataList = await DBUtil().getDeviceList();
        state.mDeviceList.clear();
        if (deviceDataList.isNotEmpty) {
          //将数据库中的设备分类
          Map<String, DeviceEntity> deviceMap = {};
          List<String> categoryTypeList = [];
          for (var device in deviceDataList) {
            if (device.categoryType == DeviceCategoryType.DEVICE_PUMP &&
                device.equipmentType != EquipmentType.EQUIPMENT_UTOUCH_550S) {
              continue;
            }
            if (!deviceMap.containsKey(device.categoryType)) {
              categoryTypeList.add(device.categoryType);
              DeviceEntity deviceEntity = DeviceEntity();
              deviceEntity.categoryType = device.categoryType;
              deviceEntity.categoryName = device.categoryName;
              deviceEntity.categoryDeviceList = [];
              deviceMap[device.categoryType] = deviceEntity;
            }
            DeviceCategoryDeviceList categoryDevice = DeviceCategoryDeviceList();
            categoryDevice.equipmentName = UtouchPumpHelper.catalogEquipmentName(
          device.equipmentType,
          device.equipmentName,
        );
            categoryDevice.manufacturer = device.manufacturer;
            categoryDevice.equipmentType = device.equipmentType;
            categoryDevice.communicationMethod =
                int.parse(device.communicationMethod);
            deviceMap[device.categoryType]!.categoryDeviceList!.add(categoryDevice);
          }
          await _ensureUtouchPumpCategory(deviceMap, categoryTypeList);
          for (var type in categoryTypeList) {
            state.mDeviceList.add(deviceMap[type] ?? DeviceEntity());
          }
          state.mWheelControllerList.clear();
          //创建滚动WheelView控制器
          for (var device in state.mDeviceList) {
            int itemCount = device.categoryDeviceList?.length ?? 0;
            //胰岛素泵默认选中联影蓝牙泵; 其他设备默认选中列表中间的一项
            WheelPickerController controller = WheelPickerController(
                itemCount: itemCount, initialIndex: device.categoryType == DeviceCategoryType.DEVICE_PUMP ?
            _getInitialIndex(device.categoryDeviceList ?? [])
                : (itemCount / 2).ceil() - 1);

            if(device.categoryType == DeviceCategoryType.DEVICE_ANALYZER) {
              state.bloodLipidMethod = device.categoryDeviceList?[0].communicationMethod ?? 1;
            }

            state.mWheelControllerList.add(controller);
          }
          update();
        } else {
          LogUtil().logE(tag: TAG, msg: 'DeviceList == null');
        }
      }
    }
  }

  _showProgress(String content){
    LoadingDialogUtil.instance.showLoading(content,true);
  }

  _dismissProgress(){
    LoadingDialogUtil.instance.hideLoading();
  }

  //获取已绑定的设备
  Future _getBindDevice() async {
    final allPump = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_PUMP);
    // 「我的设备」页的勾选与绑定状态以本地 bind_device 为准，不因配对失败隐藏规则过滤。
    // 配对失败仅影响「我的」页设备列表展示（见 mine_logic._refreshDeviceInfo）。
    // 仅保留联影蓝牙泵；历史非联影本地绑定不再展示。
    state.mBindUtouchPumpDeviceList = allPump.where(UtouchPumpHelper.isUtouchPump).toList();
    state.mBindBloodLipidList = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_ANALYZER);
    state.mBindCgmList = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_CGM);
    LogUtil().logE(tag: TAG, msg: '_getBindDevice utouch=${state.mBindUtouchPumpDeviceList.length}');
    if(state.mBindUtouchPumpDeviceList.isNotEmpty) {
      state.pumpSelect = true;
    } else {
      state.pumpSelect = false;
    }
    if(state.mBindBloodLipidList.isNotEmpty) {
      state.bloodLipidSelect = true;
    } else {
      state.bloodLipidSelect = false;
    }
    if(state.mBindCgmList.isNotEmpty) {
      state.cgmSelect = true;
    } else {
      state.cgmSelect = false;
    }
    update();
  }

  void _onBlePermissionSettingsDismissed() {
    state.cgmSelect = false;
    update();
  }

  //绑定联影蓝牙胰岛素泵
  Future<bool> prepareUtouchPumpBind() async {
    if (await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
      ToastUtil.showToast('请打开蓝牙');
      LogUtil().logE(tag: TAG, msg: 'prepareUtouchPumpBind: bluetooth off');
      return false;
    }
    if (Platform.isIOS) {
      LogUtil().logE(tag: TAG, msg: 'prepareUtouchPumpBind start (iOS)');
      if (await BluetoothPermissionManager().areAllPermissionsGranted()) {
        return true;
      }
      final result =
          await BluetoothPermissionManager().requestBluetoothPermissions();
      if (result == PermissionRequestResult.granted) {
        return true;
      }
      await PermissionUtils.promptSettingsIfDenied(
        result: result,
        settingsKey: 'ble_ios_pump',
        title: '蓝牙权限',
        content: '绑定胰岛素泵需要开启蓝牙权限',
      );
      return false;
    }
    if (!Platform.isAndroid) {
      return true;
    }
    LogUtil().logE(tag: TAG, msg: 'prepareUtouchPumpBind start');
    if (await BluetoothPermissionManager().ensureAndroidBleReady(
      locationServiceContext: context.mounted ? context : null,
    )) {
      LogUtil().logE(tag: TAG, msg: 'prepareUtouchPumpBind ready');
      return true;
    }
    if (!await BluetoothPermissionManager().isLocationServiceEnabled()) {
      ToastUtil.showToast('请开启手机定位服务后再绑定胰岛素泵');
      LogUtil().logE(tag: TAG, msg: 'prepareUtouchPumpBind: location service off');
    }
    return false;
  }

  /// 仅输入 SN 的本地占位绑定：出现泵 Tab，待泵页按 SN 搜连后再 HTTP。
  Future<bool> bindUtouchPumpBySnLocally(String rawSn) async {
    final sn = rawSn.trim();
    if (sn.isEmpty) {
      ToastUtil.showToast('请输入设备SN号');
      return false;
    }
    final ok = await UtouchPumpSnLocalBind.savePendingBySn(sn);
    if (!ok) {
      ToastUtil.showToast('设备绑定失败');
      return false;
    }
    state.pumpSelect = true;
    await _getBindDevice();
    EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
    EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
    // 与选择设备绑定成功一致：切到「我的」；关闭「我的设备」在弹窗关闭后由页面执行 Get.back。
    EventBus().emit(EventBusName.JUMP_TO_MINE_PAGE);
    ToastUtil.showToast('设备绑定成功');
    update();
    return true;
  }

  Future<bool> bindUtouchPumpDevice(String pumpSN, String pumpMac, int pairingCode) async {
    bool hasNetwork = await NetUtils.isNetWorkConnected();
    if (!hasNetwork) {
      ToastUtil.showToast(NetworkTips.NET_NOT_CONNECTED);
      if (UtouchPumpChannel.instance.isNativeSupported) {
        await UtouchPumpConnectionCoordinator.instance.releaseAfterUnbind();
      }
      return false;
    }
    HSPatientModelData? patient = await DBUtil().getSinglePatient();
    int patientId = patient?.patientId ?? -1;
    final bindTime = MyDateUtil.formatyDateMdHmss(DateTime.now());
    final storageSn = UtouchPumpHelper.resolveStorageSnFromParts(
      deviceSn: pumpSN,
      deviceMac: pumpMac,
    );
    if (storageSn.isNotEmpty) {
      await PumpBindTimeHelper.saveBindTimeOnNewBind(
        storageSn,
        bindTimeText: bindTime,
      );
    }
    List<BindPumpEntity> pumpList = [];
    BindPumpEntity bindPump = BindPumpEntity();
    bindPump.pumpSn = pumpSN;
    bindPump.bindTime = bindTime;
    bindPump.equipmentType = EquipmentType.EQUIPMENT_UTOUCH_550S;
    if (patientId != -1) {
      bindPump.patientId = patientId;
    }
    bindPump.operatType = 1;
    UtouchPumpHelper.fillBindPumpBleFields(
      bindPump,
      deviceMac: pumpMac,
      pairingCode: pairingCode,
    );
    pumpList.add(bindPump);
    EasyLoading.show();
    ResultBean ret =
        await HttpRequestManager().bindPumpDevice(pumpList);
    EasyLoading.dismiss();
    if (!ret.isSuccess()) {
      ToastUtil.showToast(ret.message ?? '设备绑定失败');
      LogUtil().logE(tag: TAG, msg: 'bind utouch pump failed: ${ret.message}');
      await UtouchPumpHelper.clearPairingCode(patientId);
      if (UtouchPumpChannel.instance.isNativeSupported) {
        await UtouchPumpConnectionCoordinator.instance.releaseAfterUnbind();
      }
      return false;
    }

    await DBUtil().deleteBindDevice('', DeviceCategoryType.DEVICE_PUMP);
    final companion = BindDeviceCompanion.insert(
      patientId: patientId,
      deviceSN: storageSn,
      categoryName: DeviceCategoryName.DEVICE_PUMP_NAME,
      categoryType: DeviceCategoryType.DEVICE_PUMP,
      equipmentName: UtouchPumpHelper.defaultEquipmentName,
      manufacturer: '联影',
      equipmentType: EquipmentType.EQUIPMENT_UTOUCH_550S,
      communicationMethod: 2,
      bindTime: bindTime,
      status: drift.Value('1'),
      deviceMac: drift.Value(pumpMac),
      needUpload: const drift.Value(false),
    );
    await DBUtil().insertBindDevice(companion);
    await UtouchPumpHelper.clearPairingBlocked(patientId);
    await UtouchPumpHelper.persistPairingCode(patientId, pairingCode);
    await UtouchPumpLocalStorage.clearForPump(storageSn);
    await DBUtil().deletePumpBasal(storageSn);
    await DBUtil().deletePumpBolus(storageSn);
    state.pumpSelect = true;
    await _getBindDevice();
    EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
    EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
    if (UtouchPumpChannel.instance.isNativeSupported) {
      UtouchPumpConnectionCoordinator.instance.resumeAutoReconnect();
      await UtouchPumpConnectionCoordinator.instance.ensureConnectedIfBound();
      await UtouchPumpService.instance.recoverDataSyncAfterBind(
        pumpSn: storageSn,
        pumpMac: pumpMac,
        pairingCode: pairingCode,
      );
    }
    //跳转到我的界面（关闭「我的设备」在绑定弹窗关闭后由页面执行 Get.back）
    EventBus().emit(EventBusName.JUMP_TO_MINE_PAGE);
    ToastUtil.showToast('设备绑定成功');
    update();
    return true;
  }

  Future unbindUtouchPumpDevice() async {
    // SN 占位尚未 HTTP 绑定：仅清本地，不调解绑接口。
    final bool pendingOnly = state.mBindUtouchPumpDeviceList.isNotEmpty &&
        state.mBindUtouchPumpDeviceList
            .every(UtouchPumpSnLocalBind.isPendingSnBind);
    if (pendingOnly) {
      await UtouchPumpSnBindCoordinator.instance.stop();
      await deleteUtouchPumpDevice();
      ToastUtil.showToast('设备解绑成功');
      return;
    }
    bool hasNetwork = await NetUtils.isNetWorkConnected();
    if (!hasNetwork) {
      ToastUtil.showToast(NetworkTips.NET_NOT_CONNECTED);
      return;
    }
    HSPatientModelData? patient = await DBUtil().getSinglePatient();
    int patientId = patient?.patientId ?? -1;
    for (var bindDevice in state.mBindUtouchPumpDeviceList) {
      List<BindPumpEntity> unBindDeviceList = [];
      BindPumpEntity unBindDevice = BindPumpEntity();
      unBindDevice.pumpSn = bindDevice.deviceSN;
      unBindDevice.bindTime = bindDevice.bindTime;
      unBindDevice.equipmentType = bindDevice.equipmentType;
      if (patientId != -1) {
        unBindDevice.patientId = patientId;
      }
      unBindDevice.operatType = 0;
      final pairingCode = await UtouchPumpHelper.readPairingCode(patientId);
      UtouchPumpHelper.fillBindPumpBleFields(
        unBindDevice,
        deviceMac: bindDevice.deviceMac ?? '',
        pairingCode: pairingCode,
      );
      unBindDeviceList.add(unBindDevice);
      ResultBean ret =
          await HttpRequestManager().bindPumpDevice(unBindDeviceList);
      if (!ret.isSuccess()) {
        ToastUtil.showToast(ret.message ?? '设备解绑失败');
        LogUtil().logE(tag: TAG, msg: 'unbind utouch pump failed: ${ret.message}');
        return;
      }
    }
    await _removeUtouchPumpFromMyDevice();
    await _getBindDevice();
    state.pumpSelect = false;
    EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
    EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
    ToastUtil.showToast('设备解绑成功');
    update();
  }

  Future deleteUtouchPumpDevice() async {
    await UtouchPumpSnBindCoordinator.instance.stop();
    await _removeUtouchPumpFromMyDevice();
    await _getBindDevice();
    state.pumpSelect = false;
    EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
    EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
  }

  /// 「我的设备」反选/解绑联影泵：删绑定、清本地泵库、断 BLE，数据页隐藏 Tab（对齐 CGM [deleteCGMDevice]）。
  /// 「我的」页删除走 [MineLogic.unBindDevice]，仅 status=2、保留 Tab 与 SQLite 泵历史。
  Future<void> _removeUtouchPumpFromMyDevice() async {
    final devices =
        List<BindDeviceData>.from(state.mBindUtouchPumpDeviceList);
    if (UtouchPumpChannel.instance.isNativeSupported) {
      await UtouchPumpConnectionCoordinator.instance.releaseAfterUnbind();
    }
    for (final bindDevice in devices) {
      final sn = UtouchPumpHelper.normalizedHardwarePumpSn(bindDevice.deviceSN);
      final deleteSn = sn.isNotEmpty ? sn : (bindDevice.deviceSN);
      if (sn.isNotEmpty) {
        await PumpBindTimeHelper.clearLocalPumpHistory(sn);
        await UtouchPumpLocalStorage.clearForPump(sn);
        await PumpBindTimeHelper.clearBindTimeMs(sn);
      }
      await UtouchPumpHelper.clearPairingCode(bindDevice.patientId);
      await UtouchPumpHelper.clearPairingBlocked(bindDevice.patientId);
      await DBUtil().deleteBindDevice(deleteSn, bindDevice.categoryType);
    }
  }

  //删除生化分析仪
  Future deleteBloodLipidDevice() async{
    Get.delete<BiochemicalLogic>(force: true);
    Get.delete<BgmGlucoseLogic>(force: true);
    for (var bindDevice in state.mBindBloodLipidList) {
      //删除该设备
      await DBUtil().deleteBindDevice('', bindDevice.categoryType);
      //重新获取绑定的设备,刷新界面
      await _getBindDevice();

      LogUtil().logE(tag: TAG, msg: 'delete blood lipid, refresh page');
      //通知我的设备界面刷新
      EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
      //通知数据界面刷新,隐藏BGM和血脂Tab
      EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
    }
  }

  //解绑血脂设备
  Future unBindBloodLipidDevice() async {
    bool hasNetwork = await NetUtils.isNetWorkConnected();

    for (var bindDevice in state.mBindBloodLipidList) {
      if(bindDevice.categoryType == DeviceCategoryType.DEVICE_ANALYZER) {
        //获取患者Id
        HSPatientModelData? patient = await DBUtil().getSinglePatient();
        int patientId = patient?.patientId ?? -1;

        if(bindDevice.communicationMethod == 1) { //解绑4G设备
          if(!hasNetwork) { //无网络连接,toast提示
            ToastUtil.showToast(NetworkTips.NET_NOT_CONNECTED);
            return;
          }
        } else if(bindDevice.communicationMethod == 2) {
          if(!hasNetwork) { //无网络连接, 直接保存到本地
            ToastUtil.showToast('设备解绑成功');
            Get.delete<BiochemicalLogic>(force: true);
            Get.delete<BgmGlucoseLogic>(force: true);
            if(BleChannel().connectDeviceMap.containsKey(bindDevice.deviceMac ?? '')) {
              BleChannel().connectDeviceMap.remove(bindDevice.deviceMac ?? '');
            }
            if(BleChannel().connectDeviceMap.isEmpty) {
              BleChannel().stopScan();
            }
            Map<String, String> params = {};
            params['bluetoothName'] = bindDevice.deviceName ?? '';
            params['macAddress'] = bindDevice.deviceMac ?? '';
            BleChannel().disconnectBle(params);
            BleChannel().clearAnalyzerCache();
            BleChannel().releaseBle(params);

            //解绑成功, 删除该设备
            await DBUtil().deleteBindDevice('', bindDevice.categoryType);
            //重新获取绑定的设备,刷新界面
            await _getBindDevice();
            LogUtil().logE(tag: TAG, msg: 'unbind blood lipid, refresh page');
            //通知我的设备界面刷新
            EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
            //通知数据界面刷新
            EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
            return;
          }
        }

        List<BindAnalyzerEntity> unBindDeviceList = [];
        BindAnalyzerEntity unBindDevice = BindAnalyzerEntity();
        unBindDevice.analyzerSn = bindDevice.deviceSN;
        unBindDevice.bindTime = bindDevice.bindTime;
        unBindDevice.equipmentType = bindDevice.equipmentType;
        if(patientId != -1) {
          unBindDevice.patientId = patientId;
        }
        unBindDevice.operatType = 0;//1:绑定 0：解绑
        if(bindDevice.communicationMethod == 2) {
          if(Platform.isAndroid) {
            unBindDevice.analyzerMac = bindDevice.deviceMac;
          } else if(Platform.isIOS) {
            unBindDevice.btUniqueCode = bindDevice.deviceMac;
          }
        }
        unBindDeviceList.add(unBindDevice);
        ResultBean ret = await HttpManager().post(CommonNetUrl.bindAnalyzer, params: unBindDeviceList);
        if (ret.isSuccess()) {
          ToastUtil.showToast('设备解绑成功');
          //释放蓝牙资源
          Get.delete<BiochemicalLogic>(force: true);
          Get.delete<BgmGlucoseLogic>(force: true);
          if(bindDevice.communicationMethod == 2) {
            if(BleChannel().connectDeviceMap.containsKey(bindDevice.deviceMac ?? '')) {
              BleChannel().connectDeviceMap.remove(bindDevice.deviceMac ?? '');
            }
            if(BleChannel().connectDeviceMap.isEmpty) {
              BleChannel().stopScan();
            }
            Map<String, String> params = {};
            params['bluetoothName'] = bindDevice.deviceName ?? '';
            params['macAddress'] = bindDevice.deviceMac ?? '';
            BleChannel().disconnectBle(params);
            BleChannel().clearAnalyzerCache();
            BleChannel().releaseBle(params);
          }

          //解绑成功, 删除该设备
          await DBUtil().deleteBindDevice('', bindDevice.categoryType);
          //重新获取绑定的设备,刷新界面
          await _getBindDevice();

          LogUtil().logE(tag: TAG, msg: 'unbind blood lipid, refresh page');
          //通知我的设备界面刷新
          EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
          //通知数据界面刷新
          EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
        } else {
          ToastUtil.showToast(ret.message ?? '设备解绑失败');
          LogUtil().logE(tag: TAG, msg: 'unbind blood lipid failed message = ${ret.message}');
        }
      }
    }
  }

  //删除CGM血糖设备
  Future deleteCGMDevice() async{
    for (var bindDevice in state.mBindCgmList) {
      //删除该设备
      await DBUtil().deleteBindDevice('', bindDevice.categoryType);
      //重新获取绑定的设备,刷新界面
      await _getBindDevice();
      //通知我的设备界面刷新
      EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
      LogUtil().logE(tag: TAG, msg: 'delete CGM, refresh page');
    }
  }

  //开始扫描蓝牙设备
  Future<void> startScanBle() async {
    if (Platform.isAndroid) {
      if (await BluetoothPermissionManager().ensureAndroidBleReady(
        locationServiceContext: context.mounted ? context : null,
        onDismissSettings: _onBlePermissionSettingsDismissed,
      )) {
        LogUtil().logE(tag: TAG, msg: 'startScanAnalyzer');
        await BleChannel().startScanAnalyzer();
      } else {
        _onBlePermissionSettingsDismissed();
      }
      return;
    }
    LogUtil().logE(tag: TAG, msg: 'startScanAnalyzer');
    await BleChannel().startScanAnalyzer();
  }

  //扫描蓝牙设备结果通知
  Future<void> _scanResult(device) async {
    BluetoothDeviceEntity? bluetoothDevice = device;
    if((bluetoothDevice?.bluetoothName ?? '').isEmpty) {
      return;
    }

    //设备已连接或者正在连接,不需要继续连接
    if(state.isConnected) {
      return;
    }

    await stopScan();
    //连接蓝牙设备
    LogUtil().logE(tag: TAG, msg: 'onBleScan ${bluetoothDevice?.bluetoothName}(${bluetoothDevice?.macAddress}), start auto connect');
    await connectBle(bluetoothDevice?.bluetoothName ?? '',bluetoothDevice?.macAddress ?? '');
  }

  Future<void> _eaglenosScanResult(device) async {
    BluetoothDeviceEntity? bluetoothDevice = device;
    if((bluetoothDevice?.bluetoothName ?? '').isEmpty) {
      return;
    }
    LogUtil().logE(tag: TAG, msg: '_eaglenosScanResult ${bluetoothDevice?.bluetoothName}(${bluetoothDevice?.macAddress})');

    bool scanDevice = false;
    if((bluetoothDevice?.bluetoothName ?? '').toLowerCase().startsWith((EaglenosCgmConstant.NAME_FILTER).toLowerCase())) {
      scanDevice = true;
    }

    if(scanDevice) {
      stopScanEaglenosTimer();
      //停止扫描
      await stopScan();
      state.cgmSelect = true;
      update();
      showCGMBindDialog();
    }
  }

  //Eaglenos CGM绑定弹窗
  Future<void> showCGMBindDialog() async {
    if(state.showBindEaglenosDialog) {
      LogUtil().logD(tag: TAG, msg: 'CGMBindDialog is show');
      return;
    }
    state.showBackButton.value = false;
    state.bindCGMContent.value = '';
    state.showBindEaglenosDialog = true;
    showDialog(
      barrierDismissible: false,
      context: context,
      builder: (buildContext) {
        return PopScope(
          canPop: false,
          child: BindEaglenosCGMDialog(
            title: 'CGM绑定',
            typeText: '',
            onOkTap: (String cgmSN) async {
              if(cgmSN.isNotEmpty) {
                checkPermission(cgmSN);
              }
            },
            onCancelTap: () {
              if(state.canShowCloseDialog) {
                _showCloseWarnDialog('提示','正在连接设备，是否取消连接?',onClose: () {
                  if (Get.isDialogOpen!) {
                    Get.back();
                  }
                  Navigator.pop(buildContext);
                });
              } else {
                Navigator.pop(buildContext);
              }
            },
            showBackButton: state.showBackButton,
            bindCGMContent: state.bindCGMContent,
            showErrorInfo: state.showErrorInfo,
            showSuccessInfo: state.showSuccessInfo,
          ),
        );
      },
    ).whenComplete(() {
      state.canShowCloseDialog = false;
      state.showBindEaglenosDialog = false;
      state.showErrorInfo.value = false;
      unInitEaglenosEventBus();
      stopEaglenosTimer();
      state.getConnCodeCancel?.cancel();
      if (!state.bindCgmSuccess) {
        if(BleChannel().isEaglenosConnected || BleChannel().isEaglenosConnecting) {
          BleChannel().disconnectCgmBle();
        }
        BleChannel().clearCgmCache();
        state.cgmSelect = false;
        update();
      }
      processBluetoothScan();
    });
  }

  //连接中点击关闭,弹窗提示
  Future<void> _showCloseWarnDialog(String title, String content, {Function? onClose}) async {
    Get.dialog(AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8.w),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_16,
          fontWeight: FontWeight.bold,
          color: COLOR_333333,
        ),
      ),
      content: Text(
        content,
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
                      onClose?.call();
                    },
                    child: Container(
                      height: 55.w,
                      alignment: Alignment.center,
                      child: Text(
                        '确认',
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
    ), barrierDismissible: false);
  }

  Future<void> processBluetoothScan() async {
    if(BleChannel().connectDeviceMap.isEmpty) {
      stopScan();
    } else {
      startScan();
    }
  }

  //结束扫描
  Future<void> stopScan() async {
    BleChannel().stopScan();
  }

  //开始扫描
  Future<void> startScan() async {
    BleChannel().startScanAnalyzer();
  }

  Future<void> connectBle(String bluetoothName, String macAddress) async {
    Map<String,String> params = {};
    params['bluetoothName'] = bluetoothName;
    params['macAddress'] = macAddress;
    BleChannel().connectBle(params);
  }

  //蓝牙连接状态发生变化
  Future<void> _deviceStateChange(device) async {
    BluetoothDeviceEntity? bluetoothDevice = device;
    LogUtil().logE(tag: TAG, msg: '${bluetoothDevice?.bluetoothName}, deviceState: ${bluetoothDevice?.state}');
    if(bluetoothDevice?.state == 2) { //蓝牙已连接
      String deviceName = bluetoothDevice?.bluetoothName ?? '';
      String deviceSn = deviceName.isNotEmpty? deviceName.substring(2) : '';
      String deviceMac = bluetoothDevice?.macAddress ?? '';

      //绑定生化分析仪
      bindAnalyzer(deviceName,deviceSn,deviceMac);
    }
  }

  //绑定生化分析仪
  Future<void> bindAnalyzer(String bluetoothName, String deviceSn,String deviceMac) async {
    DeviceEntity deviceEntity = state.mDeviceList[state.selectDeviceIndex];
    DeviceCategoryDeviceList category =
        state.mDeviceList[state.selectDeviceIndex].categoryDeviceList?[state.selectBloodLipidIndex] ??
            DeviceCategoryDeviceList();

    HSPatientModelData? patient = await DBUtil().getSinglePatient();
    int patientId = patient?.patientId ?? -1;
    BindAnalyzerEntity bindAnalyzerEntity = BindAnalyzerEntity();
    bindAnalyzerEntity.analyzerSn = deviceSn;
    bindAnalyzerEntity.bindTime = MyDateUtil.formatyDateMdHmss(DateTime.now());
    bindAnalyzerEntity.equipmentType = state.analyzerEquipmentType;
    if(patientId != -1) {
      bindAnalyzerEntity.patientId = patientId;
    }
    bindAnalyzerEntity.operatType = 1; //1:绑定 0：解绑
    if(deviceMac.isNotEmpty) {
      if(Platform.isAndroid) {
        bindAnalyzerEntity.analyzerMac = deviceMac;
      } else if(Platform.isIOS) {
        bindAnalyzerEntity.btUniqueCode = deviceMac;
      }
    }
    //网络是否正常
    bool hasNetwork = await NetUtils.isNetWorkConnected();
    if(category.communicationMethod == 1) { //绑定4G设备
      if(!hasNetwork) { //无网络连接,toast提示
        ToastUtil.showToast(NetworkTips.NET_NOT_CONNECTED);
        return;
      }
    } else if(category.communicationMethod == 2) {
      if(!hasNetwork) { //无网络连接, 直接保存到本地
        await saveDeviceLocal(bluetoothName,deviceSn,deviceMac,patientId,deviceEntity,category,bindAnalyzerEntity, true);
        return;
      }
    }

    EasyLoading.show();
    //获取患者Id
    List<BindAnalyzerEntity> analyzerList = [];
    analyzerList.add(bindAnalyzerEntity);
    ResultBean ret = await HttpManager().post(CommonNetUrl.bindAnalyzer, params: analyzerList);
    EasyLoading.dismiss();
    if(ret.isSuccess()) {
      //保存设备到本地数据库
      await saveDeviceLocal(bluetoothName,deviceSn,deviceMac,patientId,deviceEntity,category,bindAnalyzerEntity, false);
      if(category.communicationMethod == 1) { //4G生化分析仪绑定成功 ,跳转页面
        if (context.mounted) {
          Navigator.of(context).pop();
        }
        Get.back();
      }
    } else {
      _disconnectBle(bluetoothName, deviceMac);
      ToastUtil.showToast(ret.message ?? '设备绑定失败');
      LogUtil().logE(tag: TAG, msg: 'bind analyzer failed, communicationMethod = ${category.communicationMethod}, message = ${ret.message}');
      state.clickBloodLipidNextButton = false;
      state.clickBind4GButton = false;
      state.bloodLipidSelect = false;
      update();
    }
  }

  //连接蓝牙生化分析仪,保存到本地数据库
  Future<void> saveDeviceLocal(String bluetoothName, String deviceSn, String deviceMac,
  int patientId, DeviceEntity deviceEntity, DeviceCategoryDeviceList category,
      BindAnalyzerEntity bindAnalyzerEntity, bool needUpload) async {
    state.mDeviceName = bluetoothName;
    state.mDeviceSn = deviceSn;
    state.mDeviceMac = deviceMac;
    state.isConnected = true;
    state.isBindBloodLipid = true;
    update();
    startDialogTimer();

    await DBUtil().deleteBindDevice('', deviceEntity.categoryType ?? '');
    String? startTime = bindAnalyzerEntity.bindTime;
    BindDeviceCompanion companion = BindDeviceCompanion.insert(
        patientId: patientId,
        deviceSN: deviceSn,
        deviceName: drift.Value(bluetoothName),
        deviceMac: drift.Value(deviceMac),
        categoryName: deviceEntity.categoryName ?? '',
        categoryType: deviceEntity.categoryType ?? '',
        equipmentName: category.equipmentName ?? '',
        manufacturer: category.manufacturer ?? '',
        equipmentType: category.equipmentType ?? '',
        communicationMethod: category.communicationMethod ?? 0,
        bindTime: startTime ?? '',status: drift.Value('1'),unBindTime: drift.Value(''), needUpload: drift.Value(needUpload));
    //设备保存到本地数据库中
    await DBUtil().insertBindDevice(companion);
    //通知我的设备界面刷新
    EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
    LogUtil().logE(tag: TAG, msg: 'bind analyzer, refresh page');
    //通知数据界面刷新,显示胰岛素泵Tab
    EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
    //跳转到我的界面
    EventBus().emit(EventBusName.JUMP_TO_MINE_PAGE);
    ToastUtil.showToast('绑定设备成功');
  }

  //蓝牙连接超时倒计时
  Future startTimeOutTimer() async {
    //先停止之前的定时器
    stopTimer();
    _timer = Timer.periodic(Duration(seconds: 45), (timer) {
      BleChannel().clearAnalyzerCache();
      _timer?.cancel();
      _timer = null;
      ToastUtil.showToast('设备连接超时');
      processBluetoothScan();
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    });
  }

  void stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  //绑定成功后弹窗自动关闭倒计时
  Future startDialogTimer() async {
    //先停止之前的定时器
    stopDialogTimer();
    _dialogTimer = Timer.periodic(Duration(seconds: 1), (timer) {
      countDownTime--;
      state.bindBloodLipidCompleteText = '完成（${countDownTime}s）';
      update();
      // 计时器执行完成后释放资源
      if(countDownTime <= 0) {
        countDownTime = 0;
        _dialogTimer?.cancel();
        _dialogTimer = null;
        if (context.mounted) {
          Navigator.of(context).pop();
        }
        Get.back();
      }
    });
  }

  void stopDialogTimer() {
    countDownTime = 10;
    _dialogTimer?.cancel();
    _dialogTimer = null;
  }

  Timer? _eaglenosBleTimer;

  //蓝牙连接超时倒计时
  Future startEaglenosTimeOutTimer() async {
    //先停止之前的定时器
    stopEaglenosTimer();
    _eaglenosBleTimer = Timer.periodic(Duration(seconds: 60), (timer) {
      state.getConnCodeCancel?.cancel();
      _eaglenosBleTimer?.cancel();
      _eaglenosBleTimer = null;
      ToastUtil.showToast('设备连接超时');
      if(BleChannel().isEaglenosConnected || BleChannel().isEaglenosConnecting) {
        BleChannel().disconnectCgmBle();
      }
      BleChannel().mEaglenosCgmName = '';
      BleChannel().mEaglenosCgmMac = '';
      processBluetoothScan();
      state.showBackButton.value = true;
      state.canShowCloseDialog = false;
      state.bindCGMContent.value = '设备连接超时';
      state.showErrorInfo.value = true;
      state.showSuccessInfo.value = false;
      if (Get.isDialogOpen!) {
        Get.back();
      }
      update();
    });
  }

  void stopEaglenosTimer() {
    _eaglenosBleTimer?.cancel();
    _eaglenosBleTimer = null;
  }

  Future<void> checkPermission(String cgmSN) async {
    if (Platform.isAndroid) {
      if (await BluetoothPermissionManager().ensureAndroidBleReady(
        locationServiceContext: context.mounted ? context : null,
        onDismissSettings: _onBlePermissionSettingsDismissed,
      )) {
        LogUtil().logE(tag: TAG, msg: 'ble_checkPermission');
        requestSensorConnCode(cgmSN);
      } else {
        _onBlePermissionSettingsDismissed();
      }
      return;
    }
    requestSensorConnCode(cgmSN);
  }

  Future<void> requestSensorConnCode(String cgmSN) async {
    if(!await NetUtils.isNetWorkConnected()) {
      ToastUtil.showToast('网络未连接, 请检测您的网络');
      state.showBackButton.value = true;
      update();
      return;
    }
    state.canShowCloseDialog = true;
    state.bindCGMContent.value = '正在连接设备，请稍等...';
    state.getConnCodeCancel = CancelToken();
    ResultBean ret = await HttpManager().post(CommonNetUrl.cgmConnCode, params: {'cgmSn':cgmSN}, cancelToken: state.getConnCodeCancel);
    if(ret.isSuccess()) {
      state.cgmAlgorithmData = JsonConvert.fromJsonAsT<CgmAlgorithmDataEntity>(ret.content);
      if((state.cgmAlgorithmData?.connCode ?? '').isNotEmpty) {
        state.cgmDeviceName = 'Eaglenos CGM ${state.cgmAlgorithmData?.connCode}';
        state.cgmSN = state.cgmAlgorithmData?.cgmSn ?? '';
        EaglenosCgmOperator.instance.setCgmAlgorithm(state.cgmAlgorithmData, double.parse(state.cgmAlgorithmData?.k2 ?? '1.0'),state.cgmAlgorithmData?.addition ?? '');
        startEaglenosTimeOutTimer();
        state.reConnectCount = 0;
        BleChannel().startScanCgm(deviceName: state.cgmDeviceName, deviceMac: '', bindDevice: true);
      } else {
        if (Get.isDialogOpen!) {
          Get.back();
        }
        ToastUtil.showToast('无法获取设备信息, 请检查后重试');
        state.showBackButton.value = true;
        state.canShowCloseDialog = false;
        state.bindCGMContent.value = '无法获取设备信息, 请检查后重试';
        state.showErrorInfo.value = true;
        state.showSuccessInfo.value = false;
        update();
      }
    } else {
      if (Get.isDialogOpen!) {
        Get.back();
      }
      ToastUtil.showToast('无法获取设备信息, 请检查后重试');
      state.showBackButton.value = true;
      state.canShowCloseDialog = false;
      state.bindCGMContent.value = '无法获取设备信息, 请检查后重试';
      state.showErrorInfo.value = true;
      state.showSuccessInfo.value = false;
      update();
    }
  }

  //蓝牙连接状态发生变化
  Future<void> _cgmDeviceStateChange(device) async {
    state.bluetoothDevice = device;
    LogUtil().logE(tag: TAG, msg: '${state.bluetoothDevice?.bluetoothName}, deviceState: ${state.bluetoothDevice?.state}');
    if(state.bluetoothDevice?.state == 2) { //蓝牙已连接
      EaglenosCgmOperator.instance.getDeviceStatus(state.bluetoothDevice?.bluetoothName ?? '',
          state.bluetoothDevice?.macAddress ?? '');
    } else {
      //绑定时断开连接, 重连一次
      if(state.showBindEaglenosDialog) {
        if(state.reConnectCount < 1) {
          state.reConnectCount++;
          startEaglenosTimeOutTimer();
          Future.delayed(Duration(milliseconds: 1000), () {
            BleChannel().startScanCgm(deviceName: state.cgmDeviceName, deviceMac: '', bindDevice: true);
          });
        }
      }
    }
  }

  Future<void> _eaglenosCGMGetRunTime(time) async {
    print('$TAG: _eaglenosCGMGetRunTime');
    EaglenosCgmOperator.instance.getStartTime(state.bluetoothDevice?.bluetoothName ?? '',
        state.bluetoothDevice?.macAddress ?? '');
  }

  Future<void> _handleCommandError(commandCode) async {
    print('$TAG: _handleCommandError');
    if(commandCode == EaglenosCgmOperator.CMD_GET_RUNTIME) {
      EaglenosCgmOperator.instance.getRunTime(state.bluetoothDevice?.bluetoothName ?? '',
          state.bluetoothDevice?.macAddress ?? '');
    } else if(commandCode == EaglenosCgmOperator.CMD_GET_START_TIME) {
      EaglenosCgmOperator.instance.getStartTime(state.bluetoothDevice?.bluetoothName ?? '',
          state.bluetoothDevice?.macAddress ?? '');
    } else if(commandCode == EaglenosCgmOperator.CMD_GET_DEVICE_STATUS) {
      EaglenosCgmOperator.instance.getDeviceStatus(state.bluetoothDevice?.bluetoothName ?? '',
          state.bluetoothDevice?.macAddress ?? '');
    }
  }

  //获取设备状态
  Future<void> _eaglenosDeviceStatusResult(result) async{
    print('$TAG: _eaglenosDeviceStatus =   $result');
    DeviceStatus deviceStatus = result;
    if(deviceStatus.resetSource == 1 || deviceStatus.resetSource == 2
        || deviceStatus.resetSource == 3) {
      if(deviceStatus.firstMeasurementAfterReset == 0) {
        EaglenosCgmOperator.instance.getRunTime(state.bluetoothDevice?.bluetoothName ?? '',
            state.bluetoothDevice?.macAddress ?? '');
      } else {
        //设备发生复位 1:霍尔唤醒 2:电池唤醒 3:软件唤醒
        if (Get.isDialogOpen!) {
          Get.back();
        }
        stopEaglenosTimer();
        state.showBackButton.value = true;
        state.canShowCloseDialog = false;
        state.bindCGMContent.value = '探头已失效，请更换';
        state.showErrorInfo.value = true;
        state.showSuccessInfo.value = false;
        BleChannel().disconnectCgmBle();
        BleChannel().mEaglenosCgmName = '';
        BleChannel().mEaglenosCgmMac = '';
        processBluetoothScan();
      }
    } else {
      EaglenosCgmOperator.instance.getRunTime(state.bluetoothDevice?.bluetoothName ?? '',
          state.bluetoothDevice?.macAddress ?? '');
    }
  }

  Future<void> _eaglenosStartTimeResult(time) async{
    print('$TAG: _eaglenos StartTime $time');
    int diffSecond = MyDateUtil.calculateTimeDiffSecond(DateTime.parse(time ?? ''), DateTime.now());
    if(diffSecond < EaglenosCgmConstant.TREATMENT_PERIOD) {
      state.mStartTime = time;
      EaglenosCgmOperator.instance.readAlgorithm(state.bluetoothDevice?.bluetoothName ?? '',
          state.bluetoothDevice?.macAddress ?? '');
    } else {
      if (Get.isDialogOpen!) {
        Get.back();
      }
      stopEaglenosTimer();
      state.showBackButton.value = true;
      state.canShowCloseDialog = false;
      state.bindCGMContent.value = '探头已失效，请更换';
      state.showErrorInfo.value = true;
      state.showSuccessInfo.value = false;
      BleChannel().disconnectCgmBle();
      BleChannel().mEaglenosCgmName = '';
      BleChannel().mEaglenosCgmMac = '';
      processBluetoothScan();
    }
  }

  Future<void> _eaglenosReadAlgorithmResult(result) async{
    try {
      AlgorithmStruct algorithm = result;
      ApiAlgorithmData apiData = ApiAlgorithmData(
          k1: state.cgmAlgorithmData?.k1,
          b1: state.cgmAlgorithmData?.b1,
          t1: state.cgmAlgorithmData?.t1,
          kv: state.cgmAlgorithmData?.kv,
          b0: state.cgmAlgorithmData?.b0,
          tc: state.cgmAlgorithmData?.tc,
          e1: state.cgmAlgorithmData?.e1,
          connCode: state.cgmAlgorithmData?.connCode);
      AlgorithmStruct mAlgorithmStruct = CgmApiHelper.convertApiDataToStruct(apiData);
      bool isEqual = mAlgorithmStruct.k1 == algorithm.k1 && mAlgorithmStruct.b1 == algorithm.b1
          && mAlgorithmStruct.t1 == algorithm.t1 && mAlgorithmStruct.kv == algorithm.kv
          && mAlgorithmStruct.b0 == algorithm.b0 && mAlgorithmStruct.tc == algorithm.tc
          && mAlgorithmStruct.e1 == algorithm.e1;
      if(!isEqual) {
        state.bindCGMContent.value = '正在激活探头...';
        EaglenosCgmOperator.instance.writeAlgorithm(state.bluetoothDevice?.bluetoothName ?? '',
            state.bluetoothDevice?.macAddress ?? '');
      } else {
        state.bindCGMContent.value = '正在绑定设备，请稍等...';
        _eaglenosCGMBind(state.mStartTime);
      }
    } catch(e) {
      state.bindCGMContent.value = '正在激活探头...';
      EaglenosCgmOperator.instance.writeAlgorithm(state.bluetoothDevice?.bluetoothName ?? '',
          state.bluetoothDevice?.macAddress ?? '');
    }
  }

  Future<void> _eaglenosAlgorithmResult(time) async {
    state.bindCGMContent.value = '激活成功';
    Future.delayed(Duration(milliseconds: 500),() {
      state.bindCGMContent.value = '正在绑定设备，请稍等...';
    });
    _eaglenosCGMBind(state.mStartTime);
  }

  Future<void> _eaglenosCGMBind(time) async {
    state.canShowCloseDialog = false;
    if (Get.isDialogOpen!) {
      Get.back();
    }
    Future.delayed(Duration(milliseconds: 1000),() {
      state.showSuccessInfo.value = true;
      state.bindCGMContent.value = '绑定设备成功';
    });
    state.bindCgmSuccess = true;
    stopEaglenosTimer();
    String startTime = time;

    //获取患者Id
    HSPatientModelData? patient = await DBUtil().getSinglePatient();
    int patientId = patient?.patientId ?? -1;
    DeviceData? deviceData = await _getDeviceData();
    BindDeviceCompanion companion = BindDeviceCompanion.insert(patientId: patientId, deviceSN: state.cgmSN,bindTime: startTime,
        categoryName: deviceData?.categoryName ?? '', categoryType: deviceData?.categoryType ?? '',
        equipmentName: deviceData?.equipmentName ?? '', manufacturer: deviceData?.manufacturer ?? '',
        equipmentType: deviceData?.equipmentType ?? '',deviceName: drift.Value(state.bluetoothDevice?.bluetoothName ?? ''),
        deviceMac: drift.Value(state.bluetoothDevice?.macAddress ?? ''),
        communicationMethod: int.parse((deviceData?.communicationMethod ?? '0')),
        status: drift.Value('1'),unBindTime: drift.Value(''));
    await DBUtil().insertBindDevice(companion);
    //通知我的设备界面刷新
    EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
    EventBus().emit(EventBusName.EAGLENOS_BIND_PATIENT,companion);
    EventBus().emit(EventBusName.EAGLENOS_BIND_EAGLENOS_DEVICE,state.bluetoothDevice);

    await LocalStorage.save(LocalStorageKey.EAGLENOS_BLE_NAME, state.bluetoothDevice?.bluetoothName);
    await LocalStorage.save(LocalStorageKey.EAGLENOS_MAC_ADDRESS, state.bluetoothDevice?.macAddress);
    BleChannel().isCgmBind = false;
    BleChannel().isShowDialog = false;
    //跳转到我的界面
    EventBus().emit(EventBusName.JUMP_TO_MINE_PAGE);
    Future.delayed(Duration(milliseconds: 2000),(){
      if (context.mounted) {
        Navigator.of(context).pop();
      }
      Get.back();
    });
  }

  Future<DeviceData?> _getDeviceData() async {
    List<DeviceData> deviceDataList = await DBUtil().getDeviceList(categoryType: DeviceCategoryType.DEVICE_CGM);
    DeviceData? deviceData;
    if(deviceDataList.isNotEmpty) {
      for (var device in deviceDataList) {
        if(device.equipmentType == EquipmentType.EQUIPMENT_EAGLENOS) {
          deviceData = device;
          break;
        }
      }
    }
    if(deviceData == null) {
      String categoryType = DeviceCategoryType.DEVICE_CGM;
      String categoryName = DeviceCategoryName.DEVICE_CGM_NAME;
      String equipmentType = EquipmentType.EQUIPMENT_EAGLENOS;
      String equipmentName = CGMEquipmentName.EQUIPMENT_EAGLENOS;
      String manufacturer = CGMDeviceModel.DEVICE_MODEL_EAGLENOS;
      String communicationMethod = '2'; // 蓝牙
      deviceData ??= DeviceData(categoryType: categoryType, categoryName: categoryName,
          equipmentType: equipmentType, equipmentName: equipmentName, manufacturer: manufacturer,
          communicationMethod: communicationMethod);
    }
    return deviceData;
  }

  Future<void> unbindCGM() async {
    if(state.mBindCgmList.isNotEmpty) {
      BindDeviceData bindDeviceData = state.mBindCgmList[0];
      HSPatientModelData? patient =  await DBUtil().getSinglePatient();
      if((patient?.patientId ?? -1) > 0) {
        bool hasNetwork = await NetUtils.isNetWorkConnected();
        if(!hasNetwork) {
          ToastUtil.showToast(NetworkTips.NET_NOT_CONNECTED);
          return;
        }
        Map<String,String> params = {};
        params['cgmSn'] = bindDeviceData.deviceSN;
        ResultBean ret = await HttpManager().post(CommonNetUrl.unBindCgmState,params: params);
        if (ret.isSuccess()) {
          _deleteCGM(bindDeviceData);
        } else {
          ToastUtil.showToast('设备解绑失败');
        }
      } else {
        _deleteCGM(bindDeviceData);
      }
    }
  }

  Future<void> _deleteCGM(BindDeviceData bindDeviceData) async {
    ToastUtil.showToast('设备解绑成功');
    await DBUtil().deleteBindDevice(bindDeviceData.deviceSN, bindDeviceData.categoryType);
    await LocalStorage.save(LocalStorageKey.REPORT_IMAGE_KEY, '');
    await LocalStorage.save(LocalStorageKey.CGM_SN_KEY, '');
    await LocalStorage.save(LocalStorageKey.CGM_DATA_COUNT_KEY, '0');
    await LocalStorage.save(LocalStorageKey.CGM_REPORT_TIME_KEY, '');

    await LocalStorage.save(LocalStorageKey.NFC_TAG_ID, '');
    await LocalStorage.save(LocalStorageKey.NFC_CALIBRATION, '');

    final String oldCgmSn = bindDeviceData.deviceSN;
    if (oldCgmSn.isNotEmpty) {
      await LocalStorage.remove('${LocalStorageKey.NFC_REALTIME_GLUCOSE_ABNORMAL_COUNT}_$oldCgmSn');
      await LocalStorage.remove('${LocalStorageKey.NFC_REALTIME_GLUCOSE_ABNORMAL_TIME}_$oldCgmSn');
    }
    //清空CGM信息
    HSPatientModelData? patient =  await DBUtil().getSinglePatient();
    // 与绑定对称：解绑时同步 AI 用户 isDeviceBound=false（失败仅打日志，不阻断本地清理）
    HttpRequestManager().unBindCGMDeviceToAI(bindDeviceData.deviceSN, patient);
    if(patient != null) {
      if(patient.sensorType == SensorType.LIBRE2_TYPE) {
        if (Platform.isAndroid) {
          // Android Libre2: 停止重连并释放蓝牙资源
          BleChannel().stopConnectLibre2Timer();
          final String bluetoothName = await LocalStorage.get(LocalStorageKey.LIBRE2_BLE_NAME) ?? '';
          final String macAddress = await LocalStorage.get(LocalStorageKey.LIBRE2_MAC_ADDRESS) ?? '';

          if (bluetoothName.isNotEmpty && macAddress.isNotEmpty) {
            final Map<String, String> deviceMap = {
              'bluetoothName': bluetoothName,
              'macAddress': macAddress,
            };
            await BleChannel().releaseLibre2Ble(deviceMap);
          }
        }

        await LocalStorage.save(LocalStorageKey.LIBRE2_BLE_NAME, '');
        await LocalStorage.save(LocalStorageKey.LIBRE2_AUTH_KEY, '');
        await LocalStorage.save(LocalStorageKey.LIBRE2_MAC_ADDRESS, '');
      } else if(patient.sensorType == SensorType.EAGLENOS_TYPE) {
        final String bluetoothName = await LocalStorage.get(LocalStorageKey.EAGLENOS_BLE_NAME) ?? '';
        final String macAddress = await LocalStorage.get(LocalStorageKey.EAGLENOS_MAC_ADDRESS) ?? '';
        if (bluetoothName.isNotEmpty && macAddress.isNotEmpty) {
          if(BleChannel().connectDeviceMap.containsKey(macAddress)) {
            BleChannel().connectDeviceMap.remove(macAddress);
          }
          if(BleChannel().connectDeviceMap.isEmpty) {
            BleChannel().stopScan();
          }
          final Map<String, String> deviceMap = {
            'bluetoothName': bluetoothName,
            'macAddress': macAddress,
          };
          BleChannel().disconnectCgmBle(deviceMap: deviceMap);
          BleChannel().clearCgmCache();
          await BleChannel().releaseCgmBle(deviceMap);
        }
        await LocalStorage.save(LocalStorageKey.EAGLENOS_BLE_NAME, '');
        await LocalStorage.save(LocalStorageKey.EAGLENOS_MAC_ADDRESS, '');
        EaglenosCgmOperator.instance.readHistoricalGlucoseFinish([]);
      }
      HSPatientModelCompanion companion = patient
          .copyWith(
          cgmSn: '',
          cgmStartTime: '',
          cgmStudyStatus: 0,
          cgmDataOffset: 0, cgmStatus: drift.Value(0), sensorType: drift.Value(0))
          .toCompanion(false);
      DBUtil().insertPatientData(companion);
    }
    await DBUtil().clearCgmDataDB();
    //通知数据界面刷新
    EventBus().emit(EventBusName.REFRESH_GLU_CGMINFO);
    //重新获取绑定的设备,刷新界面
    await _getBindDevice();
    //通知我的设备界面刷新
    EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
  }

  //开始扫描附近是否有晶捷CGM
  Future<void> startScanEaglenosCGM() async {
    if (Platform.isAndroid) {
      if (await BluetoothPermissionManager().ensureAndroidBleReady(
        locationServiceContext: context.mounted ? context : null,
        onDismissSettings: _onBlePermissionSettingsDismissed,
      )) {
        startScanEaglenosTimer();
        await BleChannel().startScanCgm(deviceName: EaglenosCgmConstant.NAME_FILTER, showDialog: true);
      } else {
        unInitEaglenosEventBus();
        _onBlePermissionSettingsDismissed();
      }
      return;
    }
    startScanEaglenosTimer();
    await BleChannel().startScanCgm(deviceName: EaglenosCgmConstant.NAME_FILTER, showDialog: true);
  }

  Timer? _scanEaglenosBletimer;
  //扫描附近晶捷设备超时
  void startScanEaglenosTimer() {
    //先停止之前的定时器
    stopScanEaglenosTimer();
    _scanEaglenosBletimer = Timer.periodic(Duration(seconds: 10), (timer) {
      unInitEaglenosEventBus();
      _scanEaglenosBletimer?.cancel();
      _scanEaglenosBletimer = null;
    });
  }

  void stopScanEaglenosTimer() {
    _scanEaglenosBletimer?.cancel();
    _scanEaglenosBletimer = null;
  }
}
