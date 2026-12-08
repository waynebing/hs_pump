import 'dart:async';

import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/ui/index_page/index_logic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';
import 'package:drift/drift.dart' as drift;

import 'hospital_link_models.dart';
import 'hospital_link_state.dart';

class HospitalLinkLogic extends BaseGetxController {
  static const String tag = 'HospitalLinkLogic';
  static const int maxPatientNameLength = 20;
  static const int maxPatientAge = 150;
  static const int maxBedNoLength = 20;
  static const int maxInpatientNoLength = 32;

  final HospitalLinkState state = HospitalLinkState();

  Timer? _hospitalSearchDebounce;
  Timer? _departmentSearchDebounce;

  @override
  void onInit() {
    super.onInit();
    final arguments = Get.arguments;
    if (arguments is HospitalLinkHospital) {
      state.selectedHospital = arguments;
    } else if (arguments is Map) {
      final hospital = arguments['hospital'];
      final department = arguments['department'];
      final formData = arguments['formData'];
      if (hospital is HospitalLinkHospital) {
        state.selectedHospital = hospital;
      }
      if (department is HospitalLinkDepartment) {
        state.selectedDepartment = department;
      }
      if (formData is HospitalLinkFormData) {
        state.formData = formData;
      }
    }
    _syncDepartmentTypeText();
  }

  @override
  void onClose() {
    _hospitalSearchDebounce?.cancel();
    _departmentSearchDebounce?.cancel();
    state.hospitalRefreshController.dispose();
    state.departmentRefreshController.dispose();
    state.hospitalSearchController.dispose();
    state.departmentSearchController.dispose();
    state.mobileController.dispose();
    state.nameController.dispose();
    state.genderController.dispose();
    state.departmentTypeController.dispose();
    state.ageController.dispose();
    state.bedNoController.dispose();
    state.inpatientNoController.dispose();
    super.onClose();
  }

  Future<void> preloadDepartments() async {
    try {
      await state.repository.preload();
    } catch (e) {
      ToastUtil.showToast('获取医院科室失败');
    }
  }

  Future<void> fillPatientInfoIfNeeded() async {
    final patient = await DBUtil().getSinglePatient();
    if (patient == null) {
      return;
    }
    _fillPatientBaseFieldsFromLocal(patient);
    final filledFromAi = await _fillAdmissionFieldsFromAi();
    if (!filledFromAi) {
      _fillAdmissionFieldsFromLocal(patient);
    }
    update();
  }

  Future<void> loadHospitals({required bool refresh}) async {
    if (state.loadingHospitals) {
      return;
    }
    state.loadingHospitals = true;
    state.hospitalSearched =
        state.hospitalSearchController.text.trim().isNotEmpty;
    update();
    try {
      final hospitals = await state.repository.searchHospitals(
        state.hospitalSearchController.text,
      );
      state.hospitals
        ..clear()
        ..addAll(hospitals);
      state.hospitalRefreshController.refreshCompleted();
      state.hospitalRefreshController.loadNoData();
    } catch (e) {
      state.hospitalRefreshController.refreshFailed();
      ToastUtil.showToast('获取医院失败');
    } finally {
      state.loadingHospitals = false;
      update();
    }
  }

  Future<void> loadMoreHospitals() async {
    state.hospitalRefreshController.loadNoData();
  }

  void searchHospitals(String _) {
    _hospitalSearchDebounce?.cancel();
    _hospitalSearchDebounce = Timer(const Duration(milliseconds: 300), () {
      loadHospitals(refresh: true);
    });
  }

  void selectHospital(HospitalLinkHospital hospital) {
    state.selectedHospital = hospital;
    state.departmentSearchController.clear();
    state.departments.clear();
    state.departmentSearched = false;
    Get.toNamed(Routes.HOSPITAL_LINK_DEPARTMENT_PAGE, arguments: hospital);
  }

