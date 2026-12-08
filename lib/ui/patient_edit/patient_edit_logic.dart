import 'dart:io';

import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/patient_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/device_operator_utils.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';
import 'package:drift/drift.dart' as drift;

import 'patient_edit_state.dart';

class PatientEditLogic extends GetxController {
  static const String TAG = 'CodeLoginLogic';

  final PatientEditState state = PatientEditState();

  @override
  void onInit() {
    super.onInit();
    state.pageSource = Get.arguments ?? 0;

    state.nameController = TextEditingController(text: '');
    state.nameFocusNode = FocusNode();
    state.bedNumController = TextEditingController(text: '');
    state.bedNumFocusNode = FocusNode();
    state.identifyController = TextEditingController(text: '');
    state.identifyFocusNode = FocusNode();

    state.nameFocusNode.addListener((){
      update();
    });
    state.bedNumFocusNode.addListener(() {
      update();
    });
    state.identifyFocusNode.addListener(() {
      update();
    });
  }

  @override
  void onReady() async {
    super.onReady();
    state.patient = await DBUtil().getSinglePatient();
    state.patientName = state.patient?.patientName ?? '';
    state.mobile = state.patient?.mobile ?? '';

    if(state.pageSource == 1) { //扫码加入医生科室
      state.joinParams = Get.parameters;
      state.hospitalId = state.joinParams['hospitalId'] ?? '';
      state.hospitalName = state.joinParams['hospitalName'] ?? '';
      state.deptId = state.joinParams['deptId'] ?? '';
      state.deptName = state.joinParams['deptName'] ?? '';
      state.doctorId = state.joinParams['doctorId'] ?? '';
      state.doctorName = state.joinParams['doctorName'] ?? '';
      state.codeType = state.joinParams['codeType'] ?? '';
    } else if(state.pageSource == 0) {
      state.bedNum = state.patient?.bedNum ?? '';
      state.hospitalName = state.patient?.hospitalName ?? '';
      state.deptName = state.patient?.deptName ?? '';
      state.identifyCode = state.patient?.identificationCode ?? '';
      state.sex = state.patient?.sex ?? '2';
      state.sexText = _parsePatientSex(state.sex);

      _getPatientInfo();
      int initialIndex = state.sexList.indexWhere((sexText) => sexText == _parsePatientSex(state.sex));
      state.selectSexIndex = initialIndex;
    }

    state.nameController.text = state.patientName;
    state.bedNumController.text = state.bedNum;
    state.identifyController.text = state.identifyCode;

    update();

  }

  @override
  void onClose() {
    state.nameFocusNode.dispose();
    state.bedNumFocusNode.dispose();
    state.identifyFocusNode.dispose();
    state.nameController.dispose();
    state.bedNumController.dispose();
    state.identifyController.dispose();
    super.onClose();
  }

  //退出登录
  void logout() async {
    if(await NetUtils.isNetWorkConnected()) {
      ResultBean ret = await HttpManager().post(CommonNetUrl.logout,params: {'patientId': state.patient?.patientId});
      if(ret.isSuccess()) {
        await LogOut.logOut();
        await _clearData();
        HSPatientModelCompanion? companion = state.patient?.copyWith(patientId: -1,
            patientName: '', cgmSn:'', cgmStartTime:'',mobile: drift.Value(''),
            sex: drift.Value('2'), sensorType: drift.Value(0), cgmStudyStatus: 0).toCompanion(false);
        if(companion!= null) {
          await DBUtil().insertPatientData(companion);
        }
        //通知我的界面刷新
        EventBus().emit(EventBusName.REFRESH_LOGIN_INFO, [0]);
        //通知数据界面刷新患者信息
        EventBus().emit(EventBusName.REFRESH_GLU_LOGININFO, [0]);
        //同时AI助手界面刷新
        EventBus().emit(EventBusName.LOGIN_REFRESH_AI_HEALTH, [0]);
        EventBus().emit(EventBusName.LOGIN_REFRESH_ASSISTANT, EventArgs.LOGOUT_ARG);
        ToastUtil.showToast('退出登录成功');
        Get.back();
      } else {
        ToastUtil.showToast('退出登录失败');
      }
    } else {
      ToastUtil.showToast('当前无网络，请检查网络连接');
    }
  }

