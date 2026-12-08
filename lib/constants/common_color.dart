import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

// 主题色
const COLOR_PRIMARY = Color(0xFF0166FF);
// 页面背景色、导航背景色
const COLOR_PAGE_BACKGROUND = Color(0xFFFFFFFF);
// 菜单选中色
const COLOR_038DCD = Color(0xFF038DCD);
/// 曲线图表合格范围标识线颜色（如 3.9/10.0）
const COLOR_D0D0D0 = Color(0xFFD0D0D0);
/// 曲线图表纵网向格线颜色（比 [COLOR_D0D0D0] 更浅，减轻与主色线抢对比）
const COLOR_EBEEF2 = Color(0xFFEBEEF2);
/// 曲线图表外框线颜色（比 [COLOR_D0D0D0] 更浅，减轻硬边对比）
const COLOR_E0E2E5 = Color(0xFFE0E2E5);
/// 曲线图表达标区域渐变填充
const LinearGradient COLOR_LINE_AREA_GRADIENT = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  stops: [0.0, 0.5, 1.0],
  colors: [
    Color(0xFFFFFFFF),
    Color(0xFFFFFFFF),
    Color(0xFFFFFFFF),
  ],
);
/// 白色卡片四周阴影
List<BoxShadow> cardBoxShadows() => [
  BoxShadow(
    color: const Color(0x1A000000),
    blurRadius: 12.w,
    spreadRadius: 0,
    offset: Offset.zero,
  ),
];
//AI助手消息气泡背景色
const COLOR_F7F7F7 = Color(0xFFF7F7F7);

const COLOR_E8F4FC = Color(0xFFE8F4FC);
const COLOR_F5FAFD = Color(0xFFF5FAFD);
const COLOR_E5E5E5 = Color(0xFFE5E5E5);
const COLOR_101564 = Color(0xff101564);
const COLOR_797BAE = Color(0xff797bae);
const COLOR_EBEDF5 = Color(0xffebedf5);
const COLOR_333333 = Color(0xff333333);
const COLOR_000000 = Color(0xff000000);
const COLOR_B3B3B3 = Color(0xffb3b3b3);
const COLOR_EBEDF1 = Color(0xffebedf1);
const COLOR_878787 = Color(0xff878787);
const COLOR_4A4C5A = Color(0xff4a4c5a);
const COLOR_7F7F7F = Color(0xff7f7f7f);
const COLOR_A3A3A3 = Color(0xffa3a3a3);
const COLOR_E5E9F1 = Color(0xffe5e9f1);
const COLOR_888888 = Color(0xff888888);
const COLOR_DFE2EE = Color(0xffdfe2ee);
const COLOR_DFE4FF = Color(0xffdfe4ff);
const COLOR_FEFEFE = Color(0xfffefefe);
const COLOR_526FC5 = Color(0xff526fc5);
const COLOR_FCBF2C = Color(0xfffcbf2c);

