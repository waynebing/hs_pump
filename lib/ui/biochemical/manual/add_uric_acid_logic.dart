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
import 'package:ecare_health_flutter/entity/upload_uric_acid_entity.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';
import 'package:flutter/material.dart';

import 'add_uric_acid_state.dart';

class AddUricAcidLogic extends BaseGetxController {
  final AddUricAcidState state = AddUricAcidState();

  late TextEditingController uricAcidController;
  late FocusNode uricAcidFocusNode;

  @override
  void onInit() {
    super.onInit();
    uricAcidFocusNode = FocusNode();
    uricAcidController = TextEditingController(text: '');
  }

  @override
  void onClose() {
    uricAcidFocusNode.dispose();
    uricAcidController.dispose();
    super.onClose();
  }

  @override
  void onReady() async {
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

  //保存尿酸数据
  Future<void> saveBloodLipid() async {
    String uricAcidValue = uricAcidController.text.trim().toString();
    if (uricAcidValue.isEmpty) {
      ToastUtil.showToast('请输入尿酸值');
      return;
    }

    if (state.measureTime.isEmpty) {
      ToastUtil.showToast('请选择测量时间');
      return;
    }

    double uricAcidDoubleValue = double.parse(uricAcidValue);

    UricAcidRecordData uricAcidRecordData = UricAcidRecordData(
      measureTime: state.measureTime,
      dataSource: 1,
      value: uricAcidDoubleValue,
      patientId: state.patient?.patientId ?? -1,
      isQc: false,
      deviceSN: state.device?.deviceSN,
      equipmentType: state.device?.equipmentType,
      needUpload: true,
    );
    await DBUtil().insertUricAcidRecord(uricAcidRecordData.toCompanion(false));
    ToastUtil.showToast('保存成功');
    state.saveDataSuccess = true;
    update();
    EventBus().emit(EventBusName.ADD_URIC_ACID_REFRESH_PAGE,uricAcidRecordData);

    //上传尿酸数据
    if(await NetUtils.isNetWorkConnected()) {
      List<UploadUricAcidEntity> uploadList = [];
      UploadUricAcidEntity uploadEntity = UploadUricAcidEntity();
      uploadEntity.patientId = (state.patient?.patientId ?? -1) == -1 ? null : '${state.patient?.patientId}';
      uploadEntity.measureTime = uricAcidRecordData.measureTime;
      uploadEntity.measureValue = (uricAcidRecordData.value ?? 0).toInt();
      uploadEntity.equipmentSn = uricAcidRecordData.deviceSN;
      uploadEntity.equipmentType = uricAcidRecordData.equipmentType;
      uploadEntity.dataSource = uricAcidRecordData.dataSource;
      uploadEntity.remark = '';
      uploadList.add(uploadEntity);
      HttpManager().post(CommonNetUrl.uploadUricAcid, params: json.encode(uploadList));
    }
  }
}