  //注销
  void deleteAccount() async {
    if(await NetUtils.isNetWorkConnected()) {
      ResultBean ret = await HttpManager().post(CommonNetUrl.deleteAccount,params: {'patientId': state.patient?.patientId,'mobile':state.patient?.mobile});
      if(ret.isSuccess()) {
        List<BindDeviceData> deviceList = await DBUtil().getBindDeviceList(status: '1');
        for(var device in deviceList) {
          if(device.categoryType == DeviceCategoryType.DEVICE_CGM) {
            await DeviceOperatorUtils.deleteCGMDevice(device);
          } else if(device.categoryType == DeviceCategoryType.DEVICE_PUMP) {
            await DeviceOperatorUtils.deletePumpDevice(device);
          } else if(device.categoryType == DeviceCategoryType.DEVICE_ANALYZER) {
            await DeviceOperatorUtils.deleteAnalyzerDevice(device);
          }
        }
        await DBUtil().clearAllTables();
        //通知我的设备界面刷新
        EventBus().emit(EventBusName.REFRESH_MY_DEVICE);
        //通知数据界面刷新,显示胰岛素泵Tab
        EventBus().emit(EventBusName.REFRESH_DATA_PAGE);
        if(Get.isDialogOpen!) {
          Get.back();
        }
        await LogOut.logOut();
        await _clearData();
        HSPatientModelCompanion? companion = state.patient?.copyWith(patientId: -1,
            patientName: '', cgmSn:'', cgmStartTime:'',mobile: drift.Value(''),
            sex: drift.Value('2'), sensorType: drift.Value(0), cgmStudyStatus: 0).toCompanion(false);
        if(companion!= null) {
          await DBUtil().insertPatientData(companion);
        }
        //通知我的界面刷新
        EventBus().emit(EventBusName.REFRESH_LOGIN_INFO, [0]);
        //通知数据界面刷新患者信息
        EventBus().emit(EventBusName.REFRESH_GLU_LOGININFO, [0]);
        ToastUtil.showToast('注销成功');
        Get.back();
      } else {
        ToastUtil.showToast('注销失败');
      }
    } else {
      ToastUtil.showToast('当前无网络，请检查网络连接');
    }
  }


  //修改患者信息
  Future modifyPatientInfo() async {
    String name = state.nameController.text.trim().toString();
    if(name.isEmpty) {
      ToastUtil.showToast('请输入昵称');
      return;
    }
    String patientId = '${state.patient?.patientId ?? ''}';
    Map<String,dynamic> params = {};
    params['patientName'] = name;
    params['patientId'] = patientId;
    params['mobile'] = state.mobile;
    params['sex'] = state.sex;

    if(state.codeType == '1') {
      Map<String,dynamic> innerHospitalInfo = {};
      String bedNum = state.bedNumController.text.trim().toString();
      innerHospitalInfo['innerBedNum'] = bedNum;
      params['innerHospitalInfo'] = innerHospitalInfo;
    } else if(state.codeType == '2') {
      Map<String,dynamic> innerHospitalInfo = {};
      String identifyCode = state.identifyController.text.trim().toString();
      innerHospitalInfo['innerIdentificationCode'] = identifyCode;
      params['innerHospitalInfo'] = innerHospitalInfo;
    }

    ResultBean ret = await HttpManager().post(CommonNetUrl.modifyPatientInfo,params: params);
    if(ret.isSuccess()) {
      ToastUtil.showToast('保存成功');
      HSPatientModelData? patientModelData;
      if(state.codeType == '1') {
        String bedNum = state.bedNumController.text.trim().toString();
        patientModelData = state.patient?.copyWith(patientName: name, bedNum: drift.Value(bedNum), sex: drift.Value(state.sex));
      } else if(state.codeType == '2') {
        String identifyCode = state.identifyController.text.trim().toString();
        patientModelData = state.patient?.copyWith(patientName: name, identificationCode: drift.Value(identifyCode), sex: drift.Value(state.sex));
      } else {
        patientModelData = state.patient?.copyWith(patientName: name, sex: drift.Value(state.sex));
      }
      HSPatientModelCompanion? companion = patientModelData?.toCompanion(false);
      if(companion!= null) {
        await DBUtil().insertPatientData(companion);
      }
      state.patient = patientModelData ?? state.patient;

      // 同步昵称/性别等到 AI 侧用户资料（失败不影响主流程）
      await HttpRequestManager().updateAiUserBasicInfo(
        aiUserId: state.patient?.aiUserId,
        name: name,
        phone: state.mobile,
        sex: state.sex,
      );

      //通知我的界面刷新
      EventBus().emit(EventBusName.REFRESH_LOGIN_INFO, [0]);
      //通知数据界面刷新患者信息
      EventBus().emit(EventBusName.REFRESH_GLU_LOGININFO, [0]);
      Get.back();
    } else {
      ToastUtil.showToast(ret.message ?? '保存失败');
    }
  }