const COLOR_5E5E5E = Color(0xff5e5e5e);
const COLOR_242424 = Color(0xff242424);
const COLOR_A00000 = Color(0x0A000000);
const COLOR_0B0E53 = Color(0xff0B0E53);
const COLOR_E9EDF7 = Color(0xffe9edf7);
const COLOR_DDDDDD = Color(0xffdddddd);
const COLOR_5945B6 = Color(0xff5945b6);
const COLOR_F5F5F5 = Color(0xfff5f5f5);
const COLOR_806372ED = Color(0xff6372ed);
const COLOR_009CABF7 = Color(0x009cabf7);
const COLOR_EAEDF4 = Color(0xffeaedf4);
const COLOR_F6F7FB = Color(0xfff6f7fb);
const COLOR_A9A9A9 = Color(0xffa9a9a9);
const COLOR_8B8B8B = Color(0xff8b8b8b);
const COLOR_130F6D = Color(0xff130f6d);
const COLOR_999999 = Color(0xff999999);
const COLOR_666666 = Color(0xff666666);
const COLOR_E03336 = Color(0xffe03336);
const COLOR_00AE67 = Color(0xff00ae67);
const COLOR_FF823E = Color(0xffff823e);
const COLOR_FFB872 = Color(0x00ffb872);
const COLOR_CDCDCD = Color(0xffCDCDCD);
const COLOR_E93C3C = Color(0xffE93C3C);
const COLOR_FFB90F = Color(0xffFFB90F);
const COLOR_E3E8E6 = Color(0xffE3E8E6);
const COLOR_DADBF7 = Color(0xffDADBF7);
const COLOR_575B98 = Color(0xff575B98);
const COLOR_AAAAAA = Color(0xffAAAAAA);
const COLOR_D5D8DE = Color(0xffD5D8DE);
const COLOR_F8F9FB = Color(0xffF8F9FB);
const COLOR_F4F7FC = Color(0xffF4F7FC);
const COLOR_9CA3AF = Color(0xff9CA3AF);
const COLOR_EBF0F5 = Color(0xffEBF0F5);
const COLOR_313849 = Color(0xff313849);
const COLOR_7164F0 = Color(0xff7164F0);
const COLOR_70f2fE = Color(0xff70F2FE);
const COLOR_131B2E = Color(0xff131B2E);
const COLOR_F2F1FF = Color(0xffF2F1FF);
const COLOR_6B7280 = Color(0xff6B7280);
const COLOR_80FFFFFF = Color(0x80FFFFFF);
const COLOR_FB4E4B = Color(0xFFFB4E4B);
const COLOR_FFD0D0 = Color(0xFFFFD0D0);
const COLOR_99F2CF = Color(0xFF99F2CF);
const COLOR_FFE27C = Color(0xFFFFE27C);
const COLOR_FE9A00 = Color(0xFFFE9A00);
const COLOR_FFFCF1 = Color(0xFFFFFCF1);
const COLOR_00BC7D = Color(0xFF00BC7D);
const COLOR_3886F8 = Color(0xFF3886F8);
const COLOR_BAEEA4 = Color(0xFFBAEEA4);
const COLOR_1EBBBF = Color(0xFF1EBBBF);
const COLOR_51E1E2 = Color(0xFF51E1E2);
const COLOR_F6F6F6 = Color(0xFFF6F6F6);
/// 手动录入等表单输入框、时间行背景（比 [COLOR_F6F6F6] 略深，便于与页面底区分）
const COLOR_F0F0F0 = Color(0xFFF0F0F0);
const COLOR_EAEAEA = Color(0xFFEAEAEA);
const COLOR_3686F8 = Color(0xFF3686F8);
const COLOR_00FFFFFF = Color(0x00FFFFFF);
const COLOR_FFFFFF = Color(0xffFFFFFF);
const COLOR_FAF9FE = Color(0xFFFAF9FE);
const COLOR_E9E9E9 = Color(0xFFE9E9E9);
const COLOR_D8DBFF = Color(0xFFD8DBFF);
const COLOR_9B9DF7 = Color(0xFF9B9DF7);
const COLOR_80B3FF = Color(0xFF80B3FF);
const COLOR_B3D1FF = Color(0xFFB3D1FF);
const COLOR_360D96 = Color(0xFF360D96);
const COLOR_FFECED = Color(0xFFFFECED);
const COLOR_DCEDC8 = Color(0xFFDCEDC8);
const COLOR_E8F5E9 = Color(0xFFE8F5E9);
const COLOR_F5FAF8 = Color(0xFFF5FAF8);
const COLOR_DEDEDE = Color(0xFFDEDEDE);
const COLOR_0267F3 = Color(0xFF0267F3);
const COLOR_FF645D = Color(0xFFFF645D);
const COLOR_FF7D17 = Color(0xFFFF7D17);
const COLOR_030303 = Color(0xFF030303);
const COLOR_979797 = Color(0xFF979797);
const COLOR_EBEDF0 = Color(0xffEBEDF0);
const COLOR_F8F8F8 = Color(0xffF8F8F8);
const COLOR_E3E3E3 = Color(0xffE3E3E3);
const COLOR_F2F2F4 = Color(0xffF2F2F4);
const COLOR_A1A3B3 = Color(0xFFA1A3B3);
const COLOR_E8F1FF = Color(0xFFE8F1FF);
const COLOR_C2DAFF = Color(0xFFC2DAFF);
const COLOR_9BC3FA = Color(0xFF9BC3FA);
const COLOR_63AE88 = Color(0xFF63AE88);
const COLOR_6663AE88 = Color(0x6663AE88);
const COLOR_1963AE88 = Color(0x1963AE88);
const COLOR_C8C9CC = Color(0xFFC8C9CC);
const COLOR_DCDEE0 = Color(0xFFDCDEE0);
const COLOR_EAF3FF = Color(0xFFEAF3FF);

