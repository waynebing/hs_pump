import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'code_login_logic.dart';
import 'code_login_state.dart';

/// iOS 从键盘上方一键填入时，同一串连续插入两遍（如 `12341234`）；与 [digitLen] 位码重复时合并为前一半。
TextInputFormatter _smsCodeDedupeIfDoubled(int digitLen) {
  return TextInputFormatter.withFunction(
    (TextEditingValue oldValue, TextEditingValue newValue) {
      final String t = newValue.text;
      if (t.length != digitLen * 2) return newValue;
      final String a = t.substring(0, digitLen);
      final String b = t.substring(digitLen);
      if (a != b) return newValue;
      return TextEditingValue(
        text: a,
        selection: TextSelection.collapsed(offset: a.length),
      );
    },
  );
}

//验证码登录界面
class CodeLoginPage extends StatefulWidget {
  const CodeLoginPage({super.key});

  @override
  CodeLoginPageState createState() {
    return CodeLoginPageState();
  }
}

class CodeLoginPageState extends State<CodeLoginPage> {
  final CodeLoginLogic logic = Get.put(CodeLoginLogic());
  final CodeLoginState state = Get.find<CodeLoginLogic>().state;

  @override
  Widget build(BuildContext context) {
    logic.setContext(context);
    return CommonCustomScaffold(
      context: context,
      title: '',
      navBackgroundColor: Colors.white,
      leftImage: Image.asset(
        ImageConfig.pageBack,
        height: 18.w,
        width: 18.w,
      ),
      leftImageColor: COLOR_242424,
      pageBackgroundColor: Colors.white,
      body: _buildLoginWidget(),
    );
  }