  //绑定医生
  Future<void> bindDoctor() async {
    EasyLoading.show();
    String name = state.nameController.text.trim().toString();
    String bedNum = state.bedNumController.text.trim().toString();
    String identifyCode = state.identifyController.text.trim().toString();
    Map<String,dynamic> params = {};
    params['patientName'] = name;
    params['mobile'] = state.mobile;
    if(state.patient?.patientId != -1) {
      params['patientId'] = '${state.patient?.patientId}';
    }
    try {
      int deptId = int.parse(state.deptId);
      int hospitalId = int.parse(state.hospitalId);
      int doctorId = int.parse(state.doctorId ?? '0');

      params['innerDeptId'] = deptId;
      params['innerHospitalId'] = hospitalId;
      params['innerDoctorId'] = doctorId;
    } catch(e) {
      params['innerDeptId'] = state.deptId;
      params['innerHospitalId'] = state.hospitalId;
      params['innerDoctorId'] = state.doctorId;
      LogUtil().logE(tag: TAG, msg: 'parse id error ex = ${e.toString()}');
    }

    params['innerDeptName'] = state.deptName;
    params['innerHospitalName'] = state.hospitalName;
    params['innerDoctorName'] = state.doctorName;

    if(state.codeType == '1') {
      params['innerBedNum'] = bedNum;
      params['innerDeptType'] = 1; //住院
    } else if(state.codeType == '2') {
      params['innerIdentificationCode'] = identifyCode;
      params['innerDeptType'] = 2; //门诊
    }
    ResultBean ret = await HttpManager().post(CommonNetUrl.bindDoctor, params: params);
    if(ret.isSuccess()) {
      EasyLoading.dismiss();
      ToastUtil.showToast('加入成功');
      await LocalStorage.save(LocalStorageKey.CODE_TYPE, state.codeType);

      HSPatientModelData? patientModelData;
      if(state.codeType == '1') {
        String bedNum = state.bedNumController.text.trim().toString();
        patientModelData = state.patient?.copyWith(patientName: name,
            bedNum: drift.Value(bedNum),
            hospitalId: drift.Value(state.hospitalId),
            hospitalName: drift.Value(state.hospitalName),
            deptId: drift.Value(state.deptId),
            deptName: drift.Value(state.deptName),
            doctorId: drift.Value(int.tryParse(state.doctorId ?? '') ?? 0),
            doctorName: drift.Value(state.doctorName),
        );
      } else if(state.codeType == '2') {
        String identifyCode = state.identifyController.text.trim().toString();
        patientModelData = state.patient?.copyWith(patientName: name,
            identificationCode: drift.Value(identifyCode),
            hospitalId: drift.Value(state.hospitalId),
            hospitalName: drift.Value(state.hospitalName),
            deptId: drift.Value(state.deptId),
            deptName: drift.Value(state.deptName),
            doctorId: drift.Value(int.tryParse(state.doctorId ?? '') ?? 0),
            doctorName: drift.Value(state.doctorName),
        );
      } else {
        patientModelData = state.patient?.copyWith(patientName: name,
          hospitalId: drift.Value(state.hospitalId),
          hospitalName: drift.Value(state.hospitalName),
          deptId: drift.Value(state.deptId),
          deptName: drift.Value(state.deptName),
          doctorId: drift.Value(int.parse(state.doctorId ?? '0')),
          doctorName: drift.Value(state.doctorName),
        );
      }
      HSPatientModelCompanion? companion = patientModelData?.toCompanion(false);
      if(companion!= null) {
        await DBUtil().insertPatientData(companion);
      }
      state.patient = patientModelData ?? state.patient;

      // 同步昵称等到 AI 侧用户资料（失败不影响主流程）
      await HttpRequestManager().updateAiUserBasicInfo(
        aiUserId: state.patient?.aiUserId,
        name: name,
        phone: state.mobile,
        sex: state.patient?.sex ?? state.sex,
      );

      //通知我的界面刷新
      EventBus().emit(EventBusName.REFRESH_LOGIN_INFO, [0]);
      //通知数据界面刷新患者信息
      EventBus().emit(EventBusName.REFRESH_GLU_LOGININFO, [0]);

      Get.back();
    } else {
      EasyLoading.dismiss();
      ToastUtil.showToast('加入失败');
    }
  }

