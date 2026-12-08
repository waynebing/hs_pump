import 'dart:async';

import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/common_styles.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/ai_assistant_logic.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/ai_assistant_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// 底栏展开快捷入口（高度高于 Tab 行，以容纳灰底方块按钮）。
class AiBottomExpandPanel extends StatelessWidget {
  const AiBottomExpandPanel({super.key});

  /// 展开面板高度：需容纳上图下文灰底方块，高于普通 Tab 行。
  static double get slotHeight => 120.w;

  /// 按钮内图标边长。
  static double get entryIconSize => 28.w;

  static const List<_ExpandEntryData> _entries = <_ExpandEntryData>[
    _ExpandEntryData(label: '拍饮食', icon: ImageConfig.iconAICamera, action: _ExpandAction.camera),
    // _ExpandEntryData(label: '相册', icon: ImageConfig.iconAIUploadImage, action: _ExpandAction.album),
    _ExpandEntryData(label: '上传报告', icon: ImageConfig.iconAIUploadDocument, action: _ExpandAction.file),
    _ExpandEntryData(label: '血糖分析', icon: 'images/ai_blood_analysis.png', action: _ExpandAction.glucose),
    // _ExpandEntryData(label: '饮食分析', icon: 'images/ai_diet_evaluation.png', action: _ExpandAction.diet),
  ];

  @override
  Widget build(BuildContext context) {
    final AiAssistantLogic logic = Get.find<AiAssistantLogic>();
    return Obx(() {
      logic.state.bottomInputPanelExpanded;
      return TapRegion(
        groupId: AiAssistantState.bottomChromeTapRegionGroup,
        child: Container(
          height: slotHeight,
          width: double.infinity,
          decoration: BoxDecoration(
            // 与助手对话气泡底色一致。
            color: COLOR_F7F7F7,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(16.w, 14.w, 16.w, 14.w),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int i = 0; i < _entries.length; i++) ...[
                  if (i > 0) SizedBox(width: 18.w),
                  Expanded(
                    child: _buildEntry(
                      label: _entries[i].label,
                      icon: _entries[i].icon,
                      onTap: () => _onEntryTap(logic, _entries[i].action),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    });
  }

  void _onEntryTap(AiAssistantLogic logic, _ExpandAction action) {
    logic.closeBottomExpandPanels();
    switch (action) {
      case _ExpandAction.camera:
        unawaited(logic.openCamera());
      case _ExpandAction.album:
        unawaited(logic.openAlbum());
      case _ExpandAction.file:
        unawaited(logic.doChooseFile());
      case _ExpandAction.glucose:
        logic.handleQuickEntryClick('Glucose_Analysis');
      case _ExpandAction.diet:
        logic.handleQuickEntryClick('Dietary_Assessment');
    }
  }

  /// 样式对齐 [AiAssistantPage._buildAttachmentEntry]：灰底圆角方块，图标在上、文字在下。
  Widget _buildEntry({
    required String label,
    required String icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14.w),
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: COLOR_FFFFFF,
          borderRadius: BorderRadius.circular(14.w),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(icon, width: entryIconSize, height: entryIconSize),
            SizedBox(height: 8.w),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AiAssistantStyles().getSmallBodyStyle(),
            ),
          ],
        ),
      ),
    );
  }
}

enum _ExpandAction { camera, album, file, glucose, diet }

class _ExpandEntryData {
  const _ExpandEntryData({
    required this.label,
    required this.icon,
    required this.action,
  });

  final String label;
  final String icon;
  final _ExpandAction action;
}
