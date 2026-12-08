import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/ui/mine/mine_logic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  tearDown(Get.reset);

  testWidgets('扫码加入入口直接进入扫码页', (tester) async {
    Get.testMode = true;
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/',
        getPages: [
          GetPage(
            name: '/',
            page: () => const Scaffold(body: Text('我的页面')),
          ),
          GetPage(
            name: Routes.SCAN_BARCODE_PAGE,
            page: () => const Scaffold(body: Text('扫码页面')),
          ),
        ],
      ),
    );

    MineLogic().openHospitalLinkEntry();
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.SCAN_BARCODE_PAGE);
    expect(find.text('扫码页面'), findsOneWidget);
  });
}