  Future<void> loadDepartments({required bool refresh}) async {
    final hospital = state.selectedHospital;
    if (hospital == null || state.loadingDepartments) {
      return;
    }
    state.loadingDepartments = true;
    state.departmentSearched =
        state.departmentSearchController.text.trim().isNotEmpty;
    update();
    try {
      final departments = await state.repository.searchDepartments(
        hospitalId: hospital.id,
        keyword: state.departmentSearchController.text,
      );
      state.departments
        ..clear()
        ..addAll(departments);
      state.departmentRefreshController.refreshCompleted();
      state.departmentRefreshController.loadNoData();
    } catch (e) {
      state.departmentRefreshController.refreshFailed();
      ToastUtil.showToast('获取科室失败');
    } finally {
      state.loadingDepartments = false;
      update();
    }
  }

  Future<void> loadMoreDepartments() async {
    state.departmentRefreshController.loadNoData();
  }

  void searchDepartments(String _) {
    _departmentSearchDebounce?.cancel();
    _departmentSearchDebounce = Timer(const Duration(milliseconds: 300), () {
      loadDepartments(refresh: true);
    });
  }

  void selectDepartment(HospitalLinkDepartment department) {
    final hospital = state.selectedHospital;
    if (hospital == null) {
      return;
    }
    state.selectedDepartment = department;
    _syncDepartmentTypeText();
    Get.toNamed(
      Routes.HOSPITAL_LINK_FORM_PAGE,
      arguments: {
        'hospital': hospital,
        'department': department,
      },
    );
  }

