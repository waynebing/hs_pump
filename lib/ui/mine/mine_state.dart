import 'package:ecare_health_flutter/db/base/database_manage.dart';

class MineState {
  MineState() {
    ///Initialize variables
  }

  String username = '点击登录';
  String mobile = '';
  List<BindDeviceData> mDeviceList = [];
  //发布版本号
  String releaseVersion = '';
  //完整版本号
  String completeVersion = '';
  //头像地址(本地裁剪后文件路径)
  String avatarPath = '';
  Map<String,String> avatarPathMap = {};
  String PATIENT_ID_KEY = 'patientId';
  String AVATAR_PATH_KEY = 'avatar_path';
}
