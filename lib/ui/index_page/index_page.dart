import 'dart:io';

import 'package:ecare_health_flutter/channels/back_desktop_channel.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:ecare_health_flutter/appconfig.dart';
import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/ai_assistant_logic.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/widgets/ai_bottom_expand_panel.dart';
import 'index_logic.dart';
import 'index_state.dart';
import 'widgets/ai_nav_breathing_icon.dart';

class IndexPage extends StatefulWidget {
  const IndexPage({super.key});

  @override
  IndexPageState createState() => IndexPageState();
}

class IndexPageState extends State<IndexPage>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  final IndexLogic logic = Get.put(IndexLogic());
  final IndexState state = Get.find<IndexLogic>().state;

  int _mineTapCount = 0;
  DateTime? _lastMineTapAt;

  /// `ever` 监听 AI 底部展开态 → 刷新底栏；与 Ai 页、底栏的 build 顺序无关。
  Worker? _attachPanelEver;
  Worker? _moreMenuPanelEver;
  int _attachEverTries = 0;
  static const int _attachEverMaxTries = 120;

  @override
  void initState() {
    WidgetsBinding.instance.addObserver(this);
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bindAttachPanelEver());
  }

  void _bindAttachPanelEver() {
    if (!mounted) return;
    if (_attachPanelEver != null) return;
    if (!Get.isRegistered<AiAssistantLogic>()) {
      _attachEverTries++;
      if (_attachEverTries < _attachEverMaxTries) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _bindAttachPanelEver());
      }
      return;
    }
    _attachPanelEver = ever(
      Get.find<AiAssistantLogic>().state.attachmentPanelExpanded,
      (_) => _onAiBottomPanelChanged(),
    );
    _moreMenuPanelEver = ever(
      Get.find<AiAssistantLogic>().state.moreMenuPanelExpanded,
      (_) => _onAiBottomPanelChanged(),
    );
  }

  void _onAiBottomPanelChanged() {
    if (Get.isRegistered<IndexLogic>()) {
      Get.find<IndexLogic>().update();
    }
  }

  bool _isAiBottomPanelExpanded() {
    if (!Get.isRegistered<AiAssistantLogic>()) {
      return false;
    }
    return Get.find<AiAssistantLogic>().state.bottomInputPanelExpanded;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _attachPanelEver?.dispose();
    _moreMenuPanelEver?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifeState) async {
    super.didChangeAppLifecycleState(lifeState);
    if (lifeState == AppLifecycleState.resumed) {
      logic.screenResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    logic.setContext(context);
    return GetBuilder<IndexLogic>(builder: (logic) {
      final bool panelExpanded = _isAiBottomPanelExpanded();
      final bool hideBottomBar = state.selectedIndex == 1 && panelExpanded;

      return Scaffold(
        resizeToAvoidBottomInset: false,
        extendBody: true,
        backgroundColor: Colors.white,
        body: Stack(
          children: [
            Padding(
              padding: EdgeInsets.only(bottom: 32.w),
              child: SafeArea(
                bottom: false,
                child: WillPopScope(
                  onWillPop: () {
                    if (Platform.isAndroid) {
                      BackDesktopChannel().backToDesktop();
                    }
                    return Future<bool>.value(false);
                  },
                  child: Column(
                    children: [
                      Expanded(
                        child: IndexedStack(
                          index: state.selectedIndex,
                          sizing: StackFit.expand,
                          children: state.indexPages,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _buildBottomChrome(showExpandPanel: hideBottomBar),
            ),
          ],
        ),
      );
    });
  }

  /// 展开面板高度见 [AiBottomExpandPanel.slotHeight]；底栏图全高 90.w，二者在底部对齐切换。
  Widget _buildBottomChrome({required bool showExpandPanel}) {
    final double chromeHeight =
        showExpandPanel ? AiBottomExpandPanel.slotHeight : 90.w;
    return AnimatedContainer(
      duration: AiAssistantLogic.attachAnimDuration,
      curve: AiAssistantLogic.attachAnimCurve,
      height: chromeHeight,
      width: double.infinity,
      child: AnimatedSwitcher(
        duration: AiAssistantLogic.attachAnimDuration,
        switchInCurve: AiAssistantLogic.attachAnimCurve,
        switchOutCurve: AiAssistantLogic.attachAnimCurve,
        // 收起时不要把上一帧展开面板叠进矮容器，否则会越界闪红/黄条。
        layoutBuilder: (currentChild, previousChildren) {
          return currentChild ?? const SizedBox.shrink();
        },
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: child,
        ),
        child: showExpandPanel
            ? const AiBottomExpandPanel(key: ValueKey('ai_expand_panel'))
            : KeyedSubtree(
                key: const ValueKey('index_bottom_bar'),
                child: _buildIndexBottomBarContent(),
              ),
      ),
    );
  }

  Widget _buildIndexBottomBarContent() {
    if (Platform.isIOS) {
      // iOS：布局占位 70.w，底栏图 90.w 向上凸出，避免图片上方露出白底。
      return SizedBox(
        width: double.infinity,
        height: 90.w,
        child: OverflowBox(
          alignment: Alignment.bottomCenter,
          minHeight: 90.w,
          maxHeight: 90.w,
          child: SizedBox(
            width: double.infinity,
            height: 90.w,
            child: Stack(
              alignment: Alignment.bottomCenter,
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 90.w,
                  child: Image.asset(
                    ImageConfig.imgBottomBar,
                    fit: BoxFit.fill,
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: SizedBox(
                    height: 70.w,
                    child: _buildIndexBottomBarTabRow(),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ColoredBox(
      color: Colors.transparent,
      child: SizedBox(
        width: double.infinity,
        height: 90.w,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Image.asset(
              ImageConfig.imgBottomBar,
              fit: BoxFit.fill,
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SizedBox(
                height: 70.w,
                child: _buildIndexBottomBarTabRow(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIndexBottomBarTabRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        InkWell(
          highlightColor: Colors.transparent,
          splashColor: Colors.transparent,
          onTap: () {
            logic.onItemTaped(0);
          },
          child: Padding(
            padding: EdgeInsets.only(left: 40.w, right: 40.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  state.selectedIndex == 0
                      ? ImageConfig.dataSelected
                      : ImageConfig.dataNormal,
                  width: 18.w,
                  height: 21.w,
                ),
                Text(
                  '数据',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_12,
                    color: state.selectedIndex == 0
                        ? COLOR_PRIMARY
                        : COLOR_666666,
                  ),
                )
              ],
            ),
          ),
        ),
        InkWell(
          highlightColor: Colors.transparent,
          splashColor: Colors.transparent,
          onTap: () {
            logic.onItemTaped(1);
          },
          child: Padding(
            padding: EdgeInsets.only(left: 44.w, right: 44.w),
            child: _buildAiNavTabIcon(),
          ),
        ),
        InkWell(
          highlightColor: Colors.transparent,
          splashColor: Colors.transparent,
          onTap: () {
            if (AppConfig.env == Env.TEST) {
              final DateTime now = DateTime.now();
              if (_lastMineTapAt == null ||
                  now.difference(_lastMineTapAt!) >
                      const Duration(seconds: 2)) {
                _mineTapCount = 1;
              } else {
                _mineTapCount++;
              }
              _lastMineTapAt = now;
              if (_mineTapCount >= 5) {
                _mineTapCount = 0;
                _lastMineTapAt = null;
                Get.toNamed(Routes.BASE_URL_CONFIG_PAGE);
                return;
              }
            }
            logic.onItemTaped(2);
          },
          child: Padding(
            padding: EdgeInsets.only(left: 40.w, right: 40.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  state.selectedIndex == 2
                      ? ImageConfig.mineSelected
                      : ImageConfig.mineNormal,
                  width: 18.w,
                  height: 21.w,
                ),
                Text(
                  "我的",
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_12,
                    color: state.selectedIndex == 2
                        ? COLOR_PRIMARY
                        : COLOR_666666,
                  ),
                )
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAiNavTabIcon() {
    final double healthW = AiNavIconDesign.healthWidth.w;
    final double healthH = AiNavIconDesign.healthHeight.w;
    if (state.selectedIndex == 1) {
      return Image.asset(
        ImageConfig.aiHealthSelected,
        width: healthW,
        height: healthH,
        fit: BoxFit.fill,
      );
    }
    if (state.showAiTabBreathingHint) {
      return const AiNavBreathingIcon();
    }
    return Image.asset(
      ImageConfig.aiHealthNormal,
      width: healthW,
      height: healthH,
      fit: BoxFit.fill,
    );
  }

  @override
  bool get wantKeepAlive => true;
}
