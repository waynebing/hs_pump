import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class HealthInstructionDialog extends Dialog {
  final VoidCallback? onOkTap;

  const HealthInstructionDialog({super.key, this.onOkTap});

  @override
  Widget build(BuildContext context) {
    double textSpanHeight = 1.8;
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          width: 300.w,
          height: 370.w,
          decoration: ShapeDecoration(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.all(
                Radius.circular(12.w),
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: EdgeInsets.only(top: 23.w),
                child: Text(
                  '说明',
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_16,
                      fontWeight: FontWeight.w600,
                      color: COLOR_313849),
                ),
              ),
              SizedBox(height: 8.w),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.only(left: 20.w,right: 20.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          style: TextStyle(height: 1),
                          children: [
                            TextSpan(
                              text: 'TIR：',
                              style: TextStyle(
                                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                                  fontWeight: FontWeight.w600,
                                  color: COLOR_131B2E,
                                  height: textSpanHeight),
                            ),
                            TextSpan(
                              text: '血糖控制的金标准，越高越好；',
                              style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_14,
                                color: COLOR_6B7280,
                                height: textSpanHeight,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text.rich(
                        TextSpan(
                          style: TextStyle(height: 1),
                          children: [
                            TextSpan(
                              text: 'TAR：',
                              style: TextStyle(
                                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                                  fontWeight: FontWeight.w600,
                                  color: COLOR_131B2E,
                                  height: textSpanHeight),
                            ),
                            TextSpan(
                              text: '血糖偏高的时间比例，长期高血糖负荷过重，会增加微血管病变的风险；',
                              style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_14,
                                color: COLOR_6B7280,
                                height: textSpanHeight,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text.rich(
                        TextSpan(
                          style: TextStyle(height: 1),
                          children: [
                            TextSpan(
                              text: 'TBR：',
                              style: TextStyle(
                                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                                  fontWeight: FontWeight.w600,
                                  color: COLOR_131B2E,
                                  height: textSpanHeight),
                            ),
                            TextSpan(
                              text: '血糖偏低的时间比例，低血糖风险需控制在安全范围4%内；',
                              style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_14,
                                color: COLOR_6B7280,
                                height: textSpanHeight,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text.rich(
                        TextSpan(
                          style: TextStyle(height: 1),
                          children: [
                            TextSpan(
                              text: 'CV：',
                              style: TextStyle(
                                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                                  fontWeight: FontWeight.w600,
                                  color: COLOR_131B2E,
                                  height: textSpanHeight),
                            ),
                            TextSpan(
                              text: '反映血糖“过山车”程度，大幅波动会伤害血管；',
                              style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_14,
                                color: COLOR_6B7280,
                                height: textSpanHeight,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text.rich(
                        TextSpan(
                          style: TextStyle(height: 1),
                          children: [
                            TextSpan(
                              text: 'GMI：',
                              style: TextStyle(
                                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                                  fontWeight: FontWeight.w600,
                                  color: COLOR_131B2E,
                                  height: textSpanHeight),
                            ),
                            TextSpan(
                              text: '基于CGM数据推算的糖化血红蛋白近似值，数值越低说明长期血糖控制越理想',
                              style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_14,
                                color: COLOR_6B7280,
                                height: textSpanHeight,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(height: 1,color: COLOR_E9E9E9),
              InkWell(
                highlightColor: Colors.transparent,
                splashColor: Colors.transparent,
                onTap: () {
                  onOkTap?.call();
                },
                child: Container(
                  width: double.infinity,
                  height: 48.w,
                  alignment: Alignment.center,
                  child: Text(
                    '好的，我已了解',
                    style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_16,
                        fontWeight: FontWeight.w600,
                        color: COLOR_PRIMARY),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
