import 'dart:async';
import 'dart:io';

import 'package:ecare_health_flutter/appconfig.dart';
import 'package:ecare_health_flutter/common_widget/custom_dialog.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

enum PermissionRequestResult {
  granted,
  denied,
  cancelled,
}

/// 「去设置」弹窗的业务类型（与 [PermissionUtils.promptGoToSettingsFor] 配套）。
abstract final class PermissionSettingsKind {
  static const String camera = 'camera';
  static const String photos = 'photos';
  static const String microphone = 'microphone';
  static const String document = 'document';
  static const String bleNearby = 'ble_nearby';
  static const String bleIos = 'ble_ios';
  static const String bleLocation = 'ble_location';
  static const String notification = 'notification';
}

class PermissionUtils {
  static final String TAG = 'PermissionUtils';

  static bool _notificationFlowActive = false;
  static bool _notificationPromptFinished = false;
  static String? _activeSettingsDialogKey;
  static DateTime? _lastSettingsDialogShownAt;
  static const Duration _settingsDialogCooldown = Duration(seconds: 2);

  static Future<void> checkPermissionTip(
    List<Permission> permissions,
    VoidCallback callback, {
    VoidCallback? cancelCallBack,
  }) async {
    // iOS：跳过自定义预说明，直接走系统权限弹窗，避免 Guideline 5.1.1(iv)
    //（「立即开启」/「取消」可推迟授权）拒审。Android 仍保留用途说明 + 可取消。
    if (Platform.isIOS) {
      callback.call();
      return;
    }

    var titleTip = <String>[];
    var content = <String>[];

    for (var permission in permissions) {
      if (permission == Permission.bluetooth || permission == Permission.bluetoothScan) {
        if (!await _isBluetoothTipGranted()) {
          titleTip.add('蓝牙');
          content.add(
            '“${ConstantString.APP_NAME}”需要访问您的蓝牙权限，以便连接蓝牙设备、传输数据等，以便我们为您提供更好的服务和体验。',
          );
        }
      }
      if (permission == Permission.location) {
        if (!await Permission.location.status.isGranted) {
          titleTip.add('位置');
          content.add(
            '“${ConstantString.APP_NAME}”需要访问您的位置权限，以便发现、连接附近蓝牙设备等，以便我们为您提供更好的服务和体验。',
          );
        }
      }
      if (permission == Permission.camera) {
        if (!await Permission.camera.status.isGranted) {
          titleTip.add('相机');
          content.add(
            '“${ConstantString.APP_NAME}”需要访问您的相机权限，以便拍照上传、扫码绑定等，以便我们为您提供更好的服务和体验。',
          );
        }
      }
      if (permission == Permission.photos ||
          permission == Permission.photosAddOnly ||
          permission == Permission.storage) {
        final bool granted = permission == Permission.storage
            ? await Permission.storage.status.isGranted
            : (await Permission.photos.status.isGranted ||
                await Permission.photos.status.isLimited ||
                await Permission.photosAddOnly.status.isGranted);
        if (!granted) {
          if (!titleTip.contains('相册')) {
            titleTip.add('相册');
            content.add(
              '“${ConstantString.APP_NAME}”需要访问您的相册权限，以便选择图片上传等，以便我们为您提供更好的服务和体验。',
            );
          }
        }
      }
      if (permission == Permission.microphone) {
        if (!await Permission.microphone.status.isGranted) {
          titleTip.add('麦克风');
          content.add(
            '“${ConstantString.APP_NAME}”需要访问您的麦克风权限，以便语音输入，以便我们为您提供更好的服务和体验。',
          );
        }
      }
      if (permission == Permission.notification) {
        if (!await Permission.notification.status.isGranted) {
          titleTip.add('通知');
          content.add(
            '“${ConstantString.APP_NAME}”需要访问您的通知权限，以便发送通知提醒，以便我们为您提供更好的服务和体验。',
          );
        }
      }
    }

    if (titleTip.isNotEmpty && content.isNotEmpty) {
      _showPermissionTipDialog(titleTip, content, callback, cancelCallBack);
    } else {
      callback.call();
    }
  }

