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
import 'package:ecare_health_flutter/entity/upload_ketone_entity.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';
import 'package:flutter/material.dart';

import 'add_ketone_state.dart';

class AddKetoneLogic extends BaseGetxController {
  final AddKetoneState state = AddKetoneState();

  late TextEditingController ketoneController;
  late FocusNode ketoneFocusNode;

  @override
  void onInit() {
    super.onInit();
    ketoneFocusNode = FocusNode();
    ketoneController = TextEditingController(text: '');
  }

  @override
  void onClose() {
    ketoneFocusNode.dispose();
    ketoneController.dispose();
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

  //保存血酮数据
  Future<void> saveBloodLipid() async {
    String ketoneValue = ketoneController.text.trim().toString();
    if (ketoneValue.isEmpty) {
      ToastUtil.showToast('请输入血酮值');
      return;
    }

    if (state.measureTime.isEmpty) {
      ToastUtil.showToast('请选择测量时间');
      return;
    }

    //判断输入的内容是否正确
    bool correct = false;
    String trimmedInput = ketoneValue.trim().toLowerCase();

    try {
      double value = double.parse(trimmedInput);
      if(value >= 0 && value <= 8.0) {
        correct = true;
      }
    } catch (e) {
      correct = false;
    }

    if (trimmedInput == 'lo' || trimmedInput == 'hi') {
      correct = true;
    }

    if(!correct) {
      ToastUtil.showToast('血酮值超出范围,请重新输入!');
      return;
    }

    double ketoneDoubleValue;
    if(trimmedInput == 'lo') {
      ketoneDoubleValue = AnalyzerValue.GLUCOSE_KETONE_MEASURE_LO;
    } else if(trimmedInput == 'hi') {
      ketoneDoubleValue = AnalyzerValue.GLUCOSE_KETONE_MEASURE_HI;
    } else {
      ketoneDoubleValue = double.parse(ketoneValue);
    }

    KetoneRecordData ketoneRecordData = KetoneRecordData(
      measureTime: state.measureTime,
      dataSource: 1,
      value: ketoneDoubleValue,
      patientId: state.patient?.patientId ?? -1,
      deviceSN: state.device?.deviceSN,
      equipmentType: state.device?.equipmentType,
      needUpload: true,
    );
    await DBUtil().insertKetoneRecord(ketoneRecordData.toCompanion(false));
    ToastUtil.showToast('保存成功');
    state.saveDataSuccess = true;
    update();
    EventBus().emit(EventBusName.ADD_KETONE_REFRESH_PAGE,ketoneRecordData);

    //上传血酮数据
    if(await NetUtils.isNetWorkConnected()) {
      List<UploadKetoneEntity> uploadList = [];
      UploadKetoneEntity uploadEntity = UploadKetoneEntity();
      uploadEntity.patientId = (state.patient?.patientId ?? -1) == -1 ? null : '${state.patient?.patientId}';
      uploadEntity.measureTime = ketoneRecordData.measureTime;
      uploadEntity.measureValue = '${ketoneRecordData.value}';
      uploadEntity.equipmentSn = ketoneRecordData.deviceSN;
      uploadEntity.equipmentType = ketoneRecordData.equipmentType;
      uploadEntity.dataSource = ketoneRecordData.dataSource;
      uploadEntity.remark = '';
      uploadList.add(uploadEntity);
      HttpManager().post(CommonNetUrl.uploadBloodKetone, params: json.encode(uploadList));
    }
  }
}
