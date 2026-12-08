import 'dart:io';

import 'package:ecare_health_flutter/base/base_logic.dart';
import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/utils/privacy_sdk_bootstrap.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'splash_state.dart';

class SplashLogic extends BaseGetxController {
  final SplashState state = SplashState();

  late BuildContext context;

  void setContext(BuildContext context) {
    this.context = context;
  }

  @override
  void onInit() {
    super.onInit();
  }

  @override
  void onReady() {
    super.onReady();
    _splash();
  }

  @override
  void onClose() {
    super.onClose();
  }

  Future _splash() async {
    PackageInfo packageInfo = await PackageInfo.fromPlatform();
    String? firstLaunch =
        await LocalStorage.get(LocalStorageKey.FIRST_LAUNCH_APP);
    if (Platform.isAndroid) {
      //是否已同意隐私政策
      String? privacyAccepted =
          await LocalStorage.get(LocalStorageKey.PRIVACY_ACCEPTED);
      if (privacyAccepted != 'true') {
        bool accepted =
            await _showPrivacyWebViewDialog(packageInfo.appName) ?? false;
        if (accepted) {
          // 同意后再初始化极光等敏感 SDK，再进首页
          await PrivacySdkBootstrap.initAfterUserAcceptedPrivacy();
          await Future.delayed(Duration(milliseconds: 1000));
          Get.offNamed(Routes.PATCH_PUMP_INDEX_PAGE,
              arguments: firstLaunch ?? '0');
        } else {
          exit(0);
        }
      } else {
        await Future.delayed(Duration(milliseconds: 1000));
        Get.offNamed(Routes.PATCH_PUMP_INDEX_PAGE,
            arguments: firstLaunch ?? '0');
      }
    } else {
      await Future.delayed(Duration(milliseconds: 1000));
      Get.offNamed(Routes.PATCH_PUMP_INDEX_PAGE,
          arguments: firstLaunch ?? '0');
    }
  }

  Future<bool?> _showPrivacyWebViewDialog(String appName) {
    return Get.dialog(
      barrierDismissible: false,
      AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8.w),
        ),
        backgroundColor: Colors.white,
        title: Text(
          "欢迎使用$appName",
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_17,
            fontWeight: FontWeight.w500,
            color: COLOR_333333,
          ),
        ),
        content: Container(
          margin: EdgeInsets.only(top: 10.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RichText(
                text: TextSpan(
                  text: '在您使用服务之前，请您务必审慎阅读、充分理解',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_15,
                    color: COLOR_888888,
                  ),
                  children: [
                    TextSpan(
                      recognizer: TapGestureRecognizer()
                        ..onTap = () {
                          //跳转隐私政策页面
                          Get.toNamed(Routes.PRIVACY_POLICY_PAGE,
                              preventDuplicates: false);
                        },
                      text: '《隐私政策》',
                      style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_15,
                        color: COLOR_333333,
                      ),
                    ),
                    TextSpan(
                      text: '和',
                      style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_15,
                        color: COLOR_888888,
                      ),
                    ),
                    TextSpan(
                      recognizer: TapGestureRecognizer()
                        ..onTap = () {
                          //跳转服务协议页面
                          Get.toNamed(Routes.SERVICE_AGREEMENT_PAGE,
                              preventDuplicates: false);
                        },
                      text: '《服务协议》',
                      style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_15,
                        color: COLOR_333333,
                      ),
                    ),
                    TextSpan(
                      text: '各条款。',
                      style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_15,
                        color: COLOR_888888,
                      ),
                    )
                  ],
                ),
              ),
              Text(
                '我们将按照您同意的条款使用您的个人信息，以便为您提供服务。',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_15,
                  color: COLOR_888888,
                ),
              ),
              Text(
                '请确认是否同意并继续。',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_15,
                  color: COLOR_888888,
                ),
              ),
            ],
          ),
        ),
        actions: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                style: CommonButtonStyles.dialogNegativeButtonStyle,
                onPressed: () {
                  Navigator.of(context).pop(false);
                },
                child: Text(
                  "不同意",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_14,
                      color: COLOR_666666),
                ),
              ),
              CommonStyleButton(
                style: CommonButtonStyles.dialogPrimaryButtonStyle,
                onPressed: () {
                  Navigator.of(context).pop(true);
                },
                child: Text(
                  '同意并继续',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_14,
                      color: Colors.white),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
