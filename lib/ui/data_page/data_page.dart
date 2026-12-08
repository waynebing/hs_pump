import 'dart:async';

import 'package:ecare_health_flutter/common_widget/page_top_right_gradient.dart';
import 'package:ecare_health_flutter/common_widget/app_page_scroll_physics.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/common_styles.dart';
import 'package:ecare_health_flutter/ui/bgm_glucose/bgm_glucose_page.dart';
import 'package:ecare_health_flutter/ui/biochemical/biochemical_page.dart';
import 'package:ecare_health_flutter/ui/glucose_measure/glucose_view.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/utouch_insulin_pump_logic.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/utouch_insulin_pump_view.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_sn_bind_coordinator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'data_logic.dart';
import 'data_state.dart';

//数据页面
class DataPage extends StatefulWidget {
  const DataPage({super.key});

  @override
  DataPageState createState() => DataPageState();
}

class DataPageState extends State<DataPage> with AutomaticKeepAliveClientMixin, WidgetsBindingObserver{
  final DataLogic logic = Get.put(DataLogic());
  final DataState state = Get.find<DataLogic>().state;
  final ScrollController _tabScrollController = ScrollController();
  final List<GlobalKey> _tabItemKeys = [];

  @override
  bool get wantKeepAlive => true;

  GlobalKey _tabKey(int index) {
    while (_tabItemKeys.length <= index) {
      _tabItemKeys.add(GlobalKey());
    }
    return _tabItemKeys[index];
  }

  @override
  void initState() {
    WidgetsBinding.instance.addObserver(this);
    super.initState();
  }

