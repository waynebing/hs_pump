import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/pump/patch/application/patch_pump_state_machine.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_home_action.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('04 已植入改由仪表盘承接，底部主按钮隐藏', () {
    const snapshot = PatchPumpSnapshot(
      connectionState: PatchPumpConnectionState.ready,
      lifecycleStage: PatchPumpLifecycleStage.inserted,
      sn: 'HS260412345',
    );
    final action = resolvePatchPumpHomeAction(snapshot);
    expect(action.kind, PatchPumpHomeActionKind.hidden);
    expect(patchPumpShowsHomeChartCard(snapshot), isTrue);
    expect(patchPumpShowsHomeInsulinChart(snapshot), isFalse);
  });

  test('04/05/06 断连展示重连遮罩，灌药中或已停止不展示', () {
    const infusing = PatchPumpSnapshot(
      connectionState: PatchPumpConnectionState.disconnected,
      lifecycleStage: PatchPumpLifecycleStage.infusing,
      sn: 'HS260412345',
    );
    expect(patchPumpShowsHomeBleMask(infusing), isTrue);
    expect(
      patchPumpShowsHomeBleMask(infusing.copyWith(
        connectionState: PatchPumpConnectionState.connecting,
      )),
      isTrue,
    );
    expect(
      patchPumpShowsHomeBleMask(infusing.copyWith(
        connectionState: PatchPumpConnectionState.ready,
      )),
      isFalse,
    );

    const paused = PatchPumpSnapshot(
      connectionState: PatchPumpConnectionState.disconnected,
      lifecycleStage: PatchPumpLifecycleStage.paused,
      sn: 'HS260412345',
    );
    expect(patchPumpShowsHomeBleMask(paused), isTrue);

    const inserted = PatchPumpSnapshot(
      connectionState: PatchPumpConnectionState.disconnected,
      lifecycleStage: PatchPumpLifecycleStage.inserted,
      sn: 'HS260412345',
    );
    expect(patchPumpShowsHomeBleMask(inserted), isTrue);

    const awaitingFill = PatchPumpSnapshot(
      connectionState: PatchPumpConnectionState.disconnected,
      lifecycleStage: PatchPumpLifecycleStage.awaitingFill,
      sn: 'HS260412345',
    );
    expect(patchPumpShowsHomeBleMask(awaitingFill), isFalse);

    const stopped = PatchPumpSnapshot(
      connectionState: PatchPumpConnectionState.disconnected,
      lifecycleStage: PatchPumpLifecycleStage.stopped,
      sn: 'HS260412345',
    );
    expect(patchPumpShowsHomeBleMask(stopped), isFalse);

    const unbound = PatchPumpSnapshot(
      connectionState: PatchPumpConnectionState.disconnected,
      lifecycleStage: PatchPumpLifecycleStage.infusing,
    );
    expect(patchPumpShowsHomeBleMask(unbound), isFalse);
  });

  test('输注中蓝牙断连仍保留泵状态并提示无法控制泵', () {
    const snapshot = PatchPumpSnapshot(
      connectionState: PatchPumpConnectionState.disconnected,
      lifecycleStage: PatchPumpLifecycleStage.infusing,
      sn: 'HS260412345',
    );
    expect(snapshot.isBound, isTrue);
    expect(snapshot.isLinked, isFalse);
    expect(snapshot.showBleDisconnectedHint, isTrue);
    expect(snapshot.isWearing, isTrue);
    expect(snapshot.lifecycleStage, PatchPumpLifecycleStage.infusing);
    final action = resolvePatchPumpHomeAction(snapshot);
    expect(action.kind, PatchPumpHomeActionKind.hidden);
  });

  test('未启用时蓝牙断连不提示无法控制泵', () {
    const snapshot = PatchPumpSnapshot(
      connectionState: PatchPumpConnectionState.disconnected,
      lifecycleStage: PatchPumpLifecycleStage.awaitingFill,
      sn: 'HS260412345',
    );
    expect(snapshot.showBleDisconnectedHint, isFalse);
    expect(patchPumpShowsHomeSetup(snapshot), isTrue);
    expect(resolvePatchPumpHomeAction(snapshot).kind,
        PatchPumpHomeActionKind.hidden);
  });

  test('解绑才清空生命周期，restore 后仍为输注中', () {
    final machine = PatchPumpStateMachine();
    machine.restore(PatchPumpLifecycleStage.infusing);
    expect(machine.stage, PatchPumpLifecycleStage.infusing);
    machine.resetToIdle();
    expect(machine.stage, PatchPumpLifecycleStage.disconnected);
  });

  test('胰岛素图谱在输注中/暂停/已停止展示，04 已植入为空态', () {
    const inserted = PatchPumpSnapshot(
      sn: 'HS260412345',
      lifecycleStage: PatchPumpLifecycleStage.inserted,
      deviceStatusCode: PatchPumpProtocolConstants.deviceStatusInserted,
    );
    expect(patchPumpShowsHomeInsulinChart(inserted), isFalse);

    const primed = PatchPumpSnapshot(
      sn: 'HS260412345',
      lifecycleStage: PatchPumpLifecycleStage.primed,
    );
    expect(patchPumpShowsHomeInsulinChart(primed), isFalse);

    const paused = PatchPumpSnapshot(
      sn: 'HS260412345',
      lifecycleStage: PatchPumpLifecycleStage.paused,
    );
    expect(patchPumpShowsHomeInsulinChart(paused), isTrue);

    const infusing = PatchPumpSnapshot(
      sn: 'HS260412345',
      lifecycleStage: PatchPumpLifecycleStage.infusing,
    );
    expect(patchPumpShowsHomeInsulinChart(infusing), isTrue);

    const infusingStaleInsertedCode = PatchPumpSnapshot(
      sn: 'HS260412345',
      lifecycleStage: PatchPumpLifecycleStage.infusing,
      deviceStatusCode: PatchPumpProtocolConstants.deviceStatusInserted,
    );
    expect(patchPumpShowsHomeInsulinChart(infusingStaleInsertedCode), isTrue);

    const stopped = PatchPumpSnapshot(
      sn: 'HS260412345',
      lifecycleStage: PatchPumpLifecycleStage.stopped,
      deviceStatusCode: PatchPumpProtocolConstants.deviceStatusStopped,
    );
    expect(patchPumpShowsHomeInsulinChart(stopped), isTrue);
  });

  test('输注中/排气中会自动重连，已停止或未绑定不重连', () {
    expect(PatchPumpLifecycleStage.infusing.shouldAutoReconnectBle, isTrue);
    expect(PatchPumpLifecycleStage.paused.shouldAutoReconnectBle, isTrue);
    expect(PatchPumpLifecycleStage.priming.shouldAutoReconnectBle, isTrue);
    expect(PatchPumpLifecycleStage.inserting.shouldAutoReconnectBle, isTrue);
    expect(PatchPumpLifecycleStage.awaitingFill.shouldAutoReconnectBle, isTrue);
    expect(PatchPumpLifecycleStage.inserted.shouldAutoReconnectBle, isTrue);
    expect(PatchPumpLifecycleStage.stopped.shouldAutoReconnectBle, isFalse);
    expect(
        PatchPumpLifecycleStage.disconnected.shouldAutoReconnectBle, isFalse);
  });

  test('07 已停止状态不再提供治疗和暂停恢复入口', () {
    const snapshot = PatchPumpSnapshot(
      connectionState: PatchPumpConnectionState.ready,
      lifecycleStage: PatchPumpLifecycleStage.stopped,
      deviceStatusCode: PatchPumpProtocolConstants.deviceStatusStopped,
      infusionRunning: false,
      sn: 'HS260412345',
    );

    expect(snapshot.isStopped, isTrue);
    expect(snapshot.isWearing, isFalse);
    expect(snapshot.therapyPillsEnabled, isFalse);
    expect(snapshot.canSendTherapy, isFalse);
    expect(resolvePatchPumpHomeAction(snapshot).kind,
        PatchPumpHomeActionKind.hidden);
  });

  test('critical 告警进入 07 时底部主按钮仍隐藏，失效文案走停止条', () {
    final snapshot = PatchPumpSnapshot(
      connectionState: PatchPumpConnectionState.ready,
      lifecycleStage: PatchPumpLifecycleStage.stopped,
      deviceStatusCode: PatchPumpProtocolConstants.deviceStatusStopped,
      infusionRunning: false,
      sn: 'HS260412345',
      activeAlarms: [
        PatchPumpAlarm(
          code: PatchPumpProtocolConstants.eventDeviceChipAbnormal,
          name: 'deviceChipAbnormal',
          severity: PatchPumpAlarmSeverity.critical,
          occurredAt: DateTime(2026, 9, 2, 16, 0),
        ),
      ],
    );

    final action = resolvePatchPumpHomeAction(snapshot);
    expect(action.kind, PatchPumpHomeActionKind.hidden);
    expect(patchPumpHomeDeviceChip(snapshot)?.label, '设备异常，已停止输注');
    expect(patchPumpStoppedAlertCopy(snapshot.activeAlarms).title, '设备异常');
  });
}
