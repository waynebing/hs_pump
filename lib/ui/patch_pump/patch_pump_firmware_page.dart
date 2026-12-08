import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 对照原型抽屉「泵固件版本」进入后的版本展示页。
class PatchPumpFirmwarePage extends StatelessWidget {
  const PatchPumpFirmwarePage({super.key, this.firmwareVersion});

  final String? firmwareVersion;

  @override
  Widget build(BuildContext context) {
    final version = patchPumpDrawerFirmwareText(firmwareVersion);
    return PatchPumpScaffold(
      title: '泵固件版本',
      pageBackgroundColor: patchPumpHomeBg,
      navBackgroundColor: patchPumpHomeBg,
      body: ListView(
        padding: EdgeInsets.fromLTRB(16.w, 12.w, 16.w, 24.w),
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(16.w, 14.w, 16.w, 16.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.w),
              boxShadow: patchPumpHomeCardShadows(),
            ),
            child: Column(
              children: [
                Text(
                  '当前版本',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_13,
                    color: patchPumpHomeTextSub,
                    height: 1.45,
                  ),
                ),
                SizedBox(height: 8.w),
                Text(
                  version,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22.w,
                    fontWeight: FontWeight.w700,
                    color: patchPumpHomeTextMain,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
