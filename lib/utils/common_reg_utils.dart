class CommonRegUtils {
  ///手机号验证
  static bool isPhone(String input) {
    var mobile = RegExp(
        r'(13[0-9]|14[01456879]|15[0-35-9]|16[2567]|17[0-8]|18[0-9]|19[0-35-9])\d{8}');
    return mobile.hasMatch(input);
  }

  ///邮箱验证
  static bool isEmail(String input) {
    final email = RegExp(
        r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$');
    return email.hasMatch(input);
  }
}
