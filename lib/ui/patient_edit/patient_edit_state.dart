import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:flutter/material.dart';

class PatientEditState {
  PatientEditState() {
    ///Initialize variables
  }

  //页面跳转来源  0:基本信息 1:扫码绑定医生
  int pageSource = 0;

  late TextEditingController nameController;
  late TextEditingController bedNumController;
  late TextEditingController identifyController;
  late FocusNode nameFocusNode;
  late FocusNode bedNumFocusNode;
  late FocusNode identifyFocusNode;
  HSPatientModelData? patient;
  //患者姓名
  String patientName = '';
  //手机号
  String mobile = '';
  //床号
  String bedNum = '';
  //唯一识别码
  String identifyCode = '';
  Map<String,String?> joinParams = {};
  String hospitalId = '';
  String hospitalName = '';
  String deptId = '';
  String deptName = '';
  String? doctorId;
  String doctorName = '';
  String codeType = '';

  bool get shouldShowBedNum => pageSource != 0 && codeType == '1';

  bool get hasBoundHospitalDepartment => deptName.isNotEmpty;

  String get hospitalDepartmentName {
    if (hospitalName.isEmpty) {
      return deptName;
    }
    return '$hospitalName · $deptName';
  }

  String get boundHospitalDepartmentText {
    if (hospitalName.isEmpty) {
      return deptName;
    }
    return '已绑定$hospitalName · $deptName';
  }

  //性别
  String sex = '2';
  //性别文字
  String sexText = '';
  List<String> sexList = ['男','女'];
  int selectSexIndex = 0;
}
