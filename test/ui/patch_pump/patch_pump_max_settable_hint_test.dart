import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: Center(child: child),
        ),
      ),
    );

void main() {
  testWidgets('点击问号后显示最大可设置说明，且不吞掉其它点击', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const tip = '如需修改，请在“菜单-参数设置-最大基础率”修改。';
    var outsideTaps = 0;
    await tester.pumpWidget(_app(
      GestureDetector(
        onTap: () => outsideTaps++,
        behavior: HitTestBehavior.opaque,
        child: const SizedBox(
          width: 375,
          height: 812,
          child: Center(
            child: PatchPumpMaxSettableHint(
              label: '最大可设置 2.0 U/h',
              tipMessage: tip,
              questionSemanticLabel: '如何修改最大基础率',
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text(tip), findsNothing);
    await tester.tap(find.text('?'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text(tip), findsOneWidget);
    final rect = tester.getRect(find.text(tip));
    expect(rect.bottom, greaterThan(0));
    expect(rect.top, lessThan(812));

    await tester.tapAt(const Offset(20, 20));
    await tester.pump();
    expect(outsideTaps, 1);
  });
}
