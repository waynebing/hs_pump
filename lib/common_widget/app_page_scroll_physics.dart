import 'dart:io';

import 'package:flutter/material.dart';

/// 横向 [PageView] 滚动物理：iOS 使用 [ClampingScrollPhysics] 避免滑到屏幕边缘时
/// 与 [BouncingScrollPhysics] 回弹争抢，导致页面跳动且无法翻页。
abstract final class AppPageScrollPhysics {
  static ScrollPhysics horizontal({ScrollPhysics? parent}) {
    if (Platform.isIOS) {
      return const PageScrollPhysics(parent: ClampingScrollPhysics());
    }
    return PageScrollPhysics(parent: parent);
  }

  static ScrollPhysics enabled(bool scrollEnabled) {
    if (!scrollEnabled) {
      return const NeverScrollableScrollPhysics();
    }
    return horizontal();
  }
}

/// 监听横向 PageView 是否处于用户拖拽中，供外部跳过 programmatic [PageController.jumpToPage]。
mixin HorizontalPageDragGuard<T extends StatefulWidget> on State<T> {
  bool horizontalPageUserDragging = false;

  bool onHorizontalPageScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.horizontal) {
      return false;
    }
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      horizontalPageUserDragging = true;
    } else if (notification is ScrollEndNotification) {
      horizontalPageUserDragging = false;
    }
    return false;
  }

  Widget wrapHorizontalPageView(Widget pageView) {
    return NotificationListener<ScrollNotification>(
      onNotification: onHorizontalPageScrollNotification,
      child: pageView,
    );
  }
}