  Widget _buildLoginWidget() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 20.w),
        Padding(
          padding: EdgeInsets.only(left: 28.w),
          child: Text(
            '欢迎登录${ConstantString.APP_NAME}',
            style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_20, color: COLOR_242424),
          ),
        ),
        SizedBox(height: 56.w),
        AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _phoneView(), //手机号
              _verCodeView(), //验证码
            ],
          ),
        ),
        _loginView(), //登录
        GetBuilder<CodeLoginLogic>(
          builder: (_) => _privacyView(), //隐私协议和服务协议
        ),
      ],
    );
  }

  Widget _phoneView() {
    return Container(
      width: 327.w,
      height: 50.w,
      margin: EdgeInsets.only(left: 24.w),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(28.w)),
          color: COLOR_F6F7FB),
      child: Row(
        children: [
          SizedBox(
            width: 24.w,
          ),
          Image.asset(
            ImageConfig.inputPhoneNum,
            width: 16.w,
            height: 16.w,
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: TextFormField(
              controller: state.phoneController,
              autofillHints: const [AutofillHints.telephoneNumber],
              maxLength: 11,
              keyboardType: TextInputType.phone,
              keyboardAppearance: Brightness.light,
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: COLOR_242424,
              ),
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                enabledBorder: UnderlineInputBorder(
                    borderSide:
                    BorderSide(color: Colors.transparent, width: 0.w)),
                focusedBorder: UnderlineInputBorder(
                    borderSide:
                    BorderSide(color: Colors.transparent, width: 0.w)),
                counterText: '',
                hintStyle: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_A9A9A9),
                hintText: '请输入手机号',
                suffixIcon: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: state.phoneController,
                  builder: (context, value, _) {
                    return Visibility(
                      visible: value.text.isNotEmpty,
                      child: InkWell(
                        highlightColor: Colors.transparent,
                        splashColor: Colors.transparent,
                        onTap: () {
                          state.phoneController.clear();
                          logic.setVerCodeState(false);
                        },
                        child: Padding(
                            padding: EdgeInsets.only(right: 24.w),
                            child: Image.asset(ImageConfig.imgDelete)),
                      ),
                    );
                  },
                ),
                suffixIconConstraints: BoxConstraints.tight(
                  Size(46.w, 22.w),
                ),
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _verCodeView() {
    return Container(
      width: 327.w,
      height: 50.w,
      margin: EdgeInsets.only(left: 24.w, top: 24.w),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(28.w)),
          color: COLOR_F6F7FB),
      child: Row(
        children: [
          SizedBox(
            width: 24.w,
          ),
          Image.asset(
            ImageConfig.imgVerCode,
            width: 16.w,
            height: 16.w,
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: TextFormField(
              key: const ValueKey<String>('code_login_verification_field'),
              controller: state.codeController,
              focusNode: state.codeFocusNode,
              autofillHints: const [AutofillHints.oneTimeCode],
              keyboardType: TextInputType.number,
              keyboardAppearance: Brightness.light,
              enableSuggestions: false,
              smartDashesType: SmartDashesType.disabled,
              smartQuotesType: SmartQuotesType.disabled,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
                _smsCodeDedupeIfDoubled(kLoginSmsCodeDigits),
                LengthLimitingTextInputFormatter(kLoginSmsCodeDigits),
              ],
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: COLOR_242424,
              ),
              textInputAction: TextInputAction.go,
              decoration: InputDecoration(
                enabledBorder: UnderlineInputBorder(
                    borderSide:
                        BorderSide(color: Colors.transparent, width: 0.w)),
                focusedBorder: UnderlineInputBorder(
                    borderSide:
                        BorderSide(color: Colors.transparent, width: 0.w)),
                counterText: '',
                hintStyle: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_A9A9A9),
                hintText: '获取验证码',
              ),
            ),
          ),
          GetBuilder<CodeLoginLogic>(
            builder: (_) {
              return InkWell(
                highlightColor: Colors.transparent,
                splashColor: Colors.transparent,
                onTap: () {
                  if (state.buttonEnabled) {
                    logic.getVerCode();
                  }
                },
                child: Container(
                  padding:
                      EdgeInsets.only(right: 24.w, top: 12.w, bottom: 12.w),
                  child: Text(
                    state.countdownNum < 60
                        ? '${state.countdownNum}s'
                        : '发送验证码',
                    style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_16,
                        color: COLOR_242424),
                  ),
                ),
              );
            },
          )
        ],
      ),
    );
  }

  Widget _loginView() {
    return Container(
      alignment: Alignment.center,
      margin: EdgeInsets.only(top: 56.w),
      child: CommonStyleButton(
        style: CommonButtonStyles.loginButtonForeStyle,
        onPressed: () {
          logic.login();
        },
        child: Text(
          '登录',
          style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_18, color: Colors.white),
        ),
      ),
    );
  }

  Widget _privacyView() {
    return Container(
      margin: EdgeInsets.only(top: 4.w),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          InkWell(
            onTap: () {
              logic.changeAgreement();
            },
            highlightColor: Colors.transparent,
            splashColor: Colors.transparent,
            child: Container(
              padding: EdgeInsets.only(left: 16.w, top: 16.w, bottom: 16.w),
              child: Image.asset(
                  state.agreement
                      ? ImageConfig.iconCheck
                      : ImageConfig.iconUnCheck,
                  width: 16.w,
                  height: 16.w),
            ),
          ),
          SizedBox(width: 4.w),
          Text(
            '我已阅读并接受',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_12,
              color: COLOR_888888,
            ),
          ),
          InkWell(
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            onTap: () {
              //跳转隐私政策页面
              Get.toNamed(Routes.PRIVACY_POLICY_PAGE);
            },
            child: Text(
              '《隐私政策》',
              style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_12,
                  color: COLOR_333333),
            ),
          ),
          Text(
            '和',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_12,
              color: COLOR_888888,
            ),
          ),
          InkWell(
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            onTap: () {
              //跳转服务协议页面
              Get.toNamed(Routes.SERVICE_AGREEMENT_PAGE);
            },
            child: Text(
              '《服务协议》',
              style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_12,
                  color: COLOR_333333),
            ),
          )
        ],
      ),
    );
  }
}
