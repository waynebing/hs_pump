import 'dart:async';

import 'package:ecare_health_flutter/appconfig.dart';
import 'package:ecare_health_flutter/common_widget/bottom_sheet_picker.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:wheel_picker/wheel_picker.dart';

//申请位置权限的提示弹窗
class LocationDialog {
  static final LocationDialog _instance = LocationDialog._internal();
  factory LocationDialog() => _instance;
  LocationDialog._internal();
  static LocationDialog get instance => _instance;

  // 当前显示的对话框上下文
  Completer<bool>? _currentDialogCompleter;
  BuildContext? _currentContext;

  /// 检查位置服务是否启用
  Future<bool> isLocationServiceEnabled() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      return serviceEnabled;
    } catch (e) {
      return false;
    }
  }

  /// 请求开启位置服务
  Future<bool> requestLocationService(BuildContext context) async {
    if (_currentDialogCompleter != null && !_currentDialogCompleter!.isCompleted) {
      final staleContext = _currentContext;
      if (staleContext == null || !staleContext.mounted) {
        _completeDialog(false);
      } else {
        return _currentDialogCompleter!.future;
      }
    }
    if (await isLocationServiceEnabled()) {
      return true;
    }
    // 创建新的Completer
    _currentDialogCompleter = Completer<bool>();
    _currentContext = context;
    // 显示对话框
    _showLocationServiceDialog(context);
    return _currentDialogCompleter!.future;
  }

  /// 显示位置服务对话框
  void _showLocationServiceDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false, // 防止点击外部关闭对话框
      builder: (BuildContext context) {
        return WillPopScope(
          onWillPop: () async => false, // 防止返回键关闭对话框
          child: AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8.w),
            ),
            title: Text(
              "位置服务",
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                fontWeight: FontWeight.bold,
                color: COLOR_333333,
              ),
            ),
            content: Text(
              "连接蓝牙设备需要开启位置服务",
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
                            _completeDialog(false);
                            Navigator.pop(context);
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
                            Navigator.pop(context);
                            try {
                              await Geolocator.openLocationSettings();
                              await Future.delayed(Duration(milliseconds: 500));
                              bool isEnabled = await isLocationServiceEnabled();
                              _completeDialog(isEnabled);
                            } catch (e) {
                              LogUtil().logE(tag: 'LocationDialog', msg: 'Error opening location settings: $e');
                              _completeDialog(false);
                            }
                          },
                          child: Container(
                            height: 55.w,
                            alignment: Alignment.center,
                            child: Text(
                              '去设置',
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
          ),
        );
      },
    ).then((_) {
      // 对话框被意外关闭时的处理
      if (!_currentDialogCompleter!.isCompleted) {
        _completeDialog(false);
      }
    });
  }

  /// 完成对话框操作
  void _completeDialog(bool result) {
    if (_currentDialogCompleter != null && !_currentDialogCompleter!.isCompleted) {
      _currentDialogCompleter!.complete(result);
    }
    _currentDialogCompleter = null;
    _currentContext = null;
  }

  /// 检查并请求位置服务
  Future<bool> checkAndRequestLocationService(BuildContext context) async {
    if (await isLocationServiceEnabled()) {
      return true;
    }
    return await requestLocationService(context);
  }
}

//性别选择弹窗
class SexChooseDialog {
  static final SexChooseDialog _instance = SexChooseDialog._internal();
  factory SexChooseDialog() => _instance;
  static SexChooseDialog get instance => _instance;
  SexChooseDialog._internal() {
    wheelStyle = WheelPickerStyle(
      itemExtent: 35.w, //item高度
      squeeze: 1.0,
      diameterRatio: 3,//曲率
      surroundingOpacity: 0.2,//未选中项的不透明度
      magnification: 1.06,//选中项的放大系数
    );
  }

  Function(String)? onOkTap;
  List<String> sexList = ['男','女'];
  //性别文字
  String sexText = '';
  //性别
  String sex = '2';
  int selectSexIndex = 0;
  late WheelPickerStyle wheelStyle;
  late WheelPickerController wheelController;

  void showSexChooseDialog(Function(String)? onOkTap, HSPatientModelData? patient) {
    sex = patient?.sex ?? '2';
    sexText = _parsePatientSex(sex);
    selectSexIndex = sexList.indexWhere((sexText) => sexText == _parsePatientSex(sex));
    this.onOkTap = onOkTap;
    wheelController = WheelPickerController(
        itemCount: sexList.length, initialIndex: selectSexIndex);

    showModalBottomSheet(
      context: AppConfig.navigatorKey.currentContext!,
      isDismissible: false,
      enableDrag: false,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(8.w),
        ),
      ),
      builder: (context) {
        return SizedBox(
          height: 374.w,
          child: Column(
            children: [
              //弹窗标题
              _titleWidget(context),
              _tipWidget(),
              //滚轮选择widget
              _categoryWheel(),
              _nextButton(context),
            ],
          ),
        );
      },
    );
  }

  Widget _titleWidget(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 56.w,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Positioned(
            child: Center(
              child: Text(
                '请选择性别',
                style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_18,
                    color: COLOR_242424),
              ),
            ),
          ),
          Positioned(
            top: 0.w,
            bottom: 0.w,
            right: 0.w,
            child: InkWell(
              highlightColor: Colors.transparent,
              splashColor: Colors.transparent,
              onTap: () {
                Navigator.pop(context);
              },
              child: Container(
                alignment: Alignment.center,
                padding: EdgeInsets.only(left: 25.w, right: 16.w),
                child: Text(
                  '取消',
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_16,
                      color: COLOR_5E5E5E),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tipWidget() {
    return SizedBox(
      width: double.infinity,
      height: 56.w,
      child: Center(
        child: Text(
          '为了更好评估您的尿酸水平，请选择性别',
          style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: COLOR_242424),
        ),
      ),
    );
  }

  Widget _categoryWheel() {
    return SizedBox(
      width: double.infinity,
      height: 190.w,
      child: Stack(
        fit: StackFit.expand,
        children: [
          WheelPicker(
            builder: (context, index) {
              return Text(
                sexList[index],
                style: TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_16),
              );
            },
            selectedIndexColor: COLOR_242424,
            controller: wheelController,
            looping: false,
            style: wheelStyle,
            onIndexChanged: (index, interactionType) {
              selectSexIndex = index;
            },
          ),
        ],
      ),
    );
  }

  //下一步按钮
  Widget _nextButton(BuildContext context) {
    return CommonStyleButton(
      style: CommonButtonStyles.mainButtonStyle,
      onPressed: () {
        Navigator.pop(context);
        if(sexList[selectSexIndex] != sexText) {
          selectSex(sexList[selectSexIndex]);
          onOkTap?.call(sex);
        }
      },
      child: Text(
        '确认',
        style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16, color: Colors.white),
      ),
    );
  }

  String _parsePatientSex(String sex) {
    if(sex.isEmpty) {
      return '请选择';
    } else if(sex == '0') {
      return '男';
    } else if(sex == '1') {
      return '女';
    } else {
      return '请选择';
    }
  }

  void selectSex(String sex) {
    sexText = sex;
    if(sex == '男') {
      this.sex = '0';
    } else if(sex == '女') {
      this.sex = '1';
    } else {
      this.sex = '2';
    }
  }
}