/// 曲线图「达标区」横向底色，纵坐标须与辅助线阈值一致。
RangeAnnotations glucoseTargetBandRangeAnnotations({
  double lowThreshold = 3.9,
  double highThreshold = 10.0,
}) {
  return RangeAnnotations(
    horizontalRangeAnnotations: [
      HorizontalRangeAnnotation(
        y1: lowThreshold,
        y2: highThreshold,
        color: COLOR_PRIMARY.withOpacity(0.04),
      ),
    ],
  );
}

/// 默认 3.9–10.0 达标区（沿用原 [COLOR_LINE_AREA_RANGE] 语义）。
final RangeAnnotations COLOR_LINE_AREA_RANGE = glucoseTargetBandRangeAnnotations();

class CommonTextStyles {
  static double get TEXT_SIZE_8 => 8.w;
  static double get TEXT_SIZE_9 => 9.w;
  static double get TEXT_SIZE_10 => 10.w;
  static double get TEXT_SIZE_11 => 11.w;
  static double get TEXT_SIZE_12 => 12.w;
  static double get TEXT_SIZE_13 => 13.w;
  static double get TEXT_SIZE_14 => 14.w;
  static double get TEXT_SIZE_15 => 15.w;
  static double get TEXT_SIZE_16 => 16.w;
  static double get TEXT_SIZE_17 => 17.w;
  static double get TEXT_SIZE_18 => 18.w;
  static double get TEXT_SIZE_19 => 19.w;
  static double get TEXT_SIZE_20 => 20.w;
  static double get TEXT_SIZE_24 => 24.w;
  static double get TEXT_SIZE_28 => 28.w;
  static double get TEXT_SIZE_30 => 30.w;
  static double get TEXT_SIZE_32 => 32.w;
  static double get TEXT_SIZE_35 => 35.w;
  static double get TEXT_SIZE_45 => 45.w;
  static double get TEXT_SIZE_46 => 46.w;
  static double get TEXT_SIZE_50 => 50.w;

  static TextStyle get styleMainText =>
      TextStyle(fontSize: TEXT_SIZE_16, color: COLOR_242424);
  static TextStyle get styleMainTextSelect =>
      TextStyle(fontSize: TEXT_SIZE_16, color: COLOR_PRIMARY);
  static TextStyle get styleMainTextBold => TextStyle(
        fontSize: TEXT_SIZE_16,
        color: COLOR_242424,
        fontWeight: FontWeight.w500,
      );
  static TextStyle get styleMainTextSelectBold => TextStyle(
        fontSize: TEXT_SIZE_16,
        color: COLOR_PRIMARY,
        fontWeight: FontWeight.w500,
      );
}

