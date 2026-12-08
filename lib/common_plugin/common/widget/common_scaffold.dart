import 'package:ecare_health_flutter/common_plugin/common_utils/create_material_color_util.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

///带返回、右侧icon的白色背景Scaffold
class CommonScaffold extends Scaffold {
  CommonScaffold({
    required BuildContext context,
    required String title,
    required Widget body,
    TextStyle? titleTextStyle,
    bool? isExitApp,
    Color? backgroundColor,
    Widget? leftImage,
    double? elevation,
    VoidCallback? backPress,
    List<Widget>? rightWidgets,
    bool? needSafeArea = true,
  }) : super(
            resizeToAvoidBottomInset: false,
            appBar: AppBar(
              elevation: elevation ?? 1,
              backgroundColor:
                  backgroundColor ?? createMaterialColor(Colors.white),
              title: Text(title,
                  style: titleTextStyle ??
                      TextStyle(
                          color: Color(0xFF111111),
                          fontSize: 18.w,
                          fontWeight: FontWeight.w500)),
              centerTitle: true,
              leading: IconButton(
                padding: EdgeInsets.only(left: 16.w),
                alignment: Alignment.centerLeft,
                splashColor: Colors.transparent,
                onPressed: backPress ??
                    () {
                      if (isExitApp == null || !isExitApp) {
                        Navigator.pop(context);
                      } else {
                        SystemChannels.platform
                            .invokeMethod('SystemNavigator.pop'); //退出应用
                      }
                    },
                icon: leftImage ??
                    Image.asset(
                      'images/page_back.png',
                      height: 18.w,
                      width: 18.w,
                    ),
              ),
              actions: rightWidgets,
            ),
            backgroundColor: backgroundColor ?? Colors.white,
            body: needSafeArea! ? SafeArea(child: body) : body);
}

///带返回、右侧icon的自定义背景Scaffold
class CommonCustomScaffold extends Scaffold {
  CommonCustomScaffold({
    required BuildContext context,
    required String title,
    required Widget body,
    bool isShowBack = true,
    bool? isExitApp,
    Color? navBackgroundColor,
    Color? titleColor,
    TextStyle? titleTextStyle,
    Widget? leftImage,
    Color? leftImageColor,
    VoidCallback? onLeftPressed,
    Color? pageBackgroundColor,
    Widget? floatingActionButton,
    List<Widget>? rightWidgets,
    double? elevation,
    double? iconSize,
    Color? shapeColor,
    double? toolbarHeight,
    bool? needSafeArea = true,
    bool? resizeToAvoidBottomInset = false,
  }) : super(
          resizeToAvoidBottomInset: resizeToAvoidBottomInset,
          appBar: AppBar(
            toolbarHeight: toolbarHeight,
            elevation: elevation ?? 0,
            shadowColor: shapeColor,
            backgroundColor:
                navBackgroundColor ?? createMaterialColor(Colors.blueAccent),
            title: Text(
              title,
              style: titleTextStyle ??
                  TextStyle(
                    color: titleColor ?? Color(0xFFFFFFFF),
                    fontSize: 18.w,
                    fontWeight: FontWeight.w500,
                  ),
            ),
            centerTitle: true,
            leading: isShowBack
                ? IconButton(
                    padding: EdgeInsets.all(16.w),
                    alignment: Alignment.centerLeft,
                    splashColor: Colors.transparent,
                    iconSize: iconSize,
                    onPressed: () {
                      if (isExitApp == null || !isExitApp) {
                        if(onLeftPressed != null) {
                          onLeftPressed.call();
                        } else {
                          Navigator.pop(context);
                        }
                      } else {
                        SystemChannels.platform
                            .invokeMethod('SystemNavigator.pop'); //退出应用
                      }
                    },
                    icon: leftImage ??
                        Image.asset(
                          'images/page_back.png',
                          height: 18.w,
                          width: 18.w,
                          color: leftImageColor??Color(0xFFFFFFFF),
                        ),
                  )
                : Container(),
            actions: rightWidgets,
          ),
          backgroundColor: pageBackgroundColor,
          body: needSafeArea! ? SafeArea(child: body) : body,
          floatingActionButton: floatingActionButton,
        );
}

///不带AppBar的Scaffold
class CommonNoAppBarScaffold extends Scaffold {
  CommonNoAppBarScaffold({
    required BuildContext context,
    required Widget body,
    Color? backgroundColor,
    bool needAppBar = true,
    bool needSafeArea = true,
  }) : super(
            resizeToAvoidBottomInset: false,
            appBar: needAppBar?AppBar(
              elevation: 0,
              toolbarHeight: 0,
            ):null,
            backgroundColor: backgroundColor,
            body: needSafeArea ? SafeArea(child: body) : body);
}

///带返回、右侧icon、中间Widget的自定义背景Scaffold
class CommonCenterCustomScaffold extends Scaffold {
  CommonCenterCustomScaffold({
    required BuildContext context,
    required Widget body,
    bool isShowBack = true,
    bool? isExitApp,
    Color? navBackgroundColor,
    Color? titleColor,
    Image? leftImage,
    Color? pageBackgroundColor,
    Widget? floatingActionButton,
    Widget? centerContainer,
    List<Widget>? rightWidgets,
    bool? needSafeArea = true,
  }) : super(
          resizeToAvoidBottomInset: false,
          appBar: AppBar(
            elevation: 0,
            backgroundColor:
                navBackgroundColor ?? createMaterialColor(Colors.white),
            title: centerContainer,
            centerTitle: true,
            leading: isShowBack
                ? IconButton(
                    padding: EdgeInsets.only(left: 16.w),
                    alignment: Alignment.centerLeft,
                    splashColor: Colors.transparent,
                    onPressed: () {
                      if (isExitApp == null || !isExitApp) {
                        Navigator.pop(context);
                      } else {
                        SystemChannels.platform
                            .invokeMethod('SystemNavigator.pop'); //退出应用
                      }
                    },
                    icon: leftImage ??
                        Image.asset(
                          'images/page_back.png',
                          height: 18.w,
                          width: 18.w,
                        ),
                  )
                : Container(),
            actions: rightWidgets,
          ),
          backgroundColor: pageBackgroundColor,
          body: needSafeArea! ? SafeArea(child: body) : body,
          floatingActionButton: floatingActionButton,
        );
}

//只带标题的白色背景Scaffold
class CommonWhiteScaffold extends Scaffold {
  CommonWhiteScaffold(
      {BuildContext? context,
        @required String? title,
        @required Widget? body,
        bool? isExitApp,
        Color backgroundColor = Colors.white})
      : super(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: createMaterialColor(Colors.white),
        title: Text(title!,
            style: TextStyle(color: Colors.black, fontSize: 16.sp)),
        centerTitle: true,
      ),
      backgroundColor: backgroundColor,
      body: SafeArea(child: body!));
}