  @override
  void dispose() {
    _tabScrollController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onPageChanged(int index) {
    if (state.currentIndex == index) {
      return;
    }
    final int previous = state.currentIndex;
    state.currentIndex = index;
    logic.update();
    _ensureTabVisible(index);
    _notifyPumpPageVisibility(previous: previous, current: index);
  }

  void _onTabTap(int pageIndex) {
    final int previous = state.currentIndex;
    state.currentIndex = pageIndex;
    logic.pageController.jumpToPage(pageIndex);
    _ensureTabVisible(pageIndex);
    _notifyPumpPageVisibility(previous: previous, current: pageIndex);
    logic.update();
  }

  void _notifyPumpPageVisibility({
    required int previous,
    required int current,
  }) {
    final bool leftPump = previous >= 0 &&
        previous < state.pages.length &&
        state.pages[previous] is UtouchInsulinPumpPage &&
        previous != current;
    if (leftPump) {
      if (Get.isRegistered<UtouchInsulinPumpLogic>()) {
        unawaited(Get.find<UtouchInsulinPumpLogic>().onPageHidden());
      } else {
        unawaited(UtouchPumpSnBindCoordinator.instance.pauseOnPageHidden());
      }
    }
    if (current >= 0 &&
        current < state.pages.length &&
        state.pages[current] is UtouchInsulinPumpPage) {
      registerUtouchInsulinPumpLogicIfNeeded();
      unawaited(Get.find<UtouchInsulinPumpLogic>().onPageVisible());
    }
  }

  void _ensureTabVisible(int tabIndex) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tabContext = _tabKey(tabIndex).currentContext;
      if (tabContext == null) {
        return;
      }
      Scrollable.ensureVisible(
        tabContext,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        alignment: 0.5,
      );
    });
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
    return GetBuilder<DataLogic>(builder: (logic) {
      return Scaffold(
        backgroundColor: COLOR_PAGE_BACKGROUND,
        body: SafeArea(
          bottom: true,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const PageTopRightGradient(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (state.hasTab)
                    SizedBox(
                      height: 48.w,
                      width: double.infinity,
                      child: _buildTitle(),
                    ),
                  Expanded(
                    child: PageView(
                      controller: logic.pageController,
                      onPageChanged: _onPageChanged,
                      physics: state.hasTab
                          ? AppPageScrollPhysics.enabled(
                              state.pageViewScrollEnabled,
                            )
                          : const NeverScrollableScrollPhysics(),
                      children: state.pages,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildTitle() {
    return SizedBox(
      width: double.infinity,
      height: 48.w,
      child: SingleChildScrollView(
        controller: _tabScrollController,
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: _tabWidgetList(),
        ),
      ),
    );
  }

  List<Widget> _tabWidgetList() {
    List<Widget> list = [];
    int tabIndex = 0;
    if (state.mBloodLipidDeviceList.isNotEmpty) {
      list.add(_bgmTabWidget(tabIndex++));
    }
    list.add(_cgmTabWidget(tabIndex++));
    if (state.mUtouchPumpDeviceList.isNotEmpty) {
      list.add(_utouchPumpTabWidget(tabIndex++));
    }
    if (state.mBloodLipidDeviceList.isNotEmpty) {
      list.add(_bloodLipidTabWidget(tabIndex++));
    }
    return list;
  }

  Widget _wrapTabItem(int tabIndex, Widget child) {
    return KeyedSubtree(
      key: _tabKey(tabIndex),
      child: child,
    );
  }

  //CGM血糖tab
  Widget _cgmTabWidget(int tabIndex) {
    final pageIndex = state.pages.indexWhere((page) => page is GlucoseMeasurePage);
    final isSelected = state.currentIndex == pageIndex;
    return _wrapTabItem(
      tabIndex,
      InkWell(
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      onTap: () => _onTabTap(pageIndex),
      child: Container(
        margin: EdgeInsets.only(left: 32.w),
        height: double.infinity,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'CGM血糖',
              style: DataStyles().getDataTabStyle(isSelected),
            ),
            Container(
              width: 32.w,
              height: 4.w,
              margin: EdgeInsets.only(top: 6.w),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.all(
                  Radius.circular(
                    3.w,
                  ),
                ),
                gradient: isSelected
                    ? const LinearGradient(
                  begin: Alignment.centerRight,
                  end: Alignment.centerLeft,
                  colors: [COLOR_PRIMARY, Color(0xFF6AA5FF)],
                ) : null,
              ),
            )
          ],
        ),
      ),
    ),
    );
  }

  Widget _utouchPumpTabWidget(int tabIndex) {
    final pageIndex = state.pages.indexWhere((page) => page is UtouchInsulinPumpPage);
    final isSelected = state.currentIndex == pageIndex;
    return _wrapTabItem(
      tabIndex,
      InkWell(
        highlightColor: Colors.transparent,
        splashColor: Colors.transparent,
        onTap: () => _onTabTap(pageIndex),
        child: Container(
          margin: EdgeInsets.only(left: 32.w),
          height: double.infinity,
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '胰岛素泵',
                style: DataStyles().getDataTabStyle(isSelected),
              ),
              Container(
                width: 32.w,
                height: 4.w,
                margin: EdgeInsets.only(top: 6.w),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.all(Radius.circular(3.w)),
                  gradient: isSelected
                      ? const LinearGradient(
                          begin: Alignment.centerRight,
                          end: Alignment.centerLeft,
                          colors: [COLOR_PRIMARY, Color(0xFF6AA5FF)],
                        )
                      : null,
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  //BGM血糖tab
  Widget _bgmTabWidget(int tabIndex) {
    final pageIndex = state.pages.indexWhere((page) => page is BgmGlucosePage);
    final isSelected = state.currentIndex == pageIndex;
    return _wrapTabItem(
      tabIndex,
      InkWell(
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      onTap: () => _onTabTap(pageIndex),
      child: Container(
        height: double.infinity,
        alignment: Alignment.center,
        padding: EdgeInsets.only(left: 12.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'BGM血糖',
              style: DataStyles().getDataTabStyle(isSelected),
            ),
            Container(
              width: 32.w,
              height: 4.w,
              margin: EdgeInsets.only(top: 6.w),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.all(
                  Radius.circular(
                    3.w,
                  ),
                ),
                gradient: isSelected
                    ? const LinearGradient(
                  begin: Alignment.centerRight,
                  end: Alignment.centerLeft,
                  colors: [COLOR_PRIMARY, Color(0xFF6AA5FF)],
                ) : null,
              ),
            )
          ],
        ),
      ),
    ),
    );
  }

  //血脂/其他数据tab
  Widget _bloodLipidTabWidget(int tabIndex) {
    final pageIndex = state.pages.indexWhere((page) => page is BiochemicalPage);
    final isSelected = state.currentIndex == pageIndex;
    return _wrapTabItem(
      tabIndex,
      InkWell(
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      onTap: () => _onTabTap(pageIndex),
      child: Container(
        height: double.infinity,
        alignment: Alignment.center,
        margin: EdgeInsets.only(left:32.w),
        padding: EdgeInsets.only(right: 12.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '血脂/其他',
              style: DataStyles().getDataTabStyle(isSelected),
            ),
            Container(
              width: 32.w,
              height: 4.w,
              margin: EdgeInsets.only(top: 6.w),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.all(
                  Radius.circular(
                    3.w,
                  ),
                ),
                gradient: isSelected
                    ? const LinearGradient(
                  begin: Alignment.centerRight,
                  end: Alignment.centerLeft,
                  colors: [COLOR_PRIMARY, Color(0xFF6AA5FF)],
                ) : null,
              ),
            )
          ],
        ),
      ),
    ),
    );
  }
}