class CommonButtonStyles {
  /// 主按钮背景：从左到右 [浅蓝] → [主题蓝]
  static const LinearGradient primaryButtonGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFF6AA5FF), COLOR_PRIMARY],
  );

  static ButtonStyle _primaryGradientButtonStyle({
    required Size minimumSize,
  }) =>
      ButtonStyle(
        minimumSize: WidgetStateProperty.all(minimumSize),
        foregroundColor: WidgetStateProperty.all(Colors.white),
        backgroundColor: WidgetStateProperty.all(Colors.transparent),
        shadowColor: WidgetStateProperty.all(Colors.transparent),
        elevation: WidgetStateProperty.all(0),
        overlayColor: WidgetStateProperty.all(Colors.white12),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8.w),
          ),
        ),
      );

  //可点击按钮样式
  static ButtonStyle get mainButtonStyle =>
      _primaryGradientButtonStyle(minimumSize: Size(240.w, 45.w));

  //不可点击按钮样式
  static ButtonStyle get mainButtonUnableStyle => ButtonStyle(
    minimumSize: WidgetStateProperty.all(Size(240.w, 45.w)),
    foregroundColor: WidgetStateProperty.all(COLOR_DDDDDD),
    backgroundColor: WidgetStateProperty.all(COLOR_DDDDDD),
    shape: WidgetStateProperty.all(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8.w),
      ),
    ),
  );

  //登录按钮样式
  static ButtonStyle get loginButtonForeStyle =>
      _primaryGradientButtonStyle(minimumSize: Size(327.w, 50.w));

  //同意按钮样式
  static ButtonStyle get mainButtonPositiveStyle =>
      _primaryGradientButtonStyle(minimumSize: Size(160.w, 40.w));

  //不同意按钮样式
  static ButtonStyle get mainButtonNegativeStyle => ButtonStyle(
    minimumSize: WidgetStateProperty.all(Size(160.w, 40.w)),
    foregroundColor: WidgetStateProperty.all(COLOR_PRIMARY),
    backgroundColor: WidgetStateProperty.all(COLOR_DDDDDD),
    shape: WidgetStateProperty.all(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8.w),
      ),
    ),
  );

  //确认按钮样式
  static ButtonStyle get confirmButtonStyle =>
      _primaryGradientButtonStyle(minimumSize: Size(120.w, 40.w));

  /// 弹窗小尺寸次按钮（如启动页协议「不同意」）
  static ButtonStyle get dialogNegativeButtonStyle => ButtonStyle(
    fixedSize: WidgetStateProperty.all(Size(110.w, 35.w)),
    minimumSize: WidgetStateProperty.all(Size(110.w, 35.w)),
    maximumSize: WidgetStateProperty.all(Size(110.w, 35.w)),
    padding: WidgetStateProperty.all(EdgeInsets.zero),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    foregroundColor: WidgetStateProperty.all(COLOR_666666),
    backgroundColor: WidgetStateProperty.all(COLOR_DDDDDD),
    shape: WidgetStateProperty.all(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8.w),
      ),
    ),
  );

  /// 弹窗小尺寸主按钮（仅启动页协议「同意并继续」等小弹窗使用）
  static ButtonStyle get dialogPrimaryButtonStyle => ButtonStyle(
    fixedSize: WidgetStateProperty.all(Size(110.w, 35.w)),
    minimumSize: WidgetStateProperty.all(Size(110.w, 35.w)),
    maximumSize: WidgetStateProperty.all(Size(110.w, 35.w)),
    padding: WidgetStateProperty.all(EdgeInsets.zero),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    foregroundColor: WidgetStateProperty.all(Colors.white),
    backgroundColor: WidgetStateProperty.all(Colors.transparent),
    shadowColor: WidgetStateProperty.all(Colors.transparent),
    elevation: WidgetStateProperty.all(0),
    overlayColor: WidgetStateProperty.all(Colors.white12),
    shape: WidgetStateProperty.all(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8.w),
      ),
    ),
  );

  static ButtonStyle get backButtonStyle => ButtonStyle(
    minimumSize: WidgetStateProperty.all(Size(120.w, 40.w)),
    foregroundColor: WidgetStateProperty.all(COLOR_DDDDDD),
    backgroundColor: WidgetStateProperty.all(COLOR_DDDDDD),
    shape: WidgetStateProperty.all<RoundedRectangleBorder>(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8.w),
      ),
    ),
  );

  /// 渐变主按钮使用透明背景，由 [CommonStyleButton] 包一层渐变。
  static bool usesGradient(ButtonStyle style) {
    final bg = style.backgroundColor?.resolve(const {});
    return bg == Colors.transparent;
  }
}

/// 使用 [CommonButtonStyles] 的按钮；主色样式自动包一层横向渐变背景。
class CommonStyleButton extends StatelessWidget {
  const CommonStyleButton({
    super.key,
    required this.style,
    required this.onPressed,
    required this.child,
  });

  final ButtonStyle style;
  final VoidCallback? onPressed;
  final Widget child;

  BorderRadius _borderRadius(BuildContext context) {
    final shape = style.shape?.resolve(const {});
    if (shape is RoundedRectangleBorder) {
      return shape.borderRadius.resolve(Directionality.of(context));
    }
    return BorderRadius.circular(8.w);
  }

  @override
  Widget build(BuildContext context) {
    if (!CommonButtonStyles.usesGradient(style)) {
      return TextButton(
        style: style,
        onPressed: onPressed,
        child: child,
      );
    }
    final enabled = onPressed != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: _borderRadius(context),
        gradient: enabled ? CommonButtonStyles.primaryButtonGradient : null,
        color: enabled ? null : COLOR_DDDDDD,
      ),
      child: TextButton(
        style: style,
        onPressed: onPressed,
        child: child,
      ),
    );
  }
}