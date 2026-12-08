import 'dart:async';
import 'dart:io';

import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/dialog_utils.dart';
import 'package:ecare_health_flutter/utils/permission_utils.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

class BluetoothPermissionManager {
  final String TAG = 'BluetoothPermissionManager';
  static final BluetoothPermissionManager _instance =
      BluetoothPermissionManager._internal();

  factory BluetoothPermissionManager() => _instance;

  BluetoothPermissionManager._internal();

  bool _isRequesting = false;
  final Set<Function(PermissionRequestResult)> _pendingCallbacks = {};
  bool _isLocationRequesting = false;
  final Set<Function(PermissionRequestResult)> _locationPendingCallbacks = {};
  Completer<bool>? _connectFlowCompleter;

  Future<PermissionRequestResult> requestBluetoothPermissions({
    Function()? onShowDialog,
    Function()? onHideDialog,
  }) async {
    if (_isRequesting) {
      final completer = Completer<PermissionRequestResult>();
      _pendingCallbacks.add((result) {
        completer.complete(result);
      });
      return completer.future;
    }

    _isRequesting = true;
    onShowDialog?.call();

    try {
      final result = await _requestBluetoothPermissions();
      for (final callback in _pendingCallbacks) {
        callback(result);
      }
      _pendingCallbacks.clear();
      return result;
    } finally {
      _isRequesting = false;
      onHideDialog?.call();
    }
  }

  Future<PermissionRequestResult> _requestBluetoothPermissions() async {
    if (Platform.isIOS) {
      if (await PermissionUtils.isIosBluetoothAuthorized()) {
        return PermissionRequestResult.granted;
      }
      return PermissionUtils.requestIosBluetoothPermissionWithTip();
    }

    final permissions = <Permission>[];
    if (!await Permission.bluetoothScan.isGranted) {
      permissions.add(Permission.bluetoothScan);
    }
    if (!await Permission.bluetoothConnect.isGranted) {
      permissions.add(Permission.bluetoothConnect);
    }
    if (permissions.isEmpty) {
      return PermissionRequestResult.granted;
    }
    return PermissionUtils.requestPermissionsWithTip(permissions);
  }

  Future<PermissionRequestResult> requestLocationPermissions({
    Function()? onShowDialog,
    Function()? onHideDialog,
  }) async {
    if (_isLocationRequesting) {
      final completer = Completer<PermissionRequestResult>();
      _locationPendingCallbacks.add((result) {
        completer.complete(result);
      });
      return completer.future;
    }

    _isLocationRequesting = true;
    onShowDialog?.call();

    try {
      final result = await _requestLocationPermission();
      for (final callback in _locationPendingCallbacks) {
        callback(result);
      }
      _locationPendingCallbacks.clear();
      return result;
    } finally {
      _isLocationRequesting = false;
      onHideDialog?.call();
    }
  }

  Future<PermissionRequestResult> _requestLocationPermission() async {
    if (await Permission.location.isGranted) {
      return PermissionRequestResult.granted;
    }
    return PermissionUtils.requestPermissionsWithTip([Permission.location]);
  }

  /// 申请蓝牙 + 位置权限；合并并发调用，且「去设置」最多弹一次。
  Future<bool> ensurePermissionsForBleConnect({
    bool promptSettingsOnDenied = true,
    VoidCallback? onDismissSettings,
  }) async {
    if (await areAllPermissionsGranted()) {
      return true;
    }

    if (_connectFlowCompleter != null) {
      return _connectFlowCompleter!.future;
    }

    final completer = Completer<bool>();
    _connectFlowCompleter = completer;
    unawaited(
      _runConnectPermissionFlow(
        completer,
        promptSettingsOnDenied: promptSettingsOnDenied,
        onDismissSettings: onDismissSettings,
      ),
    );
    return completer.future;
  }

  Future<void> _runConnectPermissionFlow(
    Completer<bool> completer, {
    required bool promptSettingsOnDenied,
    VoidCallback? onDismissSettings,
  }) async {
    try {
      final bluetoothResult = await requestBluetoothPermissions();
      if (bluetoothResult == PermissionRequestResult.cancelled) {
        completer.complete(false);
        return;
      }
      if (bluetoothResult != PermissionRequestResult.granted) {
        if (promptSettingsOnDenied) {
          await PermissionUtils.promptSettingsIfDenied(
            result: bluetoothResult,
            settingsKey: Platform.isIOS ? PermissionSettingsKind.bleIos : PermissionSettingsKind.bleNearby,
            title: Platform.isIOS ? '蓝牙权限' : '附近设备权限',
            content: Platform.isIOS
                ? '连接蓝牙设备需要开启蓝牙权限'
                : '连接蓝牙设备需要开启附近设备权限',
            onDismiss: onDismissSettings,
          );
        }
        completer.complete(false);
        return;
      }

      if (Platform.isAndroid) {
        final locationResult = await requestLocationPermissions();
        if (locationResult == PermissionRequestResult.cancelled) {
          completer.complete(false);
          return;
        }
        if (locationResult != PermissionRequestResult.granted) {
          if (promptSettingsOnDenied) {
            await PermissionUtils.promptSettingsIfDenied(
              result: locationResult,
              settingsKey: PermissionSettingsKind.bleLocation,
              title: '位置权限',
              content: '连接蓝牙设备需要开启位置权限',
              onDismiss: onDismissSettings,
            );
          }
          completer.complete(false);
          return;
        }
      }

      completer.complete(true);
    } catch (e, stack) {
      LogUtil().logE(tag: TAG, msg: 'ensurePermissionsForBleConnect failed: $e\n$stack');
      completer.complete(false);
    } finally {
      _connectFlowCompleter = null;
    }
  }

