import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/pump/patch/application/patch_pump_state_machine.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('调试标记灌药后进入 filled，可再完成充盈到 primed', () {
    final machine = PatchPumpStateMachine();
    machine.restore(PatchPumpLifecycleStage.awaitingFill);
    expect(machine.onFillCompleted(), PatchPumpLifecycleStage.filled);
    expect(machine.onPrimeFinished(), PatchPumpLifecycleStage.primed);
  });

  test('本地已充盈后 0x02 上报不回退，以便开始植入仍可用', () {
    final machine = PatchPumpStateMachine();
    machine.restore(PatchPumpLifecycleStage.primed);
    expect(
      machine.reconcileFromDeviceStatus(
        PatchPumpProtocolConstants.deviceStatusFilledNotPrimed,
      ),
      PatchPumpLifecycleStage.primed,
    );

    machine.restore(PatchPumpLifecycleStage.inserting);
    expect(
      machine.reconcileFromDeviceStatus(
        PatchPumpProtocolConstants.deviceStatusFilledNotPrimed,
      ),
      PatchPumpLifecycleStage.inserting,
    );
  });

  test('设备仍报 0x02 时可以从 awaitingFill 进入 filled', () {
    final machine = PatchPumpStateMachine();
    machine.restore(PatchPumpLifecycleStage.awaitingFill);
    expect(
      machine.reconcileFromDeviceStatus(
        PatchPumpProtocolConstants.deviceStatusFilledNotPrimed,
      ),
      PatchPumpLifecycleStage.filled,
    );
  });

  test('0x03 仍映射为 primed', () {
    final machine = PatchPumpStateMachine();
    machine.restore(PatchPumpLifecycleStage.filled);
    expect(
      machine.reconcileFromDeviceStatus(
        PatchPumpProtocolConstants.deviceStatusPrimedNotInserted,
      ),
      PatchPumpLifecycleStage.primed,
    );
  });

  test('本地已植入后 0x02/0x03 不上报回退，以便开发旁路保持 04', () {
    final machine = PatchPumpStateMachine();
    machine.restore(PatchPumpLifecycleStage.inserted);
    expect(
      machine.reconcileFromDeviceStatus(
        PatchPumpProtocolConstants.deviceStatusFilledNotPrimed,
      ),
      PatchPumpLifecycleStage.inserted,
    );
    expect(
      machine.reconcileFromDeviceStatus(
        PatchPumpProtocolConstants.deviceStatusPrimedNotInserted,
      ),
      PatchPumpLifecycleStage.inserted,
    );
    expect(
      machine.reconcileFromDeviceStatus(
        PatchPumpProtocolConstants.deviceStatusSelfChecked,
      ),
      PatchPumpLifecycleStage.inserted,
    );
  });
}
