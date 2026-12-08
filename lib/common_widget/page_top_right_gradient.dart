import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 页面右上角装饰渐变（与「我的」等页一致）：208×185，左下 #FFFFFF → 右上 #F7FFFC。
class PageTopRightGradient extends StatelessWidget {
  const PageTopRightGradient({
    super.key,
    this.top = 0,
  });

  static const double designWidth = 208;
  static const double designHeight = 185;

  /// 相对 [Stack] 顶部的偏移，默认贴顶（可延伸至状态栏下）。
  final double top;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top,
      right: 0,
      child: IgnorePointer(
        child: Container(
          width: designWidth.w,
          height: designHeight.w,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomLeft,
              end: Alignment.topRight,
              colors: [
                Color(0xFFFFFFFF),
                Color(0xFFF7FFFC),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
