import 'dart:async';
import 'dart:io';

import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:dio/dio.dart' as dio;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/appconfig.dart';
import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/channels/ble_channel.dart';
import 'package:ecare_health_flutter/utils/login_flow_coordinator.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/bind_analyzer_entity.dart';
import 'package:ecare_health_flutter/entity/bind_pump_entity.dart';
import 'package:ecare_health_flutter/entity/patient_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/app_system_ui.dart';
import 'package:ecare_health_flutter/utils/device_operator_utils.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';
import 'package:ecare_health_flutter/utils/permission_utils.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_connection_coordinator.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_sn_bind_coordinator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';
import 'package:path_provider/path_provider.dart';
import 'package:drift/drift.dart' as drift;

import 'mine_state.dart';

class MineLogic extends GetxController {
  static const String TAG = 'MineLogic';
  final MineState state = MineState();
  var refreshController = RefreshController();
  // 图片选择器
  final ImagePicker imagePicker = ImagePicker();

  String _avatarKeyForPatientId(int patientId) {
    return '${LocalStorageKey.AVATAR_FILE_PATH}_$patientId';
  }

  String _avatarUrlKeyForPatientId(int patientId) {
    return '${LocalStorageKey.AVATAR_URL}_$patientId';
  }

  Future<int> _getCurrentPatientId() async {
    HSPatientModelData? patient = await DBUtil().getSinglePatient();
    return patient?.patientId ?? -1;
  }

  @override
  void onInit() {
    super.onInit();
    //监听登录通知, 刷新界面
    EventBus().on(EventBusName.REFRESH_LOGIN_INFO, _refreshLoginInfo);
    //监听设备绑定通知, 刷新界面
    EventBus().on(EventBusName.REFRESH_MY_DEVICE, _refreshDeviceInfo);
  }

  @override
  void onReady() {
    super.onReady();
    _refreshLoginInfo(0);
    _refreshDeviceInfo(0);
    _refreshAvatar();
  }

  @override
  void dispose() {
    refreshController.dispose();
    EventBus().off(EventBusName.REFRESH_LOGIN_INFO, _refreshLoginInfo);
    EventBus().off(EventBusName.REFRESH_MY_DEVICE, _refreshDeviceInfo);
    super.dispose();
  }

  //刷新登录信息
  Future _refreshLoginInfo(arg) async {
    HSPatientModelData? patient = await DBUtil().getSinglePatient();
    String patientName = patient?.patientName ?? '';
    String mobile = patient?.mobile ?? '';
    state.username = patientName.isNotEmpty ? patientName : '点击登录';
    state.mobile = mobile;
    update();
    await _refreshAvatar();
  }

  //刷新设备信息
  Future _refreshDeviceInfo(arg) async {
    // status=1 正式绑定；status=3 SN 本地占位（尚未 HTTP）。
    final bound = await DBUtil().getBindDeviceList(status: '1');
    final pending = await DBUtil().getBindDeviceList(status: '3');
    final all = <BindDeviceData>[...bound, ...pending];
    final visible = <BindDeviceData>[];
    for (final device in all) {
      if (device.categoryType == DeviceCategoryType.DEVICE_PUMP &&
          device.equipmentType.trim().isEmpty) {
        continue;
      }
      if (await UtouchPumpHelper.shouldShowInMineDeviceList(device)) {
        visible.add(device);
      }
    }
    state.mDeviceList = visible;
    update();
  }

  //显示头像
  Future _refreshAvatar() async {
    final bool isLogin = await LoginUtils.isLogin();
    if (!isLogin) {
      if (state.avatarPath.isNotEmpty) {
        state.avatarPath = '';
        update();
      }
      return;
    }

    final int patientId = await _getCurrentPatientId();
    if (patientId <= 0) {
      if (state.avatarPath.isNotEmpty) {
        state.avatarPath = '';
        update();
      }
      return;
    }

    final String perUserKey = _avatarKeyForPatientId(patientId);
    String avatarPath = await LocalStorage.get(perUserKey) ?? '';
    if (avatarPath.isNotEmpty) {
      final avatarFile = File(avatarPath);
      if (!avatarFile.existsSync()) {
        avatarPath = '';
        await LocalStorage.save(perUserKey, '');
      }
    }
    final String urlKey = _avatarUrlKeyForPatientId(patientId);
    final String cachedRawUrl = await LocalStorage.get(urlKey) ?? '';
    if (state.avatarPath != avatarPath) {
      state.avatarPath = avatarPath;
    }
    await _syncAvatarFromServer(patientId, avatarPath, cachedRawUrl);
    update();
  }