  static Future<bool> _isBluetoothTipGranted() async {
    if (GetPlatform.isIOS) {
      return isIosBluetoothAuthorized();
    }
    return await Permission.bluetoothScan.isGranted &&
        await Permission.bluetoothConnect.isGranted;
  }

  /// iOS 蓝牙授权由 CoreBluetooth 隐式申请；需 Podfile 启用 PERMISSION_BLUETOOTH=1 才能正确读取。
  static Future<bool> isIosBluetoothAuthorized() async {
    if (!Platform.isIOS) {
      return false;
    }
    final status = await Permission.bluetooth.status;
    return status.isGranted;
  }

  /// iOS 上 [Permission.bluetooth.request] 不会再次弹出系统框，仅返回当前状态。
  static Future<PermissionRequestResult> requestIosBluetoothPermissionWithTip() async {
    if (await isIosBluetoothAuthorized()) {
      return PermissionRequestResult.granted;
    }

    final completer = Completer<PermissionRequestResult>();
    await checkPermissionTip(
      [Permission.bluetooth],
      () async {
        await Future<void>.delayed(const Duration(milliseconds: 500));
        final granted = await isIosBluetoothAuthorized();
        completer.complete(
          granted ? PermissionRequestResult.granted : PermissionRequestResult.denied,
        );
      },
      cancelCallBack: () {
        completer.complete(PermissionRequestResult.cancelled);
      },
    );
    return completer.future;
  }

  static void _showPermissionTipDialog(
    List<String> tipList,
    List<String> contentList,
    VoidCallback callback,
    VoidCallback? cancelCallBack,
  ) {
    var tipStr = '';
    var contentStr = '';
    for (final element in tipList) {
      tipStr += '、$element';
    }
    tipStr = tipStr.replaceFirst('、', '');

    for (var i = 0; i < contentList.length; ++i) {
      var content = contentList[i];
      String index = '${i + 1}、';
      if (contentList.length == 1) {
        index = '';
      }
      if (i == contentList.length - 1) {
        contentStr += '$index$content';
      } else {
        contentStr += '$index$content\n';
      }
    }

    Get.dialog(
      AlertSingleBtnDialog.defaultStyle(
        content: contentStr,
        title: '“${ConstantString.APP_NAME}”想访问您的$tipStr',
        ok: '立即开启',
        cancel: '取消',
        onOkTap: callback.call,
        onCancelTap: () {
          cancelCallBack?.call();
        },
      ),
      barrierDismissible: false,
    );
  }

  static Future<PermissionRequestResult> requestPermissionsWithTip(
    List<Permission> permissions,
  ) async {
    final pending = <Permission>[];
    for (final permission in permissions) {
      if (permission == Permission.bluetooth) {
        if (GetPlatform.isIOS) {
          if (!await isIosBluetoothAuthorized()) {
            pending.add(permission);
          }
        } else if (!await Permission.bluetooth.isGranted) {
          pending.add(permission);
        }
        continue;
      }
      if (permission == Permission.photos ||
          permission == Permission.photosAddOnly) {
        final status = await permission.status;
        if (!status.isGranted && !status.isLimited) {
          pending.add(permission);
        }
        continue;
      }
      if (!await permission.status.isGranted) {
        pending.add(permission);
      }
    }

    if (pending.isEmpty) {
      return PermissionRequestResult.granted;
    }

    final completer = Completer<PermissionRequestResult>();
    await checkPermissionTip(
      pending,
      () async {
        final statuses = await pending.request();
        final granted = statuses.entries.every((entry) {
          final PermissionStatus status = entry.value;
          if (entry.key == Permission.photos ||
              entry.key == Permission.photosAddOnly) {
            return status.isGranted || status.isLimited;
          }
          return status.isGranted;
        });
        completer.complete(
          granted ? PermissionRequestResult.granted : PermissionRequestResult.denied,
        );
      },
      cancelCallBack: () {
        completer.complete(PermissionRequestResult.cancelled);
      },
    );
    return completer.future;
  }