  Future<void> _getPatientInfo() async {
    ResultBean ret = await HttpManager().post(CommonNetUrl.getPatientInfo,params: {'patientId': state.patient?.patientId ?? -1});
    if(ret.isSuccess()) {
      PatientEntity? patient = JsonConvert.fromJsonAsT<PatientEntity>(ret.content);
      state.patientName = patient?.patientName ?? '';
      state.mobile = patient?.mobile ?? '';
      state.bedNum = patient?.innerHospitalInfo?.innerBedNum ??'';
      state.hospitalName = patient?.innerHospitalInfo?.innerHospitalName ??'';
      state.deptName = patient?.innerHospitalInfo?.innerDeptName ??'';
      state.identifyCode = patient?.innerHospitalInfo?.innerIdentificationCode ??'';
      state.sex = patient?.sex ?? '2';
      state.sexText = _parsePatientSex(state.sex);
      state.codeType = '${patient?.innerHospitalInfo?.innerDeptType ?? ''}';

      state.nameController.text = state.patientName;
      state.bedNumController.text = state.bedNum;
      state.identifyController.text = state.identifyCode;
      update();

      await LocalStorage.save(LocalStorageKey.CODE_TYPE, state.codeType);
      //保存患者信息
      await savePatientInfo(patient);
      //通知我的界面刷新
      EventBus().emit(EventBusName.REFRESH_LOGIN_INFO, [0]);
      //通知数据界面, 患者信息更新
      EventBus().emit(EventBusName.REFRESH_GLU_LOGININFO, [0]);
    } else {
      state.codeType = await LocalStorage.get(LocalStorageKey.CODE_TYPE) ?? '';
      update();
    }
  }