  String _resolveAvatarUrl(String url) {
    final String t = url.trim();
    if (t.isEmpty) {
      return '';
    }
    if (t.startsWith('http://') || t.startsWith('https://')) {
      return t;
    }
    if (t.startsWith('/')) {
      return '${AppConfig.baseUrl}$t';
    }
    return t;
  }

  Future<void> _syncAvatarFromServer(int patientId, String localAvatarPath, String localRawUrl) async {
    ResultBean ret = await HttpManager()
        .post(CommonNetUrl.getPatientInfo, params: {'patientId': patientId});
    if (!ret.isSuccess()) {
      return;
    }
    PatientEntity? patient =
        JsonConvert.fromJsonAsT<PatientEntity>(ret.content);
    final String raw = patient?.ecareAvatar?.trim() ?? '';
    final String urlKey = _avatarUrlKeyForPatientId(patientId);
    final String pathKey = _avatarKeyForPatientId(patientId);
    if (raw.isEmpty) {
      if (localAvatarPath.isNotEmpty) {
        final File localFile = File(localAvatarPath);
        if (localFile.existsSync()) {
          await localFile.delete();
        }
      }
      await LocalStorage.save(pathKey, '');
      state.avatarPath = '';
      await LocalStorage.save(urlKey, '');
      return;
    }
    final bool sameUrl = raw == localRawUrl;
    final bool localPathValid = localAvatarPath.isNotEmpty && File(localAvatarPath).existsSync();
    if (sameUrl && localPathValid) {
      return;
    }
    final String? cachePath = await _cacheAvatarFromServer(patientId, raw);
    if (cachePath != null && cachePath.isNotEmpty) {
      await LocalStorage.save(urlKey, raw);
      await LocalStorage.save(pathKey, cachePath);
      state.avatarPath = cachePath;
    }
  }

