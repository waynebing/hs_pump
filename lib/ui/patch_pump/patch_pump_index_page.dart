import 'dart:io';

import 'package:ecare_health_flutter/channels/back_desktop_channel.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_index_logic.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// 贴敷式胰岛素泵独立首页壳。底栏对照原型 `bottomnav`（数据 / 我的）。
class PatchPumpIndexPage extends StatefulWidget {
  const PatchPumpIndexPage({super.key});

  @override
  State<PatchPumpIndexPage> createState() => _PatchPumpIndexPageState();
}

class _PatchPumpIndexPageState extends State<PatchPumpIndexPage> {
  final PatchPumpIndexLogic logic = Get.put(PatchPumpIndexLogic());
  bool _showBleMask = false;

  @override
  void dispose() {
    if (Get.isRegistered<PatchPumpIndexLogic>()) {
      Get.delete<PatchPumpIndexLogic>();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<PatchPumpIndexLogic>(
      builder: (_) {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: patchPumpHomeOverlayStyle,
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            backgroundColor: patchPumpHomeBg,
            body: Stack(
              children: [
                Column(
                  children: [
                    Expanded(
                      child: SafeArea(
                        top: false,
                        bottom: false,
                        child: WillPopScope(
                          onWillPop: () {
                            if (Platform.isAndroid) {
                              BackDesktopChannel().backToDesktop();
                            }
                            return Future<bool>.value(false);
                          },
                          child: PatchPumpPage(
                            tabIndex: logic.selectedIndex,
                            onShowData: () =>
                                logic.onItemTaped(PatchPumpIndexLogic.tabData),
                            onBleMaskChanged: (show) {
                              if (!mounted || _showBleMask == show) return;
                              setState(() => _showBleMask = show);
                            },
                          ),
                        ),
                      ),
                    ),
                    _buildBottomBar(),
                  ],
                ),
                if (_showBleMask)
                  const Positioned.fill(
                    child: PatchPumpHomeBleDisconnectMask(),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomBar() {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: patchPumpHomeBorder)),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottom > 0 ? bottom : 14.w),
        child: SizedBox(
          height: 64.w,
          child: Row(
            children: [
              Expanded(
                child: _buildTab(
                  index: PatchPumpIndexLogic.tabData,
                  icon: Icons.grid_view_rounded,
                  label: '数据',
                ),
              ),
              Expanded(
                child: _buildTab(
                  index: PatchPumpIndexLogic.tabSettings,
                  icon: Icons.person_outline,
                  label: '我的',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTab({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final bool selected = logic.selectedIndex == index;
    final color = selected ? patchPumpHomePrimary : patchPumpHomeTextWeak;
    return InkWell(
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      onTap: () => logic.onItemTaped(index),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 24.w, color: color),
          SizedBox(height: 3.w),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.w,
              height: 1,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