  //保存患者信息
  Future savePatientInfo(PatientEntity? patient) async {
    if(patient != null) {
      HSPatientModelCompanion? companion = state.patient?.copyWith(
        patientName: patient.patientName,
        mobile: drift.Value(state.mobile),
        sex: drift.Value(patient.sex ?? '2'),
        birth: drift.Value(patient.birth ?? ''),
        hospitalId: drift.Value('${patient.innerHospitalInfo?.innerHospitalId ?? ''}'),
        hospitalName: drift.Value(patient.innerHospitalInfo?.innerHospitalName ?? ''),
        deptId: drift.Value('${patient.innerHospitalInfo?.innerDeptId ?? ''}'),
        deptName: drift.Value(patient.innerHospitalInfo?.innerDeptName ?? ''),
        doctorId: drift.Value(patient.innerHospitalInfo?.innerDoctorId ?? 0),
        doctorName: drift.Value(patient.innerHospitalInfo?.innerDoctorName ?? ''),
        bedNum: drift.Value(patient.innerHospitalInfo?.innerBedNum ?? ''),
        identificationCode: drift.Value(patient.innerHospitalInfo?.innerIdentificationCode ?? ''),
        diabetesType: drift.Value('${patient.diabetesType ?? ''}'),
      ).toCompanion(false);
      if(companion != null) {
        await DBUtil().insertPatientData(companion);
      }
    }
  }

  //性别显示内容
  String _parsePatientSex(String sex) {
    if(sex.isEmpty) {
      return '请选择';
    } else if(sex == '0') {
      return '男';
    } else if(sex == '1') {
      return '女';
    } else {
      return '请选择';
    }
  }

  void selectSex(String sex) {
    state.sexText = sex;
    if(sex == '男') {
      state.sex = '0';
    } else if(sex == '女') {
      state.sex = '1';
    } else {
      state.sex = '2';
    }
    update();
  }

  Future<void> _clearData() async {
    await _clearAvatarCache();
    //退出登录后清除缓存的报告, 重新获取
    await LocalStorage.save(LocalStorageKey.REPORT_IMAGE_KEY, '');
    await LocalStorage.save(LocalStorageKey.CGM_SN_KEY, '');
    await LocalStorage.save(LocalStorageKey.CGM_DATA_COUNT_KEY, '0');
    await LocalStorage.save(LocalStorageKey.CGM_REPORT_TIME_KEY, '');
    //清除AI Token
    await LocalStorage.save(LocalStorageKey.AI_TOKEN_KEY, '');

    await DBUtil().clearCgmDataDB();
    await _clearBindDevice();
  }

  Future<void> _clearAvatarCache() async {
    final int patientId = state.patient?.patientId ?? -1;
    if (patientId <= 0) {
      return;
    }
    final String avatarPathKey = '${LocalStorageKey.AVATAR_FILE_PATH}_$patientId';
    final String avatarUrlKey = '${LocalStorageKey.AVATAR_URL}_$patientId';
    final String avatarPath = await LocalStorage.get(avatarPathKey) ?? '';
    if (avatarPath.isNotEmpty) {
      final File avatarFile = File(avatarPath);
      if (avatarFile.existsSync()) {
        await avatarFile.delete();
      }
    }
    await LocalStorage.remove(avatarPathKey);
    await LocalStorage.remove(avatarUrlKey);
  }

  Future<void> _clearBindDevice() async {
    List<BindDeviceData> deviceList = await DBUtil().getBindDeviceList();
    BindDeviceData? bindCgmDevice;
    BindDeviceData? bindPumpDevice;
    BindDeviceData? bindAnalyzerDevice;
    for(var device in deviceList) {
      if(device.categoryType == DeviceCategoryType.DEVICE_CGM) {
        bindCgmDevice = device;
      } else if(device.categoryType == DeviceCategoryType.DEVICE_PUMP) {
        bindPumpDevice = device;
      } else if(device.categoryType == DeviceCategoryType.DEVICE_ANALYZER) {
        bindAnalyzerDevice = device;
      }
    }

    if(bindPumpDevice != null) {
      await DeviceOperatorUtils.deletePumpDevice(bindPumpDevice);
    }

    if (bindAnalyzerDevice != null) {
      await DeviceOperatorUtils.deleteAnalyzerDevice(bindAnalyzerDevice);
    }

    if (bindCgmDevice != null) {
      await DeviceOperatorUtils.deleteCGMDevice(bindCgmDevice);
    }
  }

}
