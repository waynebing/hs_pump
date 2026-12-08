import 'package:ecare_health_flutter/pump/patch/application/patch_pump_service.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/patch/presentation/patch_pump_view_model.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_wear_flow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

class _SnapshotService implements PatchPumpService {
  @override
  PatchPumpSnapshot get snapshot => const PatchPumpSnapshot(
        sn: '65FRD9508FQ1W',
        filled: true,
        lifecycleStage: PatchPumpLifecycleStage.inserted,
        connectionState: PatchPumpConnectionState.ready,
      );
  @override
  Stream<PatchPumpSnapshot> get snapshots => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app(Widget home) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: home),
    );

void main() {
  for (final width in [320.0, 375.0]) {
    testWidgets('佩戴摘要在 $width 宽度下滚动时保留底部确认入口', (tester) async {
      tester.view.physicalSize = Size(width, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final model = PatchPumpViewModel(service: _SnapshotService());
      addTearDown(model.dispose);
      await tester.pumpWidget(_app(PatchPumpWearConfirmPage(viewModel: model)));
      await tester.pumpAndSettle();
      expect(find.text('配置摘要'), findsOneWidget);
      expect(find.text('65FRD9508FQ1W'), findsOneWidget);
      final button = find.widgetWithText(ElevatedButton, '启动输注');
      final before = tester.getRect(button);
      await tester.drag(find.byType(ListView), const Offset(0, -240));
      await tester.pumpAndSettle();
      expect(tester.getRect(button), before);
      expect(before.bottom, lessThanOrEqualTo(640));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('忙碌状态阻止重复下发、保存及删除', (tester) async {
    var calls = 0;
    await tester.pumpWidget(_app(Scaffold(
        body: PatchPumpTherapyFooter(
      canSend: true,
      dispatchBusy: true,
      onSave: () => calls++,
      saveLabel: '保存',
      onDelete: () => calls++,
      onDispatch: () => calls++,
      dispatchLabel: '开始输注',
    ))));
    await tester.tap(find.text('保存'));
    await tester.tap(find.text('删除'));
    await tester.tap(find.text('处理中…'));
    expect(calls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('灌注指引确认返回上一页', (tester) async {
    await tester.pumpWidget(_app(Builder(
        builder: (context) => Scaffold(
              body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const PatchPumpFillGuidePage())),
                  child: const Text('打开指引')),
            ))));
    await tester.tap(find.text('打开指引'));
    await tester.pumpAndSettle();
    expect(find.text('请使用U-100胰岛素灌注'), findsOneWidget);
    await tester.ensureVisible(find.text('确认'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(find.text('打开指引'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
