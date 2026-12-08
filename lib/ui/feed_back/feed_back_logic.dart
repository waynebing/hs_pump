import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/utils/common_reg_utils.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'feed_back_state.dart';

class FeedBackLogic extends BaseGetxController {
  final FeedBackState state = FeedBackState();

  var desController = TextEditingController();
  var inputFocusNode = FocusNode();

  var phoneController = TextEditingController();
  var phoneInputFocusNode = FocusNode();

  var emailController = TextEditingController();
  var emailInputFocusNode = FocusNode();

  @override
  void onInit() {
    super.onInit();
    desController.addListener(() {
      state.characterCount.value = desController.text.length;
    });
  }

  @override
  void onReady() {
    super.onReady();
  }

  @override
  void onClose() {
    desController.dispose();
    inputFocusNode.dispose();

    phoneController.dispose();
    phoneInputFocusNode.dispose();

    emailController.dispose();
    emailInputFocusNode.dispose();
    super.onClose();
  }

  Future handleSuggestion() async {
    if(await NetUtils.isNetWorkConnected()) {
      if (desController.text.isEmpty) {
        ToastUtil.showToast('请输入问题或建议');
        return;
      }
      String phone = phoneController.text.toString().trim();
      String email = emailController.text.toString().trim();
      if(phone.isEmpty && email.isEmpty) {
        ToastUtil.showToast('请输入手机号或邮箱');
        return;
      }
      if(phone.isNotEmpty && !CommonRegUtils.isPhone(phone)) {
        ToastUtil.showToast('请输入正确的手机号');
        return;
      }
      if(email.isNotEmpty && !CommonRegUtils.isEmail(email)) {
        ToastUtil.showToast('请输入正确的邮箱');
        return;
      }
      inputFocusNode.unfocus();
      phoneInputFocusNode.unfocus();
      emailInputFocusNode.unfocus();
      await EasyLoading.show();
      var params = <String, dynamic>{};
      params['content'] = desController.text;
      if(phone.isNotEmpty && email.isNotEmpty) {
        params['contactInfo'] = '$phone,$email';
      } else if(phone.isNotEmpty) {
        params['contactInfo'] = phone;
      } else if(email.isNotEmpty) {
        params['contactInfo'] = email;
      }
      HSPatientModelData? patient = await DBUtil().getSinglePatient();
      if((patient?.patientId ?? -1) != -1) {
        params['patientId'] = patient?.patientId;
      }
      ResultBean ret = await HttpManager().post(CommonNetUrl.feedback,params: params);
      await EasyLoading.dismiss();
      if (ret.isSuccess()) {
        ToastUtil.showToast('提交成功');
        Get.back();
      } else {
        ToastUtil.showToast('提交失败');
      }
    } else {
      ToastUtil.showToast('当前无网络，请检查网络连接');
    }
  }

}
