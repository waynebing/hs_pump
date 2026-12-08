import 'dart:async';

import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_wear_flow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

Widget _app(Widget home) {
  return ScreenUtilInit(
    designSize: const Size(375, 812),
    builder: (context, child) => GetMaterialApp(home: home),
  );
}

void main() {
  testWidgets('连接成功提示会自动关闭', (tester) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showPatchPumpConnectingDialog(
              context: context,
              deviceSn: '12345678',
              connect: () async => PatchPumpOperationResult<void>.success(),
            ),
            child: const Text('连接'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('连接'));
    await tester.pump();
    await tester.pump();

    expect(find.text('连接成功'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    expect(find.text('连接成功'), findsNothing);
  });

  testWidgets('扫码页关闭后连接成功提示仍会自动关闭', (tester) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              await Navigator.of(context, rootNavigator: true).push<void>(
                MaterialPageRoute(
                  builder: (_) => const Scaffold(body: Text('扫码')),
                ),
              );
              if (!context.mounted) return;
              await showPatchPumpConnectingDialog(
                context: context,
                deviceSn: '12345678',
                connect: () async => PatchPumpOperationResult<void>.success(),
              );
            },
            child: const Text('连接'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('连接'));
    await tester.pumpAndSettle();
    expect(find.text('扫码'), findsOneWidget);

    Navigator.of(tester.element(find.text('扫码'))).pop();
    await tester.pumpAndSettle();

    expect(find.text('连接成功'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    expect(find.text('连接成功'), findsNothing);
    expect(find.text('连接'), findsOneWidget);
  });

  testWidgets('连接成功自动关闭时保留上层的泵停止确认弹窗', (tester) async {
    final connected = Completer<PatchPumpOperationResult<void>>();
    late BuildContext hostContext;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) {
            hostContext = context;
            return TextButton(
              onPressed: () => showPatchPumpConnectingDialog(
                context: context,
                deviceSn: '12345678',
                connect: () => connected.future,
              ),
              child: const Text('连接'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('连接'));
    await tester.pump();
    connected.complete(const PatchPumpOperationResult<void>.success());
    await tester.pump();
    expect(find.text('连接成功'), findsOneWidget);

    unawaited(
      showDialog<void>(
        context: hostContext,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('泵已停止运行'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('我知道了'),
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(find.text('泵已停止运行'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();

    expect(find.text('连接成功'), findsNothing);
    expect(find.text('泵已停止运行'), findsOneWidget);
    expect(find.text('我知道了'), findsOneWidget);

    await tester.tap(find.text('我知道了'));
    await tester.pumpAndSettle();
    expect(find.text('泵已停止运行'), findsNothing);
  });
}
