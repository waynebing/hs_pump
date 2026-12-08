import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/common_widget/bottom_sheet_picker.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/utils/device_operator_utils.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'patient_edit_logic.dart';
import 'patient_edit_state.dart';

class PatientEditPage extends StatefulWidget {
  const PatientEditPage({super.key});

  @override
  PatientEditPageState createState() => PatientEditPageState();
}

class PatientEditPageState extends State<PatientEditPage> {
  final PatientEditLogic logic = Get.put(PatientEditLogic());
  final PatientEditState state = Get.find<PatientEditLogic>().state;
  final ScrollController _formScrollController = ScrollController();
  final GlobalKey _bottomActionsKey = GlobalKey();
  double _bottomActionsHeight = 0;

  @override
  void dispose() {
    _formScrollController.dispose();
    super.dispose();
  }

  void _scheduleMeasureBottomActions() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final RenderBox? box =
          _bottomActionsKey.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) {
        return;
      }
      final double height = box.size.height;
      if ((height - _bottomActionsHeight).abs() > 0.5) {
        setState(() {
          _bottomActionsHeight = height;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return CommonCustomScaffold(
      context: context,
      title: '基本信息',
      titleColor: COLOR_242424,
      navBackgroundColor: Colors.white,
      leftImage: Image.asset(
        ImageConfig.pageBack,
        height: 18.w,
        width: 18.w,
      ),
      rightWidgets: [
        _deActiveWidget(),//注销
      ],
      leftImageColor: COLOR_242424,
      pageBackgroundColor: Colors.white,
      body: GetBuilder<PatientEditLogic>(
        builder: (logic) {
          return _buildBody();
        },
      ),
    );
  }

  /// 表单可滚、底部操作始终固定贴底（不随键盘显隐切换，避免闪烁）。
  /// Scaffold 已 `resizeToAvoidBottomInset: false`：键盘覆盖底栏但不顶起按钮；
  /// 表单只按「键盘盖住表单」的重叠高度收缩，避免输入框与键盘之间大块空白。
  Widget _buildBody() {
    final bool showLogout = state.pageSource == 0;
    final double keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    // 首帧尚未量到底栏时，用估算值，避免先按整段键盘高度收缩再回弹。
    final double bottomBarHeight = _bottomActionsHeight > 0
        ? _bottomActionsHeight
        : (showLogout ? 140.w : 90.w);
    // 底栏本身会被键盘盖住，不能再按整段 keyboardInset 收缩，否则会多出约一个底栏高度的空白。
    final double formKeyboardOverlap =
        (keyboardInset - bottomBarHeight).clamp(0.0, double.infinity);
    _scheduleMeasureBottomActions();
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: formKeyboardOverlap),
            child: SingleChildScrollView(
              controller: _formScrollController,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.only(bottom: 16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _patientNameWidget(), //我的昵称
                  _patientMobileWidget(), //手机号码
                  Visibility(
                    visible: state.hasBoundHospitalDepartment,
                    child: _departmentWidget(),
                  ),
                  Visibility(
                    visible: state.shouldShowBedNum,
                    child: _bedNumWidget(),
                  ),
                  Visibility(
                    visible: state.codeType == '2',
                    child: _identifyCodeWidget(),
                  ), //用户识别码
                  SizedBox(height: 24.w),
                ],
              ),
            ),
          ),
        ),
        KeyedSubtree(
          key: _bottomActionsKey,
          child: _buildBottomActions(showLogout: showLogout),
        ),
      ],
    );
  }

  Widget _buildBottomActions({required bool showLogout}) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(0, 12.w, 0, 24.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _saveButton(),
            if (showLogout) _logoutButton(),
          ],
        ),
      ),
    );
  }

  EdgeInsets _inputScrollPadding(BuildContext context) {
    // 视口已按键盘与底栏重叠高度收缩，只需少量余量。
    return EdgeInsets.only(bottom: 12.w);
  }

  Widget _patientNameWidget() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: EdgeInsets.only(left: 24.w, top: 20.w),
          child: Row(
            children: [
              Text(
                '我的昵称',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_16,
                  color: COLOR_242424,
                ),
              ),
              SizedBox(width: 5.w,),
              Image.asset(ImageConfig.imgStar,width: 8.w,height: 8.w)
            ],
          ),
        ),
        Container(
          width: 320.w,
          height: 50.w,
          margin: EdgeInsets.only(left: 24.w, top: 10.w),
          padding: EdgeInsets.only(left: 10.w),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(8.w)),
              color: COLOR_F0F0F0),
          child: Row(
            children: [
              Expanded(
                child: TextFormField(
                  focusNode: state.nameFocusNode,
                  controller: state.nameController,
                  maxLength: 20,
                  keyboardType: TextInputType.text,
                  keyboardAppearance: Brightness.light,
                  scrollPadding: _inputScrollPadding(context),
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_242424,
                  ),
                  onChanged: (value) {
                    logic.update();
                  },
                  textInputAction: TextInputAction.done,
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
                    hintText: state.nameController.text.trim().toString().isEmpty ? '请输入昵称':'',
                  ),
                ),
              ),
              Visibility(
                visible: state.nameFocusNode.hasFocus && state.nameController.text.trim().toString().isNotEmpty,
                child: InkWell(
                  splashColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                  onTap: () {
                    state.nameController.text = '';
                    logic.update();
                  },
                  child: Container(
                    height: double.infinity,
                    padding: EdgeInsets.only(left: 16.w,right: 16.w),
                    child: Image.asset(ImageConfig.iconClearEdit,
                        width: 20.w, height: 20.w),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  //患者手机号
  Widget _patientMobileWidget() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: EdgeInsets.only(left: 24.w, top: 20.w),
          child: Row(
            children: [
              Text(
                '手机号码',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_16,
                  color: COLOR_242424,
                ),
              ),
              SizedBox(width: 5.w,),
              Image.asset(ImageConfig.imgStar,width: 8.w,height: 8.w)
            ],
          ),
        ),
        Container(
          width: 320.w,
          height: 50.w,
          margin: EdgeInsets.only(left: 24.w, top: 10.w),
          padding: EdgeInsets.only(left: 10.w),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(8.w)),
              color: COLOR_F0F0F0),
          alignment: Alignment.centerLeft,
          child: Text(
            state.mobile,
            style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16, color: COLOR_A9A9A9),
          ),
        ),
      ],
    );
  }

  //性别
  Widget _sexWidget() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: EdgeInsets.only(left: 24.w, top: 20.w),
          child: Row(
            children: [
              Text(
                '性别',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_16,
                  color: COLOR_242424,
                ),
              ),
            ],
          ),
        ),
        InkWell(
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          onTap: () {
            showSexDialog(); //性别选择弹窗
          },
          child: Container(
            width: 320.w,
            height: 50.w,
            margin: EdgeInsets.only(left: 24.w, top: 10.w),
            padding: EdgeInsets.only(left: 10.w, right: 10.w),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.all(Radius.circular(8.w)),
                color: COLOR_F0F0F0),
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                Text(
                  state.sexText,
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_16,
                      color: state.sexText == '请选择' ? COLOR_A9A9A9 :COLOR_242424),
                ),
                Spacer(),
                Image.asset(ImageConfig.rightDownArrow,width: 15.w, height: 15.w),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _departmentWidget() {
    final TextStyle style = TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_16,
      color: COLOR_PRIMARY,
    );
    return Container(
      width: 320.w,
      margin: EdgeInsets.only(left: 24.w, top: 20.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 1.w, color: COLOR_F0F0F0),
          SizedBox(height: 16.w),
          Text(
            '已绑定',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: COLOR_A9A9A9,
            ),
          ),
          SizedBox(height: 8.w),
          SizedBox(
            width: double.infinity,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return _buildHospitalDepartmentLabel(
                  maxWidth: constraints.maxWidth,
                  style: style,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// 医院·科室：一行放得下则同行显示；会换行则医院、科室分两行且去掉「·」。
  Widget _buildHospitalDepartmentLabel({
    required double maxWidth,
    required TextStyle style,
  }) {
    final String hospital = state.hospitalName.trim();
    final String dept = state.deptName.trim();
    if (hospital.isEmpty) {
      return Text(
        dept,
        textAlign: TextAlign.center,
        style: style,
      );
    }
    if (dept.isEmpty) {
      return Text(
        hospital,
        textAlign: TextAlign.center,
        style: style,
      );
    }

    final String singleLine = '$hospital · $dept';
    if (_textFitsSingleLine(singleLine, style, maxWidth)) {
      return Text(
        singleLine,
        textAlign: TextAlign.center,
        style: style,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(hospital, textAlign: TextAlign.center, style: style),
        SizedBox(height: 8.w),
        Text(dept, textAlign: TextAlign.center, style: style),
      ],
    );
  }

  bool _textFitsSingleLine(String text, TextStyle style, double maxWidth) {
    if (maxWidth <= 0) {
      return true;
    }
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(minWidth: 0, maxWidth: double.infinity);
    return painter.width <= maxWidth;
  }

  //床号
  Widget _bedNumWidget() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: EdgeInsets.only(left: 24.w, top: 20.w),
          child: Text(
            '床号',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: COLOR_242424,
            ),
          ),
        ),
        Container(
          width: 320.w,
          height: 50.w,
          margin: EdgeInsets.only(left: 24.w, top: 10.w),
          padding: EdgeInsets.only(left: 10.w),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(8.w)),
              color: COLOR_F0F0F0),
          child: Row(
            children: [
              Expanded(
                child: TextFormField(
                  focusNode: state.bedNumFocusNode,
                  controller: state.bedNumController,
                  maxLength: 20,
                  keyboardType: TextInputType.text,
                  keyboardAppearance: Brightness.light,
                  scrollPadding: _inputScrollPadding(context),
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_242424,
                  ),
                  onChanged: (value) {
                    logic.update();
                  },
                  textInputAction: TextInputAction.done,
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
                    hintText: '请输入',
                  ),
                ),
              ),
              Visibility(
                visible: state.bedNumFocusNode.hasFocus && state.bedNumController.text.trim().toString().isNotEmpty,
                child: InkWell(
                  splashColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                  onTap: () {
                    state.bedNumController.text = '';
                    logic.update();
                  },
                  child: Container(
                    height: double.infinity,
                    padding: EdgeInsets.only(left: 16.w,right: 16.w),
                    child: Image.asset(ImageConfig.iconClearEdit,
                        width: 20.w, height: 20.w),
                  ),
                ),
              ),
            ],
          ),
        )
      ],
    );
  }

  //用户识别码
  Widget _identifyCodeWidget() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: EdgeInsets.only(left: 24.w, top: 20.w),
          child: Text(
            '用户识别码',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: COLOR_242424,
            ),
          ),
        ),
        Container(
          width: 320.w,
          height: 50.w,
          margin: EdgeInsets.only(left: 24.w, top: 10.w),
          padding: EdgeInsets.only(left: 10.w),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(8.w)),
              color: COLOR_F0F0F0),
          child: Row(
            children: [
              Expanded(
                child: TextFormField(
                  focusNode: state.identifyFocusNode,
                  controller: state.identifyController,
                  maxLength: 20,
                  keyboardType: TextInputType.text,
                  keyboardAppearance: Brightness.light,
                  scrollPadding: _inputScrollPadding(context),
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_242424,
                  ),
                  onChanged: (value) {
                    logic.update();
                  },
                  textInputAction: TextInputAction.done,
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
                    hintText: '请输入',
                  ),
                ),
              ),
              Visibility(
                visible: state.identifyFocusNode.hasFocus && state.identifyController.text.trim().toString().isNotEmpty,
                child: InkWell(
                  splashColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                  onTap: () {
                    state.identifyController.text = '';
                    logic.update();
                  },
                  child: Container(
                    height: double.infinity,
                    padding: EdgeInsets.only(left: 16.w,right: 16.w),
                    child: Image.asset(ImageConfig.iconClearEdit,
                        width: 20.w, height: 20.w),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  //保存按钮
  Widget _saveButton() {
    return Container(
      alignment: Alignment.center,
      child: CommonStyleButton(
        style: CommonButtonStyles.mainButtonStyle,
        onPressed: () {
          if(state.pageSource == 0) { //修改患者信息
            logic.modifyPatientInfo();
          } else { //绑定医生
            logic.bindDoctor();
          }
        },
        child: Text(
          state.pageSource == 0 ? '保存' : '加入',
          style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16, color: Colors.white),
        ),
      ),
    );
  }

  //退出登录
  Widget _logoutButton() {
    return Container(
      alignment: Alignment.center,
      margin: EdgeInsets.only(top: 12.w),
      child: TextButton(
        style: ButtonStyle(
            minimumSize: WidgetStateProperty.all(Size(70.w, 20.w)),
            foregroundColor: WidgetStateProperty.all(Colors.transparent),
            backgroundColor: WidgetStateProperty.all(Colors.transparent)),
        onPressed: () {
          logic.logout();
        },
        child: Text(
          '退出登录',
          style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16, color: COLOR_PRIMARY),
        ),
      ),
    );
  }

  //性别选择弹窗
  void showSexDialog() {
    state.nameFocusNode.unfocus();
    state.bedNumFocusNode.unfocus();
    state.identifyFocusNode.unfocus();
    showBottomSheetPicker(
      context: context,
      items: state.sexList,
      initialIndex: state.selectSexIndex,
      onItemSelected: (int index) {
        state.selectSexIndex = index;
        if(state.sexList[state.selectSexIndex] != state.sexText) {
          logic.selectSex(state.sexList[state.selectSexIndex]);
        }
      },
    );
  }

  Widget _deActiveWidget() {
    return InkWell(
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      onTap: () {
        _showDeActiveDialog();
      },
      child: Container(
        margin: EdgeInsets.only(right: 24.w),
        child: Text(
          '注销账户',
          style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_14, color: COLOR_666666),
        ),
      ),
    );
  }

  void _showDeActiveDialog() {
    Get.dialog(AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8.w),
      ),
      title: Text(
        '是否确定注销账户?',
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_16,
          fontWeight: FontWeight.bold,
          color: COLOR_333333,
        ),
      ),
      content: Text(
        '注销${ConstantString.APP_NAME}是不可恢复的操作，您将无法再使用本账号登录${ConstantString.APP_NAME}APP，并无法找回你添加过的任何内容、个人信息、和指标历史记录，操作之前请确认与${ConstantString.APP_NAME}账号相关的服务已进行妥善处理',
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_14,
          color: COLOR_333333,
        ),
      ),
      actionsPadding: EdgeInsets.zero,
      actions: [
        Column(
          children: [
            Container(height: 1.w, width: double.infinity, color: COLOR_CDCDCD),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    splashColor: Colors.transparent,
                    highlightColor: Colors.transparent,
                    onTap: () {
                      if(Get.isDialogOpen!) {
                        Get.back();
                      }
                    },
                    child: Container(
                      height: 55.w,
                      alignment: Alignment.center,
                      child: Text(
                        '取消',
                        style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_14,
                          color: COLOR_999999,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                Container(height: 55.w, width: 1.w, color: COLOR_CDCDCD),
                Expanded(
                  child: InkWell(
                    splashColor: Colors.transparent,
                    highlightColor: Colors.transparent,
                    onTap: () async {
                      logic.deleteAccount();
                    },
                    child: Container(
                      height: 55.w,
                      alignment: Alignment.center,
                      child: Text(
                        '注销',
                        style: TextStyle(
                          color: COLOR_PRIMARY,
                          fontSize: CommonTextStyles.TEXT_SIZE_14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    ));
  }

}
