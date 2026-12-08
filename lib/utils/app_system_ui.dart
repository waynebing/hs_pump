import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// App 系统栏统一约定。
///
/// - Android 认 [SystemUiOverlayStyle.statusBarIconBrightness]
/// - iOS 认 [SystemUiOverlayStyle.statusBarBrightness]（二者语义相反，缺一会“看不见字”）
/// - 默认对齐 MainActivity ImmersionBar：深色字 + 隐藏底部虚拟导航键
abstract final class AppSystemUi {
  /// 浅色页面：深色状态栏文字。
  static const SystemUiOverlayStyle lightContent = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarIconBrightness: Brightness.dark,
  );

  /// 深色页面：浅色状态栏文字。
  static const SystemUiOverlayStyle darkContent = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarIconBrightness: Brightness.light,
  );

  /// 启动页等需要白底状态栏色块时（仅 Android 明显）。
  static const SystemUiOverlayStyle splash = SystemUiOverlayStyle(
    statusBarColor: Colors.white,
    systemNavigationBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarIconBrightness: Brightness.dark,
  );

  /// 恢复 App 默认：浅色内容样式 + 只显示顶栏（隐藏底部虚拟键）。
  static void restoreAppDefault() {
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: const [SystemUiOverlay.top],
    );
    SystemChrome.setSystemUIOverlayStyle(lightContent);
  }

  static void applyLightContent() {
    SystemChrome.setSystemUIOverlayStyle(lightContent);
  }

  static void applyDarkContent({bool edgeToEdge = false}) {
    if (edgeToEdge) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    SystemChrome.setSystemUIOverlayStyle(darkContent);
  }

  static void applySplash() {
    SystemChrome.setSystemUIOverlayStyle(splash);
  }
}
