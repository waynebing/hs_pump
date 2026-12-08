import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/patient_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';

import 'hospital_link_bound_state.dart';

class HospitalLinkBoundLogic extends BaseGetxController {
  static const String tag = 'HospitalLinkBoundLogic';

  final HospitalLinkBoundState state = HospitalLinkBoundState();

  @override
  void onReady() {
    super.onReady();
    final arguments = Get.arguments;
    if (arguments is HospitalLinkBoundInfo) {
      state.info = arguments;
      update();
      return;
    }
    loadBoundInfo();
  }

  Future<void> loadBoundInfo() async {
    final info = await fetchBoundInfo();
    if (info != null) {
      state.info = info;
      update();
    }
  }

  /// 查询已绑定医院信息。优先接口，失败/无数据时回落本地。
  /// 返回 null 表示未绑定。
  static Future<HospitalLinkBoundInfo?> fetchBoundInfo() async {
    final localPatient = await DBUtil().getSinglePatient();
    final patientId = localPatient?.patientId ?? -1;

    HospitalLinkBoundInfo? remoteInfo;
    if (patientId > 0) {
      EasyLoading.show();
      try {
        final ResultBean ret = await HttpManager().post(
          CommonNetUrl.getPatientInfo,
          params: {'patientId': patientId},
        );
        if (ret.isSuccess()) {
          final PatientEntity? patient =
              JsonConvert.fromJsonAsT<PatientEntity>(ret.content);
          remoteInfo = _fromPatientEntity(patient);
        } else {
          LogUtil().logE(
            tag: tag,
            msg: 'getPatientInfo failed: ${ret.message}',
          );
        }
      } catch (e) {
        LogUtil().logE(tag: tag, msg: 'getPatientInfo exception: $e');
      } finally {
        EasyLoading.dismiss();
      }
    }

    if (remoteInfo != null && remoteInfo.isBound) {
      return remoteInfo;
    }

    final localInfo = _fromLocalPatient(localPatient);
    if (localInfo != null && localInfo.isBound) {
      return localInfo;
    }
    return null;
  }

  void goScanLink() {
    Get.toNamed(Routes.SCAN_BARCODE_PAGE);
  }

  void goManualLink() {
    Get.toNamed(Routes.HOSPITAL_LINK_HOSPITAL_PAGE);
  }

  static HospitalLinkBoundInfo? _fromPatientEntity(PatientEntity? patient) {
    if (patient == null) {
      return null;
    }
    final hospital = patient.innerHospitalInfo;
    return HospitalLinkBoundInfo(
      hospitalName: hospital?.innerHospitalName?.trim() ?? '',
      departmentName: hospital?.innerDeptName?.trim() ?? '',
      doctorName: hospital?.innerDoctorName?.trim() ?? '',
    );
  }

  static HospitalLinkBoundInfo? _fromLocalPatient(dynamic patient) {
    if (patient == null) {
      return null;
    }
    return HospitalLinkBoundInfo(
      hospitalName: (patient.hospitalName as String?)?.trim() ?? '',
      departmentName: (patient.deptName as String?)?.trim() ?? '',
      doctorName: (patient.doctorName as String?)?.trim() ?? '',
    );
  }
}
