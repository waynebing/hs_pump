class ClickUtils {
  static DateTime? _lastPressedAdt;

  static bool fastClick() {
    if (_lastPressedAdt == null ||
        DateTime.now().difference(_lastPressedAdt!) > Duration(seconds: 1)) {
      //两次点击时间间隔超过1秒则重新计时
      _lastPressedAdt = DateTime.now();
      return false;
    }
    return true;
  }
}