  static Future<PermissionRequestResult> requestNotificationPermissions() async {
    if (_notificationPromptFinished) {
      final granted = await Permission.notification.isGranted;
      return granted
          ? PermissionRequestResult.granted
          : PermissionRequestResult.denied;
    }
    if (_notificationFlowActive) {
      while (_notificationFlowActive) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      final granted = await Permission.notification.isGranted;
      return granted
          ? PermissionRequestResult.granted
          : PermissionRequestResult.denied;
    }

    _notificationFlowActive = true;
    try {
      final result = await requestPermissionsWithTip([Permission.notification]);
      _notificationPromptFinished = true;
      if (result == PermissionRequestResult.denied) {
        LogUtil().logE(tag: TAG, msg: 'Notification permissions denied');
      }
      return result;
    } finally {
      _notificationFlowActive = false;
    }
  }

  static Future<void> promptSettingsIfDenied({
    required PermissionRequestResult result,
    required String settingsKey,
    required String title,
    required String content,
    VoidCallback? onDismiss,
  }) async {
    if (result == PermissionRequestResult.cancelled) {
      onDismiss?.call();
      return;
    }
    if (result != PermissionRequestResult.denied) {
      return;
    }
    await showGoToSettingsDialogOnce(
      settingsKey: settingsKey,
      title: title,
      content: content,
      onDismiss: onDismiss,
    );
  }

  static ({String title, String content}) settingsCopyFor(String kind) {
    switch (kind) {
      case PermissionSettingsKind.camera:
        return (title: '相机权限', content: '拍照需要您开启相机权限');
      case PermissionSettingsKind.photos:
        return (title: '相册权限', content: '选择图片需要您开启相册权限');
      case PermissionSettingsKind.microphone:
        return (title: '麦克风权限', content: '录音需要您开启麦克风权限');
      case PermissionSettingsKind.document:
        return (title: '文件权限', content: '上传文件需要您开启文件权限');
      case PermissionSettingsKind.bleIos:
        return (title: '蓝牙权限', content: '连接蓝牙设备需要开启蓝牙权限');
      case PermissionSettingsKind.bleNearby:
        return (title: '附近设备权限', content: '连接蓝牙设备需要开启附近设备权限');
      case PermissionSettingsKind.bleLocation:
        return (title: '位置权限', content: '连接蓝牙设备需要开启位置权限');
      case PermissionSettingsKind.notification:
        return (title: '通知权限', content: '接收消息提醒需要开启通知权限');
      default:
        return (title: '权限', content: '请在系统设置中开启相关权限');
    }
  }

  /// 按业务类型弹出「去设置」说明，全局合并并发、冷却防重复。
  static Future<void> promptGoToSettingsFor(
    String kind, {
    VoidCallback? onDismiss,
    VoidCallback? onCancel,
    VoidCallback? onOpenSettings,
  }) async {
    final copy = settingsCopyFor(kind);
    await showGoToSettingsDialogOnce(
      settingsKey: kind,
      title: copy.title,
      content: copy.content,
      onDismiss: onDismiss,
      onCancel: onCancel,
      onOpenSettings: onOpenSettings,
    );
  }

  static Future<void> showGoToSettingsDialogOnce({
    required String settingsKey,
    required String title,
    required String content,
    VoidCallback? onDismiss,
    VoidCallback? onCancel,
    VoidCallback? onOpenSettings,
  }) async {
    final now = DateTime.now();
    if (_activeSettingsDialogKey == settingsKey) {
      return;
    }
    if (_lastSettingsDialogShownAt != null &&
        now.difference(_lastSettingsDialogShownAt!) < _settingsDialogCooldown) {
      return;
    }

    final context = AppConfig.navigatorKey.currentContext;
    if (context == null || !context.mounted) {
      return;
    }

    _activeSettingsDialogKey = settingsKey;
    _lastSettingsDialogShownAt = now;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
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
                Container(
                  height: 1.w,
                  width: double.infinity,
                  color: COLOR_CDCDCD,
                ),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        splashColor: Colors.transparent,
                        highlightColor: Colors.transparent,
                        onTap: () {
                          Navigator.pop(dialogContext);
                          (onCancel ?? onDismiss)?.call();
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
                          Navigator.pop(dialogContext);
                          await openAppSettings();
                          (onOpenSettings ?? onDismiss)?.call();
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
    } finally {
      if (_activeSettingsDialogKey == settingsKey) {
        _activeSettingsDialogKey = null;
      }
    }
  }
}
