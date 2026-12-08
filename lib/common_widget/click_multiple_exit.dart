//再按一次返回退出应用
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ClickMultipleExit extends StatelessWidget {
  DateTime? _lastPressedAdt; //上次点击时间 初始化的时候是空，下面会做判断
  final Widget child;

  ClickMultipleExit({Key? key, required this.child}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () {
        if (_lastPressedAdt == null ||
            DateTime.now().difference(_lastPressedAdt!) > Duration(seconds: 1)) {
          //两次点击时间间隔超过1秒则重新计时
          _lastPressedAdt = DateTime.now();
          ToastUtil.showToast('再按一次退出应用');
          return Future<bool>.value(false);
        }
        SystemChannels.platform
            .invokeMethod('SystemNavigator.pop'); //退出应用
        return Future<bool>.value(false);
      },
      child: child,
    );
  }
}
