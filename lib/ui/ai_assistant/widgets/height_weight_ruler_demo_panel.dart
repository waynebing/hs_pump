import 'package:ecare_health_flutter/ui/ai_assistant/widgets/sop_ruler_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Debug：身高 / 体重刻度尺，用于性能调试（与 SOP 问卷 [SopNumberRulerRow] 一致）。
class HeightWeightRulerDemoPanel extends StatefulWidget {
  const HeightWeightRulerDemoPanel({super.key});

  @override
  State<HeightWeightRulerDemoPanel> createState() =>
      _HeightWeightRulerDemoPanelState();
}

class _HeightWeightRulerDemoPanelState extends State<HeightWeightRulerDemoPanel> {
  int _height = 172;
  int _weight = 65;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(12.w, 0, 12.w, 8.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.w),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(8.w),
              border: Border.all(color: const Color(0xFFFED7AA)),
            ),
            child: Text(
              'DEBUG · 身高/体重刻度尺性能调试',
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF92400E),
              ),
            ),
          ),
          SizedBox(height: 8.w),
          SopNumberRulerRow(
            label: '身高',
            unit: 'cm',
            min: 1,
            max: 250,
            initialValue: _height,
            showScaleText: true,
            onChanged: (int v) => setState(() => _height = v),
          ),
          SizedBox(height: 10.w),
          SopNumberRulerRow(
            label: '体重',
            unit: 'kg',
            min: 1,
            max: 500,
            initialValue: _weight,
            showScaleText: true,
            onChanged: (int v) => setState(() => _weight = v),
          ),
        ],
      ),
    );
  }
}
