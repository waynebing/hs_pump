import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'feed_back_logic.dart';
import 'feed_back_state.dart';

class FeedBackPage extends StatefulWidget {
  const FeedBackPage({super.key});

  @override
  State<StatefulWidget> createState() {
    return FeedBackPageState();
  }
}

class FeedBackPageState extends State<FeedBackPage> {
  final FeedBackLogic logic = Get.put(FeedBackLogic());
  final FeedBackState state = Get.find<FeedBackLogic>().state;

  @override
  Widget build(BuildContext context) {
    return CommonCustomScaffold(
      context: context,
      title: '意见与反馈',
      titleColor: COLOR_242424,
      navBackgroundColor: Colors.white,
      leftImage: Image.asset(
        ImageConfig.pageBack,
        height: 18.w,
        width: 18.w,
      ),
      leftImageColor: COLOR_242424,
      pageBackgroundColor: COLOR_F7F7F7,
      body: GetBuilder<FeedBackLogic>(
        builder: (logic) {
          return _buildBody();
        },
      ),
    );
  }

  Widget _buildBody() {
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '您的问题或建议',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: COLOR_242424,
              ),
            ),
            SizedBox(height: 12.w),
            _suggestionWidget(),
            SizedBox(height: 20.w),
            Text(
              '您的联系方式（二选一）',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: COLOR_242424,
              ),
            ),
            SizedBox(height: 12.w),
            _phoneWidget(),
            SizedBox(height: 12.w),
            _emailWidget(),
            SizedBox(height: 12.w),
            Text(
              '留下您的联系方式，以便我们了解问题后及时反馈',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_14,
                color: COLOR_999999,
              ),
            ),
            SizedBox(
              height: 100.w,
            ),
            _commitButton(),
          ],
        ),
      ),
    );
  }

  Widget _suggestionWidget() {
    return GestureDetector(
      onTap: () {
        FocusScope.of(context).requestFocus(logic.inputFocusNode);
      },
      child: Container(
        width: double.infinity,
        height: 200.w,
        padding: EdgeInsets.only(left: 12.w, right: 12.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Stack(
          children: [
            TextField(
              controller: logic.desController,
              focusNode: logic.inputFocusNode,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14, color: COLOR_242424),
              maxLength: 100,
              decoration: InputDecoration(
                hintText: "在这里输入内容，内容不超过100字",
                hintStyle: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                  color: COLOR_999999,
                ),
                border: InputBorder.none,
                counterText: '', // 隐藏默认的字符计数器
              ),
            ),
            // 显示字符数
            Positioned(
              bottom: 8.w,
              right: 0.w,
              child: Obx(
                () => Text(
                  "${state.characterCount.value}/100",
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_12,
                    color: COLOR_999999,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _phoneWidget() {
    return Container(
      padding: EdgeInsets.only(left: 12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: TextFormField(
        controller: logic.phoneController,
        focusNode: logic.phoneInputFocusNode,
        maxLength: 11,
        keyboardType: TextInputType.phone,
        keyboardAppearance: Brightness.light,
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_14,
          color: COLOR_242424,
        ),
        onChanged: (value) {
          logic.update();
        },
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(
          enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: Colors.transparent, width: 0.w)),
          focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: Colors.transparent, width: 0.w)),
          counterText: '',
          hintStyle: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_14, color: COLOR_999999),
          hintText: '输入您的手机号',
          suffixIcon: Visibility(
            visible: logic.phoneController.text.isNotEmpty,
            child: InkWell(
              highlightColor: Colors.transparent,
              splashColor: Colors.transparent,
              onTap: () {
                logic.phoneController.clear();
                logic.update();
              },
              child: Padding(
                  padding: EdgeInsets.only(right: 24.w),
                  child: Image.asset(ImageConfig.imgDelete)),
            ),
          ),
          suffixIconConstraints: BoxConstraints.tight(
            Size(46.w, 22.w),
          ),
        ),
      ),
    );
  }

  Widget _emailWidget() {
    return Container(
      padding: EdgeInsets.only(left: 12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: TextFormField(
        controller: logic.emailController,
        focusNode: logic.emailInputFocusNode,
        keyboardType: TextInputType.emailAddress,
        keyboardAppearance: Brightness.light,
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_14,
          color: COLOR_242424,
        ),
        onChanged: (value) {
          logic.update();
        },
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(
          enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: Colors.transparent, width: 0.w)),
          focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: Colors.transparent, width: 0.w)),
          counterText: '',
          hintStyle: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_14, color: COLOR_A9A9A9),
          hintText: '输入您的电子邮箱',
          suffixIcon: Visibility(
            visible: logic.emailController.text.isNotEmpty,
            child: InkWell(
              highlightColor: Colors.transparent,
              splashColor: Colors.transparent,
              onTap: () {
                logic.emailController.clear();
                logic.update();
              },
              child: Padding(
                  padding: EdgeInsets.only(right: 24.w),
                  child: Image.asset(ImageConfig.imgDelete)),
            ),
          ),
          suffixIconConstraints: BoxConstraints.tight(
            Size(46.w, 22.w),
          ),
        ),
      ),
    );
  }

  Widget _commitButton() {
    return Container(
      alignment: Alignment.center,
      child: CommonStyleButton(
        style: CommonButtonStyles.mainButtonStyle,
        onPressed: () {
          logic.handleSuggestion();
        },
        child: Text(
          '提交反馈',
          style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16, color: Colors.white),
        ),
      ),
    );
  }
}
