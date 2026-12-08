import 'dart:convert';

import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/upload_lipid_entity.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';
import 'package:flutter/material.dart';

import 'add_blood_lipid_state.dart';

class AddBloodLipidLogic extends BaseGetxController {
  final AddBloodLipidState state = AddBloodLipidState();

  late TextEditingController tcController;
  late TextEditingController tgController;
  late TextEditingController hdlController;
  late TextEditingController ldlController;
  late FocusNode tcFocusNode;
  late FocusNode tgFocusNode;
  late FocusNode hdlFocusNode;
  late FocusNode ldlFocusNode;

  @override
  void onInit() {
    super.onInit();
    tcFocusNode = FocusNode();
    tgFocusNode = FocusNode();
    hdlFocusNode = FocusNode();
    ldlFocusNode = FocusNode();
    tcController = TextEditingController(text: '');
    tgController = TextEditingController(text: '');
    hdlController = TextEditingController(text: '');
    ldlController = TextEditingController(text: '');
    tcController.addListener((){
      String tcValue = tcController.text.trim().toString();
      String hdlValue = hdlController.text.trim().toString();
      if(tcValue.isNotEmpty && hdlValue.isNotEmpty) {
        double tcDoubleValue = double.parse(tcValue);
        double hdlDoubleValue = double.parse(hdlValue);
        state.tcHDLValue = (tcDoubleValue / hdlDoubleValue).toDouble().toStringAsFixed(2);
      } else {
        state.tcHDLValue = '自动计算';
      }
      update();
    });
    hdlController.addListener((){
      String tcValue = tcController.text.trim().toString();
      String hdlValue = hdlController.text.trim().toString();
      if(tcValue.isNotEmpty && hdlValue.isNotEmpty) {
        double tcDoubleValue = double.parse(tcValue);
        double hdlDoubleValue = double.parse(hdlValue);
        state.tcHDLValue = (tcDoubleValue / hdlDoubleValue).toDouble().toStringAsFixed(2);
      } else {
        state.tcHDLValue = '自动计算';
      }
      update();
    });
  }

  @override
  void onClose() {
    tcFocusNode.dispose();
    tgFocusNode.dispose();
    hdlFocusNode.dispose();
    ldlFocusNode.dispose();
    tcController.dispose();
    tgController.dispose();
    hdlController.dispose();
    ldlController.dispose();
    super.onClose();
  }

  @override
  void onReady() {
    super.onReady();
    state.measureTime = MyDateUtil.formatyDateMdHmss(DateTime.now());
    update();
    _loadPatientInfo();
    _getBindDevice();
  }

