import 'dart:math';
import 'dart:collection';
import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';


/// Wraps the [child] in a [AnimatedContainer] that adjusts its bottom [padding] to accommodate the on-screen keyboard.
/// Unlike a [Scaffold], it only insets by the actual amount obscured by the keyboard.
/// If [autoScroll] is true and the [child] contains a focused widget such as a [TextField],
/// automatically scrolls so that it is just visible above the keyboard, plus any additional [focusPadding].
class KeyboardAvoiderLogin extends StatefulWidget {
  /// The child to embed. If the [child] is not a [ScrollView], it is automatically embedded in a [SingleChildScrollView].
  /// If the [child] is a [ScrollView], it must have a [ScrollController].
  final Widget child;

  /// Duration of the resize animation. Defaults to 100ms. To disable, set to [Duration.zero].
  final Duration duration;

  /// Animation curve. Defaults to [easeOut]
  final Curve curve;

  /// Whether to auto-scroll to the focused widget after the keyboard appears. Defaults to false.
  /// Could be expensive because it searches all the child objects in this widget's render tree.
  final bool autoScroll;

  /// Space to put between the focused widget and the top of the keyboard. Defaults to 12.
  /// Useful in case the focused widget is inside a parent widget that you also want to be visible.
  final double focusPadding;

  KeyboardAvoiderLogin({
    Key? key,
    required this.child,
    this.duration = const Duration(milliseconds: 100),
    this.curve = Curves.easeOut,
    this.autoScroll = false,
    this.focusPadding = 20.0,
  })  : assert(child is ScrollView ? child.controller != null : true),
        super(key: key);

  @override
  _KeyboardAvoiderLoginState createState() => _KeyboardAvoiderLoginState();
}

class _KeyboardAvoiderLoginState extends State<KeyboardAvoiderLogin>
    with WidgetsBindingObserver {
  final _animationKey = GlobalKey<ImplicitlyAnimatedWidgetState>();
  Function(AnimationStatus)? _animationListener;
  late ScrollController _scrollController;
  double _overlap = 0.0;

  late bool isInit;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance!.addObserver(this);
    isInit = true;
  }

  @override
  void dispose() {
    WidgetsBinding.instance!.removeObserver(this);
    _animationKey.currentState?.animation
        .removeStatusListener(_animationListener!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Add a status listener to the animation after the initial build.
    // Wait a frame so that _animationKey.currentState is not null.
    if (_animationListener == null) {
      WidgetsBinding.instance!.addPostFrameCallback((_) {
        _animationListener = _animationStatusChanged;
        _animationKey.currentState!.animation
            .addStatusListener(_animationListener!);
      });
    }

    // If [child] is a [ScrollView], get its [ScrollController]
    // and embed the [child] directly in an [AnimatedContainer].
    if (widget.child is ScrollView) {
      var scrollView = widget.child as ScrollView;
      _scrollController = scrollView.controller!;
      return _buildAnimatedContainer(widget.child);
    }

    // If [child] is not a [ScrollView], and [autoScroll] is true,
    // embed the [child] in a [SingleChildScrollView] to make
    // it possible to scroll to the focused widget.
    if (widget.autoScroll) {
      _scrollController = ScrollController();
      return _buildAnimatedContainer(LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            controller: _scrollController,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight,
              ),
              child: widget.child,
            ),
          );
        },
      ));
    }

    // Just embed the [child] directly in an [AnimatedContainer].
    return _buildAnimatedContainer(widget.child);
  }

  /// WidgetsBindingObserver

  @override
  void didChangeMetrics() {
    //Need to wait a frame to get the new size
    WidgetsBinding.instance!.addPostFrameCallback((_) {
      ///避免初始化页面计算遮挡高度
      if (!isInit&&mounted) {
        _resize();
      }
      isInit = false;
    });
  }

  /// AnimationStatus

  void _animationStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      final keyboardVisible = MediaQuery.of(context).viewInsets.bottom > 0.0;
      if (keyboardVisible) {
        _keyboardShown();
      }
    }
  }

  /// Private

  Widget _buildAnimatedContainer(Widget child) {
    return AnimatedContainer(
      key: _animationKey,
      padding: EdgeInsets.only(bottom: _overlap),
      duration: widget.duration,
      curve: widget.curve,
      child: child,
    );
  }

  void _resize() {
    if (context == null) {
      return;
    }

    // Calculate Rect of widget on screen
    final object = context.findRenderObject();
    final box = object as RenderBox;
    final offset = box.localToGlobal(Offset.zero);
    final widgetRect = Rect.fromLTWH(
      offset.dx,
      offset.dy,
      box.size.width,
      box.size.height,
    ); //根据以屏幕左上角为坐标系圆点，分别设置上下左右四个方向距离；

    // Calculate top of keyboard
    final mediaQuery = MediaQuery.of(context);
    final screenSize = mediaQuery.size;//屏幕大小
    final screenInsets = mediaQuery.viewInsets;// 被系统遮挡的部分，通常指键盘，弹出键盘，viewInsets.bottom表示键盘的高度
    final keyboardTop = screenSize.height - screenInsets.bottom;//viewInsets.bottom表示键盘的高度

    // If widget is entirely covered by keyboard, do nothing
    if (widgetRect.top > keyboardTop) {
      return;
    }

    // If widget is partially obscured by the keyboard, adjust bottom padding to fully expose it
    final overlap = max(0.0, widgetRect.bottom - keyboardTop);
    // print('被盖住的部分  $overlap');
    // print('被盖住的部分全局变量_  $_overlap');
    if (overlap != _overlap) {
      setState(() {
        _overlap = overlap;
      });
    }
  }

  void _keyboardShown() {
    // If auto scroll is not enabled, do nothing
    if (!widget.autoScroll) {
      return;
    }
    // Need to wait a frame to get the new size
    WidgetsBinding.instance!.addPostFrameCallback((_) {
      _scrollToFocusedObject();
    });
  }

  void _scrollToFocusedObject() {
    if (context == null) {
      return;
    }

    final focused = _findFocusedObject(context.findRenderObject()!);
    _scrollToObject(focused!);
  }

  /// Finds the first focused [RenderEditable] child of [root] using a breadth-first search.
  RenderBox? _findFocusedObject(RenderObject root) {
    final q = Queue<RenderObject>();
    q.add(root);
    while (q.isNotEmpty) {
      final node = q.removeFirst();
      if (node is RenderEditable && node.hasFocus) {
        return node;
      }
      node.visitChildren((child) {
        q.add(child);
      });
    }
    return null;
  }

