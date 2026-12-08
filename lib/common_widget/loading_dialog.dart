import 'package:ecare_health_flutter/appconfig.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class LoadingDialogUtil {
  bool isShow = false;
  Route<dynamic>? _loadingRoute;
  NavigatorState? _navigator;

  static final LoadingDialogUtil _instance = LoadingDialogUtil._internal();
  factory LoadingDialogUtil() => _instance;
  LoadingDialogUtil._internal();
  static LoadingDialogUtil get instance => _instance;

  void showLoading(String content, bool isLoading,
      {VoidCallback? onOkTap,
      bool canClickBack = false,
      bool showCancel = false,
      VoidCallback? onCancelTap,
      String okText = '确定'}) {
    final navigator = AppConfig.navigatorKey.currentState;
    final context = AppConfig.navigatorKey.currentContext;
    if (navigator == null || context == null) {
      return;
    }

    // 如果之前已经展示过加载弹窗，精准移除旧 route，避免误关闭其它弹窗
    if (_loadingRoute != null) {
      try {
        _navigator?.removeRoute(_loadingRoute!);
      } catch (_) {}
      _loadingRoute = null;
      isShow = false;
    }

    _navigator = navigator;
    isShow = true;

    final route = DialogRoute(
      context: context,
      barrierDismissible: false, // 屏蔽点击对话框外部自动关闭
      builder: (context2) {
        return WillPopScope(
          onWillPop: () async {
            if (canClickBack) {
              isShow = false;
              _loadingRoute = null;
              return Future.value(true);
            } else {
              return Future.value(false); //屏蔽返回键
            }
          },
          child: LoadingDialog(
            content: content,
            isLoading: isLoading,
            onOkTap: onOkTap,
            showCancelButton: showCancel,
            onCancelTap: onCancelTap,
            okText: okText,
          ),
        );
      },
    );

    _loadingRoute = route;
    navigator.push(route).whenComplete(() {
      // 只有当本次 route 自己结束时才清理引用，避免并发 show/hide 互相覆盖
      if (identical(_loadingRoute, route)) {
        _loadingRoute = null;
        isShow = false;
      }
    });
  }

  void hideLoading() {
    final route = _loadingRoute;
    if (!isShow || route == null) return;
    isShow = false;
    _loadingRoute = null;
    try {
      _navigator?.removeRoute(route);
    } catch (_) {}
  }
}

class LoadingDialog extends Dialog {
  String content;
  bool isLoading;
  VoidCallback? onOkTap;
  VoidCallback? onCancelTap;
  bool showCancelButton;
  String okText;

  LoadingDialog(
      {super.key,
      required this.content,
      required this.isLoading,
      this.onOkTap,
      this.onCancelTap,
      this.showCancelButton = false,
      this.okText = '确定'});

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Center(
        child: Material(
          type: MaterialType.transparency,
          child: Center(
            child: Container(
              padding: EdgeInsets.only(
                  left: 20.w, right: 20.w, top: 10.w, bottom: 10.w),
              decoration: ShapeDecoration(
                color: COLOR_FEFEFE,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(8.w))),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                      width: 40.w,
                      height: 40.w,
                      child: CircularProgressIndicator(color: COLOR_7F7F7F)),
                  SizedBox(width: 10.w),
                  Text(
                    content,
                    style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_16,
                        color: COLOR_333333),
                  )
                ],
              ),
            ),
          ),
        ),
      );
    } else {
      return Center(
        child: Material(
          type: MaterialType.transparency,
          child: Center(
            child: Container(
              width: 300.w,
              decoration: ShapeDecoration(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(10.w))),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(height: 20.w),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      SizedBox(width: 20.w),
                      Text(
                        '提示',
                        style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_20,
                            fontWeight: FontWeight.w500,
                            color: COLOR_333333),
                      ),
                    ],
                  ),
                  SizedBox(height: 20.w),
                  Container(
                    margin: EdgeInsets.only(right: 20.w, left: 20.w),
                    child: Text(
                      content,
                      style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_16,
                          letterSpacing: 1.5,
                          color: COLOR_333333),
                    ),
                  ),
                  SizedBox(height: 20.w),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Visibility(
                        visible: showCancelButton,
                        child: InkWell(
                          highlightColor: Colors.transparent,
                          splashColor: Colors.transparent,
                          onTap: () {
                            onCancelTap?.call();
                          },
                          child: Container(
                            padding: EdgeInsets.all(25.w),
                            child: Text(
                              '取消',
                              style: TextStyle(
                                  fontSize: CommonTextStyles.TEXT_SIZE_16,
                                  color: COLOR_999999),
                            ),
                          ),
                        ),
                      ),
                      InkWell(
                        highlightColor: Colors.transparent,
                        splashColor: Colors.transparent,
                        onTap: () {
                          onOkTap?.call();
                        },
                        child: Padding(
                          padding: EdgeInsets.all(25.w),
                          child: Text(
                            okText,
                            style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_16,
                                color: COLOR_PRIMARY),
                          ),
                        ),
                      )
                    ],
                  )
                ],
              ),
            ),
          ),
        ),
      );
    }
  }
}