  Future<void> _getBindDevice() async {
    List<BindDeviceData> deviceList = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_ANALYZER);
    if(deviceList.isNotEmpty) {
      state.device = deviceList[0];
    }
  }

  Future<void> _loadPatientInfo() async {
    state.patient = await DBUtil().getSinglePatient();
  }

  //保存血脂数据
  Future<void> saveBloodLipid() async {
    String tcValue = tcController.text.trim().toString();
    String tgValue = tgController.text.trim().toString();
    String hdlValue = hdlController.text.trim().toString();
    String ldlValue = ldlController.text.trim().toString();
    if (tcValue.isEmpty) {
      ToastUtil.showToast('请输入总胆固醇');
      return;
    }
    if (tgValue.isEmpty) {
      ToastUtil.showToast('请输入甘油三酯');
      return;
    }
    if (hdlValue.isEmpty) {
      ToastUtil.showToast('请输入高密度胆固醇');
      return;
    }
    if (ldlValue.isEmpty) {
      ToastUtil.showToast('请输入低密度胆固醇');
      return;
    }
    if (state.measureTime.isEmpty) {
      ToastUtil.showToast('请选择测量时间');
      return;
    }

    bool tcCorrect = _checkTCValue(tcValue);
    if(!tcCorrect) {
      ToastUtil.showToast('总胆固醇值超出范围,请重新输入!');
      return;
    }

    bool tgCorrect = _checkTGValue(tgValue);
    if(!tgCorrect) {
      ToastUtil.showToast('甘油三酯值超出范围,请重新输入!');
      return;
    }

    bool hdlCorrect = _checkHDLValue(hdlValue);
    if(!hdlCorrect) {
      ToastUtil.showToast('高密度胆固醇值超出范围,请重新输入!');
      return;
    }

    bool ldlCorrect = _checkLDLValue(ldlValue);
    if(!ldlCorrect) {
      ToastUtil.showToast('低密度胆固醇值超出范围,请重新输入!');
      return;
    }

    double tcDoubleValue = double.parse(tcValue);
    double tgDoubleValue = double.parse(tgValue);
    double hdlDoubleValue = double.parse(hdlValue);
    double ldlDoubleValue = double.parse(ldlValue);
    double tcHdlC = double.parse((tcDoubleValue / hdlDoubleValue).toDouble().toStringAsFixed(2));

    BloodLipidRecordData lipidRecordData = BloodLipidRecordData(
      patientId: state.patient?.patientId ?? -1,
      measureTime: state.measureTime,
      isQc: false,
      dataSource: 1,
      mTc: tcDoubleValue,
      mTg: tgDoubleValue,
      mHdlC: hdlDoubleValue,
      mLdlC: ldlDoubleValue,
      mTcHdlC: tcHdlC,
      deviceSN: state.device?.deviceSN,
      equipmentType: state.device?.equipmentType,
      needUpload: true,
    );
    await DBUtil().insertBloodLipidRecord(lipidRecordData.toCompanion(false));
    ToastUtil.showToast('保存成功');
    state.saveDataSuccess = true;
    update();
    EventBus().emit(EventBusName.ADD_BLOOD_LIPID_REFRESH_PAGE,lipidRecordData);

    //上传血脂数据
    if(await NetUtils.isNetWorkConnected()) {
      List<UploadLipidEntity> uploadList = [];
      UploadLipidEntity uploadEntity = UploadLipidEntity();
      uploadEntity.patientId = (state.patient?.patientId ?? -1) == -1 ? null : '${state.patient?.patientId}';
      uploadEntity.measureTime = lipidRecordData.measureTime;
      uploadEntity.tc = lipidRecordData.mTc;
      uploadEntity.tg = lipidRecordData.mTg;
      uploadEntity.hdlC = lipidRecordData.mHdlC;
      uploadEntity.ldlC = lipidRecordData.mLdlC;
      uploadEntity.tcHdlC = lipidRecordData.mTcHdlC;
      uploadEntity.equipmentSn = lipidRecordData.deviceSN;
      uploadEntity.equipmentType = lipidRecordData.equipmentType;
      uploadEntity.dataSource = lipidRecordData.dataSource;
      uploadEntity.remark = '';
      uploadList.add(uploadEntity);
      HttpManager().post(CommonNetUrl.uploadBloodLipid, params: json.encode(uploadList));
    }
  }

  bool _checkTCValue(String tcValue) {
    //判断输入的内容是否正确
    bool correct = false;
    String trimmedInput = tcValue.trim().toLowerCase();

    try {
      double value = double.parse(trimmedInput);
      if(AnalyzerValue.TC_MIN <= value && value <= AnalyzerValue.TC_MAX) {
        correct = true;
      }
    } catch (e) {
      correct = false;
    }

    if (trimmedInput == 'lo' || trimmedInput == 'hi') {
      correct = true;
    }
    return correct;
  }

  bool _checkTGValue(String tcValue) {
    //判断输入的内容是否正确
    bool correct = false;
    String trimmedInput = tcValue.trim().toLowerCase();
    try {
      double value = double.parse(trimmedInput);
      if(AnalyzerValue.TG_MIN <= value && value <= AnalyzerValue.TG_MAX) {
        correct = true;
      }
    } catch (e) {
      correct = false;
    }

    if (trimmedInput == 'lo' || trimmedInput == 'hi') {
      correct = true;
    }

    return correct;
  }

  bool _checkHDLValue(String tcValue) {
    //判断输入的内容是否正确
    bool correct = false;
    String trimmedInput = tcValue.trim().toLowerCase();
    try {
      double value = double.parse(trimmedInput);
      if(AnalyzerValue.HDL_MIN <= value && value <= AnalyzerValue.HDL_MAX) {
        correct = true;
      }
    } catch (e) {
      correct = false;
    }

    if (trimmedInput == 'lo' || trimmedInput == 'hi') {
      correct = true;
    }
    return correct;
  }
  bool _checkLDLValue(String tcValue) {
    //判断输入的内容是否正确
    bool correct = false;
    String trimmedInput = tcValue.trim().toLowerCase();

    try {
      double value = double.parse(trimmedInput);
      if(value > 0) {
        correct = true;
      }
    } catch (e) {
      correct = false;
    }

    if (trimmedInput == 'lo' || trimmedInput == 'hi') {
      correct = true;
    }

    return correct;
  }


}
