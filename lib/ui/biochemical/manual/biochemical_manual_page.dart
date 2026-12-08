import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'biochemical_manual_logic.dart';
import 'biochemical_manual_state.dart';

//血脂/其他-手动录入界面
class BiochemicalManualPage extends StatefulWidget {
  const BiochemicalManualPage({super.key});

  @override
  BiochemicalManualPageState createState() {
    return BiochemicalManualPageState();
  }
}

class BiochemicalManualPageState extends State<BiochemicalManualPage> {
  final BiochemicalManualLogic logic = Get.put(BiochemicalManualLogic());
  final BiochemicalManualState state = Get.find<BiochemicalManualLogic>().state;

  @override
  Widget build(BuildContext context) {
    return CommonCustomScaffold(
      context: context,
      title: '新增血脂/其他',
      navBackgroundColor: COLOR_F8F8F8,
      titleColor: COLOR_333333,
      leftImage: Image.asset(
        ImageConfig.pageBack,
        height: 18.w,
        width: 18.w,
      ),
      leftImageColor: COLOR_333333,
      pageBackgroundColor: COLOR_F8F8F8,
      body: GetBuilder<BiochemicalManualLogic>(builder: (logic) {
        return _buildBody();
      }),
    );
  }

  Widget _buildBody() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 44.w,
          child: Row(
            children: [
              SizedBox(width: 16.w),
              _bloodLipidTabWidget(), //血脂
              SizedBox(width: 16.w),
              _uricAcidTabWidget(), //尿酸
              SizedBox(width: 16.w),
              _ketoneTabWidget(), //血酮
            ],
          ),
        ),
        Expanded(
          child: PageView(
            controller: logic.pageController,
            physics: AlwaysScrollableScrollPhysics(),
            children: state.pages,
          ),
        ),
      ],
    );
  }

  Widget _bloodLipidTabWidget() {
    return InkWell(
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      onTap: () {
        state.currentIndex = 0;
        logic.pageController.jumpToPage(state.currentIndex);
      },
      child: Container(
        margin: EdgeInsets.only(left: 10.w),
        height: double.infinity,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '血脂',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: state.currentIndex == 0 ? COLOR_PRIMARY : COLOR_333333,
                fontWeight: state.currentIndex == 0
                    ? FontWeight.w500
                    : FontWeight.normal,
              ),
            ),
            Container(
              width: 32.w,
              height: 4.w,
              margin: EdgeInsets.only(top: 6.w),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.all(
                  Radius.circular(
                    3.w,
                  ),
                ),
                color:
                    state.currentIndex == 0 ? COLOR_PRIMARY : Colors.transparent,
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _uricAcidTabWidget() {
    return InkWell(
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      onTap: () {
        state.currentIndex = 1;
        logic.pageController.jumpToPage(state.currentIndex);
      },
      child: Container(
        margin: EdgeInsets.only(left: 10.w),
        height: double.infinity,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '尿酸',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: state.currentIndex == 1 ? COLOR_PRIMARY : COLOR_333333,
                fontWeight: state.currentIndex == 1
                    ? FontWeight.w500
                    : FontWeight.normal,
              ),
            ),
            Container(
              width: 32.w,
              height: 4.w,
              margin: EdgeInsets.only(top: 6.w),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.all(
                  Radius.circular(
                    3.w,
                  ),
                ),
                color:
                    state.currentIndex == 1 ? COLOR_PRIMARY : Colors.transparent,
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _ketoneTabWidget() {
    return InkWell(
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      onTap: () {
        state.currentIndex = 2;
        logic.pageController.jumpToPage(state.currentIndex);
      },
      child: Container(
        margin: EdgeInsets.only(left: 10.w),
        height: double.infinity,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '血酮',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: state.currentIndex == 2 ? COLOR_PRIMARY : COLOR_333333,
                fontWeight: state.currentIndex == 2
                    ? FontWeight.w500
                    : FontWeight.normal,
              ),
            ),
            Container(
              width: 32.w,
              height: 4.w,
              margin: EdgeInsets.only(top: 6.w),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.all(
                  Radius.circular(
                    3.w,
                  ),
                ),
                color:
                    state.currentIndex == 2 ? COLOR_PRIMARY : Colors.transparent,
              ),
            )
          ],
        ),
      ),
    );
  }
}