  Future<bool> ensureAndroidBleReady({
    required BuildContext? locationServiceContext,
    bool promptSettingsOnDenied = true,
    VoidCallback? onDismissSettings,
  }) async {
    if (!Platform.isAndroid) {
      return true;
    }
    if (!await ensurePermissionsForBleConnect(
      promptSettingsOnDenied: promptSettingsOnDenied,
      onDismissSettings: onDismissSettings,
    )) {
      return false;
    }
    if (await isLocationServiceEnabled()) {
      return true;
    }
    if (locationServiceContext != null && locationServiceContext.mounted) {
      await LocationDialog.instance.requestLocationService(locationServiceContext);
    }
    return isLocationServiceEnabled();
  }

  Future<bool> isLocationServiceEnabled() async {
    if (Platform.isAndroid) {
      return Geolocator.isLocationServiceEnabled();
    }
    return true;
  }

  Future<bool> areAllPermissionsGranted() async {
    if (Platform.isIOS) {
      return PermissionUtils.isIosBluetoothAuthorized();
    }

    final bluetoothScanStatus = await Permission.bluetoothScan.isGranted;
    final bluetoothConnectStatus = await Permission.bluetoothConnect.isGranted;
    final basicPermissionsGranted =
        bluetoothScanStatus && bluetoothConnectStatus;
    if (Platform.isAndroid) {
      final locationStatus = await Permission.location.isGranted;
      return basicPermissionsGranted && locationStatus;
    }
    return basicPermissionsGranted;
  }

  Future<bool> hasBoundBleDevice() async {
    final pumps = await DBUtil().getBindDeviceList(
      categoryType: DeviceCategoryType.DEVICE_PUMP,
      status: '1',
    );
    for (final pump in pumps) {
      if (UtouchPumpHelper.isUtouchPump(pump) &&
          (pump.deviceMac ?? '').trim().isNotEmpty) {
        return true;
      }
    }

    final analyzers = await DBUtil().getBindDeviceList(
      categoryType: DeviceCategoryType.DEVICE_ANALYZER,
      status: '1',
    );
    for (final analyzer in analyzers) {
      if (analyzer.communicationMethod == 2) {
        return true;
      }
    }

    final libre2Name =
        await LocalStorage.get(LocalStorageKey.LIBRE2_BLE_NAME) ?? '';
    final libre2Mac =
        await LocalStorage.get(LocalStorageKey.LIBRE2_MAC_ADDRESS) ?? '';
    if (libre2Name.isNotEmpty && libre2Mac.isNotEmpty) {
      return true;
    }

    final eaglenosName =
        await LocalStorage.get(LocalStorageKey.EAGLENOS_BLE_NAME) ?? '';
    final eaglenosMac =
        await LocalStorage.get(LocalStorageKey.EAGLENOS_MAC_ADDRESS) ?? '';
    if (eaglenosName.isNotEmpty && eaglenosMac.isNotEmpty) {
      return true;
    }

    return false;
  }

  Future<void> notifyBleConnectIfNeeded() async {
    if (!await hasBoundBleDevice()) {
      return;
    }
    EventBus().emit(EventBusName.BIND_SERVICE_DEVICE_CONNECT);
  }

  /// 蓝牙权限 + Android 定位服务 + 蓝牙开关；绑定/扫描前调用。
  Future<bool> ensureReadyForBleBind({BuildContext? context}) async {
    if (Platform.isIOS) {
      if (!await areAllPermissionsGranted()) {
        final result = await requestBluetoothPermissions();
        if (result != PermissionRequestResult.granted) {
          await PermissionUtils.promptSettingsIfDenied(
            result: result,
            settingsKey: PermissionSettingsKind.bleIos,
            title: '蓝牙权限',
            content: '连接蓝牙设备需要开启蓝牙权限',
          );
          return false;
        }
      }
    } else if (Platform.isAndroid) {
      if (!await ensureAndroidBleReady(
        locationServiceContext: context?.mounted == true ? context : null,
      )) {
        if (!await isLocationServiceEnabled()) {
          ToastUtil.showToast('请开启手机定位服务后再绑定设备');
        }
        return false;
      }
    }
    if (await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
      ToastUtil.showToast('请打开蓝牙');
      return false;
    }
    return true;
  }

  Future<bool> prepareForBleScan({BuildContext? context}) async {
    if (Platform.isIOS) {
      if (await areAllPermissionsGranted()) {
        return true;
      }
      final result = await requestBluetoothPermissions();
      if (result == PermissionRequestResult.granted) {
        return true;
      }
      await PermissionUtils.promptSettingsIfDenied(
        result: result,
        settingsKey: PermissionSettingsKind.bleIos,
        title: '蓝牙权限',
        content: '连接蓝牙设备需要开启蓝牙权限',
      );
      return false;
    }
    if (!Platform.isAndroid) {
      return true;
    }
    return ensureAndroidBleReady(locationServiceContext: context);
  }
}