  Future<String?> _cacheAvatarFromServer(int patientId, String rawUrl) async {
    try {
      final String resolvedUrl = _resolveAvatarUrl(rawUrl);
      if (resolvedUrl.isEmpty) {
        return null;
      }
      final Directory docDir = await getApplicationDocumentsDirectory();
      final Directory avatarDir = Directory('${docDir.path}/avatar_cache');
      if (!avatarDir.existsSync()) {
        await avatarDir.create(recursive: true);
      }
      String ext = '.jpg';
      try {
        final Uri uri = Uri.parse(resolvedUrl);
        final String path = uri.path.toLowerCase();
        if (path.endsWith('.png')) {
          ext = '.png';
        } else if (path.endsWith('.webp')) {
          ext = '.webp';
        } else if (path.endsWith('.jpeg')) {
          ext = '.jpeg';
        } else if (path.endsWith('.jpg')) {
          ext = '.jpg';
        }
      } catch (_) {}
      final String savePath = '${avatarDir.path}/avatar_$patientId$ext';
      ResultBean ret = await HttpManager().download(
        resolvedUrl,
        fullUrl: true,
        downLoadPath: savePath,
      );
      if (ret.isSuccess()) {
        return savePath;
      }
      return null;
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '缓存头像失败，原因：$e');
      return null;
    }
  }

  //解绑设备
  Future unBindDevice(int index) async {
    BindDeviceData bindDeviceData = state.mDeviceList[index];
    //获取患者Id
    HSPatientModelData? patient = await DBUtil().getSinglePatient();
    int patientId = patient?.patientId ?? -1;
    if(bindDeviceData.categoryType == DeviceCategoryType.DEVICE_PUMP) { //胰岛素泵
      // SN 本地占位尚未 HTTP：仅删本地，不调解绑接口。
      if (bindDeviceData.status == '3') {
        await UtouchPumpSnBindCoordinator.instance.stop();
        if (UtouchPumpHelper.isUtouchPump(bindDeviceData)) {
          await UtouchPumpConnectionCoordinator.instance.releaseAfterUnbind();
          await UtouchPumpHelper.clearPairingCode(bindDeviceData.patientId);
          await UtouchPumpHelper.clearPairingBlocked(bindDeviceData.patientId);
        }
        await DBUtil().deleteBindDevice(
          bindDeviceData.deviceSN,
          bindDeviceData.categoryType,
        );
        ToastUtil.showToast('设备解绑成功');
        _refreshDeviceInfo(0);
        EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
        EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
        return;
      }
      bool hasNetwork = await NetUtils.isNetWorkConnected();
      if(!hasNetwork) {
        ToastUtil.showToast(NetworkTips.NET_NOT_CONNECTED);
        return;
      }
      List<BindPumpEntity> unBindDeviceList = [];
      BindPumpEntity unBindDevice = BindPumpEntity();
      unBindDevice.pumpSn = bindDeviceData.deviceSN;
      unBindDevice.bindTime = bindDeviceData.bindTime;
      unBindDevice.equipmentType = bindDeviceData.equipmentType;
      if(patientId != -1) {
        unBindDevice.patientId = patientId;
      }
      unBindDevice.operatType = 0;//1:绑定 0：解绑
      if (UtouchPumpHelper.isUtouchPump(bindDeviceData)) {
        final pairingCode = await UtouchPumpHelper.readPairingCode(patientId);
        UtouchPumpHelper.fillBindPumpBleFields(
          unBindDevice,
          deviceMac: bindDeviceData.deviceMac ?? '',
          pairingCode: pairingCode,
        );
      }
      unBindDeviceList.add(unBindDevice);
      ResultBean ret = await HttpRequestManager().bindPumpDevice(unBindDeviceList);
      if (ret.isSuccess()) {
        ToastUtil.showToast('设备解绑成功');
        if (UtouchPumpHelper.isUtouchPump(bindDeviceData)) {
          await UtouchPumpConnectionCoordinator.instance.releaseAfterUnbind();
          await UtouchPumpHelper.clearPairingCode(bindDeviceData.patientId);
        }
        //解绑成功, 将设备状态置为删除
        BindDeviceCompanion companion = bindDeviceData.copyWith(status: '2',
          unBindTime: drift.Value(MyDateUtil.formatyDateMdHmss(DateTime.now())),
        ).toCompanion(false);
        await DBUtil().insertBindDevice(companion);
        //刷新设备列表
        _refreshDeviceInfo(0);
        LogUtil().logE(tag: TAG, msg: 'unbind insulin, refresh page');
        //通知我的设备页与数据页刷新
        EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
        EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
      } else {
        ToastUtil.showToast(ret.message ?? '设备解绑失败');
      }
    } else if(bindDeviceData.categoryType == DeviceCategoryType.DEVICE_CGM) { //CGM
      if(patientId > 0) {
        bool hasNetwork = await NetUtils.isNetWorkConnected();
        if(!hasNetwork) {
          ToastUtil.showToast(NetworkTips.NET_NOT_CONNECTED);
          return;
        }
        Map<String,String> params = {};
        params['cgmSn'] = bindDeviceData.deviceSN;
        ResultBean ret = await HttpManager().post(CommonNetUrl.unBindCgmState,params: params);
        if (ret.isSuccess()) {
          ToastUtil.showToast('设备解绑成功');
          DeviceOperatorUtils.deleteCGMDevice(bindDeviceData);
        } else {
          ToastUtil.showToast('设备解绑失败');
        }
      } else {
        ToastUtil.showToast('设备解绑成功');
        DeviceOperatorUtils.deleteCGMDevice(bindDeviceData);
      }
    } else if(bindDeviceData.categoryType == DeviceCategoryType.DEVICE_ANALYZER) { //生化分析仪
      bool hasNetwork = await NetUtils.isNetWorkConnected();
      if(bindDeviceData.communicationMethod == 1) { //解绑4G设备
        if(!hasNetwork) { //无网络连接,toast提示
          ToastUtil.showToast(NetworkTips.NET_NOT_CONNECTED);
          return;
        }
      } else if(bindDeviceData.communicationMethod == 2) {
        if(!hasNetwork) { //无网络连接, 直接保存到本地
          ToastUtil.showToast('设备解绑成功');
          if(BleChannel().connectDeviceMap.containsKey(bindDeviceData.deviceMac ?? '')) {
            BleChannel().connectDeviceMap.remove(bindDeviceData.deviceMac ?? '');
          }

          if(BleChannel().connectDeviceMap.isEmpty) {
            BleChannel().stopScan();
          }

          //释放蓝牙资源
          Map<String, String> params = {};
          params['bluetoothName'] = bindDeviceData.deviceName ?? '';
          params['macAddress'] = bindDeviceData.deviceMac ?? '';
          BleChannel().disconnectBle(params);
          BleChannel().clearAnalyzerCache();
          BleChannel().releaseBle(params);

          //将设备状态设置为已删除
          BindDeviceCompanion companion = bindDeviceData.copyWith(status: '2',
            unBindTime: drift.Value(MyDateUtil.formatyDateMdHmss(DateTime.now())),
          ).toCompanion(false);
          await DBUtil().insertBindDevice(companion);

          _refreshDeviceInfo(0);
          LogUtil().logE(tag: TAG, msg: 'unbind analyzer, refresh page');
          //通知数据界面刷新
          EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
          return;
        }
      }
      List<BindAnalyzerEntity> unBindDeviceList = [];
      BindAnalyzerEntity unBindDevice = BindAnalyzerEntity();
      unBindDevice.analyzerSn = bindDeviceData.deviceSN;
      unBindDevice.bindTime = bindDeviceData.bindTime;
      unBindDevice.equipmentType = bindDeviceData.equipmentType;
      if(patientId != -1) {
        unBindDevice.patientId = patientId;
      }
      unBindDevice.operatType = 0;//1:绑定 0：解绑
      if(bindDeviceData.communicationMethod == 2) {
        if(Platform.isAndroid) {
          unBindDevice.analyzerMac = bindDeviceData.deviceMac;
        } else if(Platform.isIOS) {
          unBindDevice.btUniqueCode = bindDeviceData.deviceMac;
        }
      }
      unBindDeviceList.add(unBindDevice);
      ResultBean ret = await HttpManager().post(CommonNetUrl.bindAnalyzer, params: unBindDeviceList);
      if (ret.isSuccess()) {
        ToastUtil.showToast('设备解绑成功');
        if(bindDeviceData.communicationMethod == 2) {
          if(BleChannel().connectDeviceMap.containsKey(bindDeviceData.deviceMac ?? '')) {
            BleChannel().connectDeviceMap.remove(bindDeviceData.deviceMac ?? '');
          }
          if(BleChannel().connectDeviceMap.isEmpty) {
            BleChannel().stopScan();
          }
          //释放蓝牙资源
          Map<String, String> params = {};
          params['bluetoothName'] = bindDeviceData.deviceName ?? '';
          params['macAddress'] = bindDeviceData.deviceMac ?? '';
          BleChannel().disconnectBle(params);
          BleChannel().clearAnalyzerCache();
          BleChannel().releaseBle(params);
        }

        // //将设备状态设置为已删除
        BindDeviceCompanion companion = bindDeviceData.copyWith(status: '2',
          unBindTime: drift.Value(MyDateUtil.formatyDateMdHmss(DateTime.now())),
        ).toCompanion(false);
        await DBUtil().insertBindDevice(companion);

        _refreshDeviceInfo(0);
        LogUtil().logE(tag: TAG, msg: 'unbind analyzer, refresh page');
        //通知数据界面刷新
        EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
      } else {
        ToastUtil.showToast(ret.message ?? '设备解绑失败');
      }
    }
  }

  /// 与贴敷泵「我的」页共用登录入口。
  Future<void> getLoginToken() => LoginFlowCoordinator.instance.login();

  Future<void> _openUploadPageIfBound() async {
    await _refreshDeviceInfo(0);
    if (state.mDeviceList.isNotEmpty) {
      Get.toNamed(Routes.UPLOAD_DATA_PAGE);
    } else {
      ToastUtil.showToast('您还未绑定设备，请先绑定设备');
    }
  }

  //检查是否登录及是否绑定设备
  Future<void> navigateToMyDevicePage() async {
    final bool isLogin = await LoginUtils.isLogin();
    if (isLogin) {
      Get.toNamed(Routes.MY_DEVICE_PAGE);
    } else {
      getLoginToken();
    }
  }

  //检查是否登录及是否绑定设备
  Future checkLoginAndDevice() async {
    if (await LoginUtils.isLogin()) {
      await _openUploadPageIfBound();
      return;
    }
    await getLoginToken();
    if (await LoginUtils.isLogin()) {
      await _openUploadPageIfBound();
    }
  }

  /// 扫码加入入口：登录后直接进入扫码页。
  void openHospitalLinkEntry() {
    Get.toNamed(Routes.SCAN_BARCODE_PAGE);
  }

  //编辑头像
  Future<void> chooseAvatar() async {
    AppSystemUi.applyLightContent();
    await Get.bottomSheet(
      Container(
        height: 105.w,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(16.w),
            topRight: Radius.circular(16.w),
          ),
        ),
        child: Column(
          children: [
            // 拍照
            InkWell(
              onTap: () {
                Get.back();
                doCamera();
              },
              child: Container(
                  height: 50.w,
                  alignment: Alignment.center,
                  child: Text(
                    "拍照",
                    style: TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_14),
                  )
              ),
            ),
            Divider(height: 1.w, color: COLOR_D5D8DE),
            // 从相册选择
            InkWell(
              onTap: () {
                Get.back();
                doChoosePhoto();
              },
              child: Container(
                height: 50.w,
                alignment: Alignment.center,
                child: Text(
                  "从相册选择",
                  style: TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_14),
                ),
              ),
            ),
          ],
        ),
      ),
      // 点击弹窗外区域关闭
      isDismissible: true,
      backgroundColor: Colors.transparent,
    );
  }

  // 拍照
  Future<void> doCamera() async {
    try {
      if(Platform.isAndroid) {
        final PermissionRequestResult cameraResult =
            await PermissionUtils.requestPermissionsWithTip([Permission.camera]);
        if (cameraResult != PermissionRequestResult.granted) {
          if (cameraResult == PermissionRequestResult.denied) {
            showTipDialog('camera');
          }
          return;
        }
      } else if (Platform.isIOS) {
        try {
          final PermissionRequestResult cameraResult =
              await PermissionUtils.requestPermissionsWithTip(
                  [Permission.camera]);
          if (cameraResult != PermissionRequestResult.granted) {
            if (cameraResult == PermissionRequestResult.denied) {
              showTipDialog('camera');
            }
            return;
          }
        } catch (e) {
          LogUtil().logE(tag: TAG, msg: 'ios获取相机权限失败，原因：$e');
        }
        try {
          final PermissionRequestResult imageResult =
              await PermissionUtils.requestPermissionsWithTip(
                  [Permission.photosAddOnly]);
          LogUtil().logE(tag: TAG, msg: 'ios拍照时获取相册权限：$imageResult');
        } catch (e) {
          LogUtil().logE(tag: TAG, msg: 'ios拍照时获取相册权限失败，原因：$e');
        }
      }
      // 调用相机
      final XFile? photo = await imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
      );
      handleSelectedImage(photo);
    } catch (e) {
      showTipDialog('camera');
      LogUtil().logE(tag: TAG, msg: '去拍照失败，原因：$e');
    }
  }

  // 从相册选择图片
  Future<void> doChoosePhoto() async {
    try {
      Permission permission;
      if (Platform.isAndroid) {
        final androidInfo = await DeviceInfoPlugin().androidInfo;
        final sdkInt = androidInfo.version.sdkInt;
        // Android 12（API 32）及以下用Permission.storage，Android 13+（API 33+）用Permission.photos
        permission = sdkInt <= 32 ? Permission.storage : Permission.photos;
        final PermissionRequestResult photoResult =
            await PermissionUtils.requestPermissionsWithTip([permission]);
        if (photoResult == PermissionRequestResult.granted) {
          doPickImage();
        } else if (photoResult == PermissionRequestResult.denied) {
          showTipDialog('photo');
        }
      } else if (Platform.isIOS) {
        doPickImage();
      }
    } catch (e) {
      ToastUtil.showToast('从相册选择图片失败');
      LogUtil().logE(tag: TAG, msg: '从相册选择图片失败，原因：$e');
    }
  }

  // 执行选择图片
  Future<void> doPickImage() async {
    try {
      final XFile? photo = await imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      handleSelectedImage(photo);
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '执行选择图片失败，原因：$e');
    }
  }

  // 处理选择的图片
  Future<void> handleSelectedImage(XFile? photo) async {
    try {
      if (photo == null) {
        return;
      }
      final int patientId = await _getCurrentPatientId();
      if (patientId <= 0) {
        return;
      }
      final String perUserKey = _avatarKeyForPatientId(patientId);
      final String urlKey = _avatarUrlKeyForPatientId(patientId);
      final File photoFile = File(photo.path);
      File? cropFile = await _cropImg(photoFile.path);
      if (cropFile == null) {
        return;
      }
      EasyLoading.show(status: '上传中...');
      final String? fileUrl = await _uploadAvatarFile(cropFile.path);
      if (fileUrl == null || fileUrl.isEmpty) {
        EasyLoading.dismiss();
        ToastUtil.showToast('图片上传失败');
        return;
      }
      final bool saved = await _savePatientAvatarUrl(patientId, fileUrl);
      EasyLoading.dismiss();
      if (!saved) {
        return;
      }
      String filePath = await LocalStorage.get(perUserKey) ?? '';
      if (filePath.isNotEmpty) {
        final File avatarFile = File(filePath);
        if (avatarFile.existsSync()) {
          await avatarFile.delete();
        }
      }
      state.avatarPath = cropFile.path;
      update();
      await LocalStorage.save(perUserKey, cropFile.path);
      await LocalStorage.save(urlKey, fileUrl);
    } catch (e) {
      EasyLoading.dismiss();
      LogUtil().logE(tag: TAG, msg: '处理头像失败，原因：$e');
    }
  }

  Future<String?> _uploadAvatarFile(String path) async {
    final String name = path.split(Platform.pathSeparator).last;
    final dio.FormData formData = dio.FormData.fromMap({
      'file': await dio.MultipartFile.fromFile(
        path,
        filename: name.isNotEmpty ? name : 'avatar.jpg',
      ),
    });
    final ResultBean ret =
        await HttpManager().upload(CommonNetUrl.fileUpload, formData: formData);
    if (!ret.isSuccess()) {
      return null;
    }
    return _parseFileUploadUrl(ret.content);
  }

  String? _parseFileUploadUrl(dynamic content) {
    if (content == null) {
      return null;
    }
    if (content is String) {
      final String s = content.trim();
      return s.isEmpty ? null : s;
    }
    if (content is Map) {
      final dynamic data = content['data'];
      if (data is String) {
        final String s = data.trim();
        if (s.isNotEmpty) {
          return s;
        }
      }
      if (data is Map) {
        final dynamic u = data['url'] ?? data['fileUrl'] ?? data['path'];
        if (u != null) {
          return u.toString();
        }
      }
      final dynamic u =
          content['url'] ?? content['fileUrl'] ?? content['path'];
      if (u != null) {
        return u.toString();
      }
    }
    return null;
  }

  Future<bool> _savePatientAvatarUrl(int patientId, String ecareAvatar) async {
    HSPatientModelData? patient = await DBUtil().getSinglePatient();
    String patientId = '${patient?.patientId ?? ''}';
    Map<String,dynamic> params = {};
    params['patientName'] = patient?.patientName;
    params['patientId'] = patientId;
    params['mobile'] = patient?.mobile;
    params['sex'] = patient?.sex;
    params['ecareAvatar'] = ecareAvatar;
    final ResultBean ret = await HttpManager()
        .post(CommonNetUrl.modifyPatientInfo, params: params);
    if (ret.isSuccess()) {
      ToastUtil.showToast('保存成功');
      return true;
    }
    ToastUtil.showToast(ret.message ?? '保存失败');
    return false;
  }

  ///头像裁剪
  Future<File?> _cropImg(String imgPath) async {
    try {
      final CroppedFile? croppedFile = await ImageCropper().cropImage(
        sourcePath: imgPath,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: '',
            toolbarColor: Colors.white,
            cropStyle: CropStyle.circle,
            initAspectRatio: CropAspectRatioPreset.square,
            lockAspectRatio: true,
            hideBottomControls: true,
            cropFrameColor: Colors.transparent,
            showCropGrid: false,
            aspectRatioPresets: [
              CropAspectRatioPreset.square,
              CropAspectRatioPreset.original,
            ],
          ),
          IOSUiSettings(
            title: '',
            aspectRatioLockEnabled: true,
            resetAspectRatioEnabled: false,
            cropStyle: CropStyle.circle,
            aspectRatioPresets: [
              CropAspectRatioPreset.square,
              CropAspectRatioPreset.original,
            ],
          ),
        ],
        compressQuality: 80,
      );

      if (croppedFile != null) {
        return File(croppedFile.path);
      }
      return null;
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '头像裁剪失败，原因：$e');
      return null;
    }
  }

  void showTipDialog(String type) {
    final kind = type == 'camera'
        ? PermissionSettingsKind.camera
        : PermissionSettingsKind.photos;
    unawaited(PermissionUtils.promptGoToSettingsFor(kind));
  }
}