  Future<void> submitLinkForm() async {
    final hospital = state.selectedHospital;
    final department = state.selectedDepartment;
    final name = state.nameController.text.trim();
    if (hospital == null || department == null) {
      ToastUtil.showToast('请选择医院和科室');
      return;
    }
    if (name.isEmpty) {
      ToastUtil.showToast('请输入患者姓名');
      return;
    }
    if (name.length > maxPatientNameLength) {
      ToastUtil.showToast('患者姓名不能超过$maxPatientNameLength个字符');
      return;
    }
    final patient = await DBUtil().getSinglePatient();
    if (patient == null || patient.patientId == -1) {
      ToastUtil.showToast('请先登录');
      return;
    }
    final mobile = (patient.mobile ?? '').trim();
    state.mobileController.text = mobile;
    if (mobile.isEmpty) {
      ToastUtil.showToast('请输入患者手机号');
      return;
    }
    if (!RegExp(r'^\d{11}$').hasMatch(mobile)) {
      ToastUtil.showToast('请输入正确的手机号');
      return;
    }
    final innerDeptType = _mapInnerDeptType(department.node.departmentType);
    if (innerDeptType == null) {
      if (department.node.departmentType == 2) {
        ToastUtil.showToast('暂不支持社区类型科室关联');
      } else {
        ToastUtil.showToast('科室缺少部门类型，请重新选择');
      }
      return;
    }
    final ageText = state.ageController.text.trim();
    final patientAge = ageText.isEmpty ? null : int.tryParse(ageText);
    if (patientAge != null && (patientAge < 0 || patientAge > maxPatientAge)) {
      ToastUtil.showToast('年龄请输入0-$maxPatientAge的整数');
      return;
    }
    if (ageText.isNotEmpty && patientAge == null) {
      ToastUtil.showToast('年龄请输入0-$maxPatientAge的整数');
      return;
    }
    final patientSex = _patientSexValue(state.genderController.text.trim());
    if (state.genderController.text.trim().isNotEmpty && patientSex == null) {
      ToastUtil.showToast('性别请填写男或女');
      return;
    }
    final bedNo = state.bedNoController.text.trim();
    if (bedNo.length > maxBedNoLength) {
      ToastUtil.showToast('床号不能超过$maxBedNoLength个字符');
      return;
    }
    final inpatientNo = state.inpatientNoController.text.trim();
    if (inpatientNo.length > maxInpatientNoLength) {
      ToastUtil.showToast('住院号不能超过$maxInpatientNoLength个字符');
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    final formData = HospitalLinkFormData(
      hospital: hospital,
      department: department,
      mobile: mobile,
      name: name,
      gender: state.genderController.text.trim(),
      age: state.ageController.text.trim(),
      bedNo: bedNo,
      inpatientNo: inpatientNo,
    );

    final params = <String, dynamic>{
      'patientId': '${patient.patientId}',
      'patientName': name,
      'mobile': mobile,
      'innerHospitalId': _idParam(hospital.id),
      'innerHospitalName': hospital.name,
      'innerDeptId': _idParam(department.id),
      'innerDeptName': department.name,
      'innerDeptType': innerDeptType,
    };
    if (patientSex != null) {
      params['patientSex'] = patientSex;
    }
    if (patientAge != null) {
      params['patientAge'] = patientAge;
    }
    if (formData.bedNo.isNotEmpty) {
      params['innerBedNum'] = formData.bedNo;
    }
    if (formData.inpatientNo.isNotEmpty) {
      params['innerHospitalizedNum'] = formData.inpatientNo;
    }

    EasyLoading.show();
    late final ResultBean ret;
    try {
      ret = await HttpManager().post(
        CommonNetUrl.bindDoctorV2,
        params: params,
      );
    } finally {
      EasyLoading.dismiss();
    }
    if (!ret.isSuccess()) {
      ToastUtil.showToast(ret.message ?? '关联失败');
      return;
    }

    state.formData = formData;
    LogUtil().logI(tag: tag, msg: 'hospital link bind ok, call AI sync');
    final aiSynced = await _syncHospitalLinkToAi(
      formData: formData,
      patientSex: patientSex,
      patientAge: patientAge,
    );
    LogUtil().logI(
      tag: tag,
      msg: 'hospital link AI sync finished: $aiSynced',
    );
    await _saveLinkedPatientInfo(
      formData: formData,
      innerDeptType: innerDeptType,
      patientSex: patientSex,
      patientAge: patientAge,
    );
    ToastUtil.showToast('关联成功');
    Get.offNamed(
      Routes.HOSPITAL_LINK_SUCCESS_PAGE,
      arguments: {
        'hospital': hospital,
        'department': department,
        'formData': formData,
      },
    );
  }

  void backToMine() {
    if (Get.isRegistered<IndexLogic>()) {
      Get.find<IndexLogic>().onItemTaped(2);
    }
    Get.until((route) => route.settings.name == Routes.INDEX_PAGE);
  }

  String _patientSexText(String sex) {
    if (sex == '0') {
      return '男';
    }
    if (sex == '1') {
      return '女';
    }
    return '';
  }

  String departmentTypeText(int? departmentType) {
    if (departmentType == 0) {
      return '住院';
    }
    if (departmentType == 1) {
      return '门诊';
    }
    if (departmentType == 2) {
      return '社区';
    }
    return '未知';
  }

  void _syncDepartmentTypeText() {
    state.departmentTypeController.text =
        departmentTypeText(state.selectedDepartment?.node.departmentType);
  }

  String? _patientSexValue(String sexText) {
    if (sexText == '男' || sexText == '0') {
      return '0';
    }
    if (sexText == '女' || sexText == '1') {
      return '1';
    }
    return null;
  }

  int? _mapInnerDeptType(int? departmentType) {
    if (departmentType == 0) {
      return 1;
    }
    if (departmentType == 1) {
      return 2;
    }
    return null;
  }

  dynamic _idParam(String id) {
    return int.tryParse(id) ?? id;
  }

  void _fillPatientBaseFieldsFromLocal(dynamic patient) {
    state.mobileController.text = patient.mobile ?? '';
    if (state.nameController.text.trim().isEmpty) {
      state.nameController.text = patient.patientName;
    }
    if (state.genderController.text.trim().isEmpty) {
      state.genderController.text = _patientSexText(patient.sex ?? '2');
    }
    if (state.ageController.text.trim().isEmpty) {
      state.ageController.text = _patientAgeText(patient.age, patient.birth);
    }
  }

  Future<bool> _fillAdmissionFieldsFromAi() async {
    try {
      final ret = await HttpManager().get(
        CommonNetUrl.aiGetUserInfo,
        baseKey: HttpManager.baseAIDioKey,
      );
      if (!ret.isSuccess() || ret.content is! Map) {
        LogUtil().logE(
          tag: tag,
          msg: 'load hospital link from AI failed: ${ret.message}',
        );
        return false;
      }
      final content = ret.content as Map;
      final binding = content['departmentBinding'];
      if (binding is! Map) {
        return false;
      }
      final bedNo = '${binding['bedNo'] ?? ''}'.trim();
      final inpatientNo = '${binding['inpatientNo'] ?? ''}'.trim();
      if (state.bedNoController.text.trim().isEmpty && bedNo.isNotEmpty) {
        state.bedNoController.text = bedNo;
      }
      if (state.inpatientNoController.text.trim().isEmpty &&
          inpatientNo.isNotEmpty) {
        state.inpatientNoController.text = inpatientNo;
      }
      return bedNo.isNotEmpty || inpatientNo.isNotEmpty;
    } catch (e) {
      LogUtil().logE(
        tag: tag,
        msg: 'load hospital link from AI exception: $e',
      );
      return false;
    }
  }

  void _fillAdmissionFieldsFromLocal(dynamic patient) {
    if (state.bedNoController.text.trim().isEmpty) {
      state.bedNoController.text = patient.bedNum ?? '';
    }
    if (state.inpatientNoController.text.trim().isEmpty) {
      state.inpatientNoController.text = patient.hospitalizedNum ?? '';
    }
  }

  Future<void> _saveLinkedPatientInfo({
    required HospitalLinkFormData formData,
    required int innerDeptType,
    required String? patientSex,
    required int? patientAge,
  }) async {
    final patient = await DBUtil().getSinglePatient();
    if (patient == null) {
      return;
    }
    final patientModelData = patient.copyWith(
      patientName: formData.name,
      mobile: drift.Value(formData.mobile),
      sex: patientSex == null
          ? const drift.Value.absent()
          : drift.Value(patientSex),
      age: patientAge == null
          ? const drift.Value.absent()
          : drift.Value(patientAge),
      hospitalId: drift.Value(formData.hospital.id),
      hospitalName: drift.Value(formData.hospital.name),
      deptId: drift.Value(formData.department.id),
      deptName: drift.Value(formData.department.name),
      doctorId: const drift.Value<int?>(null),
      doctorName: const drift.Value(''),
      bedNum: drift.Value(formData.bedNo),
      hospitalizedNum: drift.Value(formData.inpatientNo),
    );
    await DBUtil().insertPatientData(patientModelData.toCompanion(false));
    await LocalStorage.save(LocalStorageKey.CODE_TYPE, '$innerDeptType');
    EventBus().emit(EventBusName.REFRESH_LOGIN_INFO, [0]);
    EventBus().emit(EventBusName.REFRESH_GLU_LOGININFO, [0]);
  }

  Future<bool> _syncHospitalLinkToAi({
    required HospitalLinkFormData formData,
    required String? patientSex,
    required int? patientAge,
  }) async {
    final params = <String, dynamic>{
      'departmentType':
          departmentTypeText(formData.department.node.departmentType),
      'hospital': formData.hospital.name,
      'department': formData.department.name,
      'patientName': formData.name,
      'patientPhone': formData.mobile,
    };
    if (formData.bedNo.isNotEmpty) {
      params['bedNo'] = formData.bedNo;
    }
    if (formData.inpatientNo.isNotEmpty) {
      params['inpatientNo'] = formData.inpatientNo;
    }
    if (patientSex != null) {
      params['gender'] = patientSex;
    }
    if (patientAge != null) {
      params['age'] = patientAge;
    }

    LogUtil().logI(
      tag: tag,
      msg: 'start sync hospital link to AI: $params',
    );
    try {
      final ret = await HttpManager().post(
        CommonNetUrl.aiBindDoctor,
        params: params,
        baseKey: HttpManager.baseAIDioKey,
      );
      if (ret.isSuccess()) {
        LogUtil().logI(tag: tag, msg: 'sync hospital link to AI ok');
        return true;
      }
      LogUtil().logE(
        tag: tag,
        msg: 'sync hospital link to AI failed: ${ret.message}',
      );
    } catch (e) {
      LogUtil().logE(
        tag: tag,
        msg: 'sync hospital link to AI exception: $e',
      );
    }
    return false;
  }

  String _patientAgeText(int? age, String? birth) {
    if (age != null && age > 0) {
      return '$age';
    }
    final birthday = DateTime.tryParse(birth ?? '');
    if (birthday == null) {
      return '';
    }
    final now = DateTime.now();
    var result = now.year - birthday.year;
    if (now.month < birthday.month ||
        (now.month == birthday.month && now.day < birthday.day)) {
      result--;
    }
    return result > 0 ? '$result' : '';
  }
}