//   void _scrollToObject(RenderBox object) {
//     // Calculate the offset needed to show the object in the [ScrollView]
//     // so that its bottom touches the top of the keyboard.
//     final mediaQuery = MediaQuery.of(context);
//     var screenHeight = mediaQuery.size.height;
// //    print('可滚动的高度${scrollHeight}');
//     var selectViewHeight = object.size.height;//选中控件的高度
//    print('选中控件的高度${selectViewHeight}');
//     var selectViewCoordinateY = object.localToGlobal(Offset(0.0, object.size.height)).dy; //获得控件正下方的坐标：
//    print('选中控件的下方坐标${selectViewCoordinateY}');
//     var keyboardHeight =  MediaQuery.of(context).viewInsets.bottom;
//     var offset = 0.0;
//     var showHeight = screenHeight- keyboardHeight;//未被键盘挡住的高度
//     if(selectViewCoordinateY>showHeight){
//       offset =selectViewCoordinateY-keyboardHeight+selectViewHeight+_scrollController.position.pixels;
//     }
//    print('滑动距离${offset}');
//    print('滑动距离_${_scrollController.position}');
//    print('滑动距离_${_scrollController.position.pixels}');
//     if (offset > _scrollController.position.pixels) {
//       var scrollOffset =  offset- _scrollController.position.pixels;
// //      print('滑动真实距离${scrollOffset}');
//       _scrollController.position.moveTo(
//         scrollOffset,
//         duration: widget.duration,
//         curve: widget.curve,
//       );
//     }
//   }

  void _scrollToObject(RenderObject object) {
    // Calculate the offset needed to show the object in the [ScrollView]
    // so that its bottom touches the top of the keyboard.
    final viewport = RenderAbstractViewport.of(object);
    final offset = viewport!.getOffsetToReveal(object, 1.0).offset + widget.focusPadding;

    // If the object is covered by the keyboard, scroll to reveal it,
    // and add [focusPadding] between it and top of the keyboard.
    if (offset > _scrollController.position.pixels) {
      _scrollController.position.moveTo(
        offset,
        duration: widget.duration,
        curve: widget.curve,
      );
    }
  }
}
