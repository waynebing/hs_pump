import 'dart:async';
import 'package:ecare_health_flutter/pump/patch/application/patch_pump_service.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/patch/presentation/patch_pump_view_model.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_bind_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

class _ScanService implements PatchPumpService {
  final results = StreamController<Map<String, dynamic>>.broadcast(sync: true);
  bool started = true;
  @override
  PatchPumpSnapshot get snapshot => const PatchPumpSnapshot();
  @override
  Stream<PatchPumpSnapshot> get snapshots => const Stream.empty();
  @override
  Stream<Map<String, dynamic>> get scanResults => results.stream;
  @override
  Future<bool> startScan() async => started;
  @override
  Future<bool> stopScan() async => true;
  void emit(String mac) =>
      results.add({'mac': mac, 'name': 'HSIP-1234$mac', 'sn': '1234$mac'});
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _ScanService service;
  late PatchPumpViewModel model;
  setUp(() {
    service = _ScanService();
    model = PatchPumpViewModel(service: service);
  });
  tearDown(() async {
    model.dispose();
    await service.results.close();
  });
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
            home: Scaffold(
                body: PatchPumpBindDialog(
                    viewModel: model, now: tester.binding.clock.now)))));
    await tester.pump();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  }

  testWidgets('先检查数量，多台时从不显示绑定表单', (tester) async {
    await open(tester);
    expect(find.text('正在检查附近设备'), findsOneWidget);
    expect(find.text('胰岛素泵绑定'), findsNothing);
    service.emit('AA');
    service.emit('BB');
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('发现多台泵'), findsOneWidget);
    expect(find.text('胰岛素泵绑定'), findsNothing);
    await close(tester);
  });
  testWidgets('非 HS 设备不计入数量也不显示为可连接设备', (tester) async {
    await open(tester);
    service.emit('AA');
    service.results.add({'mac': 'BB', 'name': 'RandomPump', 'sn': '9876'});
    service.results.add({'mac': 'CC', 'name': '', 'sn': '8765'});
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('胰岛素泵绑定'), findsOneWidget);
    expect(find.text('发现多台泵'), findsNothing);
    expect(find.text('SN 9876'), findsNothing);
    expect(find.text('SN 8765'), findsNothing);
    await close(tester);
  });
  testWidgets('同一 MAC 的重复广播只计一台', (tester) async {
    await open(tester);
    service.emit('AA');
    service.emit('aa');
    service.emit('AA');
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('胰岛素泵绑定'), findsOneWidget);
    expect(find.text('发现多台泵'), findsNothing);
    await close(tester);
  });
  testWidgets('移开设备后过期清理，持续广播的设备保留', (tester) async {
    await open(tester);
    service.emit('AA');
    service.emit('BB');
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('发现多台泵'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    service.emit('BB');
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('发现多台泵'), findsNothing);
    expect(find.text('胰岛素泵绑定'), findsOneWidget);
    expect(find.text('SN 1234AA'), findsNothing);
    expect(find.text('SN 1234BB'), findsOneWidget);
    await close(tester);
  });
  testWidgets('重试清空上一轮发现结果', (tester) async {
    await open(tester);
    service.emit('AA');
    service.emit('BB');
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text('重试'));
    await tester.pump();
    expect(find.text('正在检查附近设备'), findsOneWidget);
    service.emit('AA');
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('发现多台泵'), findsNothing);
    expect(find.text('SN 1234BB'), findsNothing);
    await close(tester);
  });
  testWidgets('扫描失败不误入绑定表单', (tester) async {
    service.started = false;
    await open(tester);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('扫描未能启动，请检查蓝牙后重试'), findsOneWidget);
    expect(find.text('胰岛素泵绑定'), findsNothing);
    await close(tester);
  });
}
