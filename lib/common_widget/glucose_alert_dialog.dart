import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class GlucoseAlertDialog extends StatelessWidget {
  final String title;
  final String content;
  final VoidCallback? onOkTap;

  const GlucoseAlertDialog(
      {super.key, required this.title, required this.content, this.onOkTap});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: 280.w,
        height: 360.w,
        child: Stack(
          children: [
            Container(
              width: 280.w,
              height: 360.w,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24.w),
                color: Colors.transparent,
              ),
              child: Column(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          COLOR_FFECED,
                          Colors.white
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      borderRadius: BorderRadius.circular(28.w),
                    ),
                    width: 280.w,
                    height: 292.w,
                    child: Column(
                      children: [
                        SizedBox(height: 40.w),
                        // 警告图标
                        Image.asset(
                          ImageConfig.iconHypoglycemia,
                          width: 52.w,
                          height: 48.w,
                        ),
                        SizedBox(height: 24.w),
                        // 标题
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_16,
                            fontWeight: FontWeight.bold,
                            color: COLOR_131B2E,
                          ),
                        ),
                        // 描述文本
                        SizedBox(height: 12.w),
                        Container(
                          margin: EdgeInsets.symmetric(horizontal: 27.w),
                          child: Text(
                            content,
                            style: TextStyle(
                              fontSize: CommonTextStyles.TEXT_SIZE_14,
                              color: COLOR_6B7280,
                            ),
                          ),
                        ),
                        SizedBox(height: 24.w),
                        CommonStyleButton(
                          style: CommonButtonStyles.mainButtonStyle,
                          onPressed: () {
                            Navigator.pop(context);
                            onOkTap?.call();
                          },
                          child: Text(
                            '了解更多',
                            style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_16, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      Navigator.pop(context);
                    },
                    child: Container(
                      padding: EdgeInsets.all(20.w),
                      child: Image.asset(ImageConfig.iconCloseWhite,
                          width: 22.w, height: 22.w),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: Image.asset(
                ImageConfig.iconGlucoseAlert,
                width: 88.w,
                height: 100.w,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
