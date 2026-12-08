import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/ui/scan_bind_doctor/scan_bind_doctor_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpChrome(
    WidgetTester tester, {
    required bool isHospitalLinkScan,
    VoidCallback? onBack,
    VoidCallback? onManualAdd,
  }) async {
    tester.view.physicalSize = const Size(750, 1624);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (BuildContext context, Widget? child) {
          return MaterialApp(
            home: Scaffold(
              body: ScanPageChrome(
                isHospitalLinkScan: isHospitalLinkScan,
                headerTop: 54,
                manualButtonBottom: 56,
                onBack: onBack ?? () {},
                onManualAdd: onManualAdd ?? () {},
              ),
            ),
          );
        },
      ),
    );
  }

  testWidgets('医院扫码加入模式复用拍照上传视觉参数', (WidgetTester tester) async {
    var backCount = 0;
    var manualAddCount = 0;
    await pumpChrome(
      tester,
      isHospitalLinkScan: true,
      onBack: () => backCount++,
      onManualAdd: () => manualAddCount++,
    );

    expect(find.text('扫码加入'), findsOneWidget);
    expect(find.byType(HospitalScanFrame), findsOneWidget);
    expect(find.text('请将二维码置于框内'), findsNothing);
    expect(find.text('对准后将自动识别'), findsNothing);
    expect(find.text('扫描医生二维码获取医生服务'), findsOneWidget);
    expect(find.text('手动添加'), findsOneWidget);
    final manualButton = find.byKey(
      const ValueKey<String>('hospital-manual-add-button'),
    );
    expect(manualButton, findsOneWidget);
    final manualButtonContainer = tester.widget<Container>(manualButton);
    expect(manualButtonContainer.decoration, isNull);
    expect(tester.getSize(manualButton), Size(240.w, 52.w));
    final backImage = find.byWidgetPredicate((Widget widget) {
      final image = widget is Image ? widget.image : null;
      return image is AssetImage && image.assetName == 'images/camera_back.png';
    });
    final frameImage = find.byWidgetPredicate((Widget widget) {
      final image = widget is Image ? widget.image : null;
      return image is AssetImage &&
          image.assetName == 'images/camera_frame.png';
    });
    expect(backImage, findsOneWidget);
    expect(frameImage, findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsNothing);

    final title = tester.widget<Text>(find.text('扫码加入'));
    expect(title.style?.fontSize, CommonTextStyles.TEXT_SIZE_17);
    expect(title.style?.fontWeight, FontWeight.bold);
    expect(
      find.byWidgetPredicate(
        (Widget widget) => widget is Container && widget.color == COLOR_6B7280,
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate((Widget widget) {
        final decoration = widget is Container ? widget.decoration : null;
        final gradient =
            decoration is BoxDecoration ? decoration.gradient : null;
        return gradient is LinearGradient &&
            gradient.colors.first == COLOR_6B7280 &&
            gradient.colors.last == const Color(0xFF292D32);
      }),
      findsOneWidget,
    );
    expect(find.text('扫一扫'), findsNothing);
    expect(find.text('请将二维码对准取景框'), findsNothing);
    expect(find.text('仅支持医院二维码'), findsNothing);

    await tester.tap(backImage);
    await tester.tap(find.text('手动添加'));
    expect(backCount, 1);
    expect(manualAddCount, 1);
  });

  testWidgets('CGM 模式继续显示原关闭图标', (WidgetTester tester) async {
    await pumpChrome(tester, isHospitalLinkScan: false);

    final closeImage = find.byWidgetPredicate((Widget widget) {
      final image = widget is Image ? widget.image : null;
      return image is AssetImage && image.assetName == ImageConfig.imgExitScan;
    });
    expect(closeImage, findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsNothing);
    expect(find.text('扫描成功后，将直接进入医院关联流程'), findsNothing);
    expect(find.text('手动添加'), findsNothing);
  });
}
