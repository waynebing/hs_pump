import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_segment.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_temp_basal_preview.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final allDay = [
    PumpBasalSegment(startMinutes: 0, endMinutes: 24 * 60, rateUph: 1.0),
  ];

  test('百分比临时基础率只覆盖当前窗口并保留原速率虚影', () {
    final bars = patchPumpTempBasalPreviewBars(
      base: allDay,
      windowStartMinutes: 10 * 60,
      durationMinutes: 120,
      kind: PatchPumpTempBasalKind.percent,
      percentDelta: 20,
      fixedRateUph: 1.2,
    );
    expect(bars, hasLength(3));
    expect(bars[0].isTemp, isFalse);
    expect(bars[0].rateUph, 1.0);
    expect(bars[1].isTemp, isTrue);
    expect(bars[1].startMinutes, 10 * 60);
    expect(bars[1].endMinutes, 12 * 60);
    expect(bars[1].rateUph, 1.2);
    expect(bars[1].origRateUph, 1.0);
    expect(bars[2].isTemp, isFalse);
  });

  test('固定值临时基础率跨午夜时拆成两段', () {
    final bars = patchPumpTempBasalPreviewBars(
      base: allDay,
      windowStartMinutes: 23 * 60,
      durationMinutes: 120,
      kind: PatchPumpTempBasalKind.absolute,
      percentDelta: 0,
      fixedRateUph: 0.5,
    );
    final temp = bars.where((bar) => bar.isTemp).toList();
    expect(temp, hasLength(2));
    expect(
      temp.map((bar) => (bar.startMinutes, bar.endMinutes)),
      containsAll([(23 * 60, 24 * 60), (0, 60)]),
    );
    expect(temp.every((bar) => bar.rateUph == 0.5), isTrue);
  });

  test('确认文案区分百分比和固定值', () {
    expect(
      patchPumpTempBasalConfirmMessage(
        kind: PatchPumpTempBasalKind.percent,
        percentDelta: 20,
        rateUph: 1.2,
        durationHours: 0.5,
      ),
      '基础率将调整 +20%，持续 0.5 小时后自动恢复标准输注。',
    );
    expect(
      patchPumpTempBasalConfirmMessage(
        kind: PatchPumpTempBasalKind.absolute,
        percentDelta: 0,
        rateUph: 1.2,
        durationHours: 2,
      ),
      '基础率将设为固定值 1.2 U/h，持续 2.0 小时后自动恢复标准输注。',
    );
  });

  test('临时基础率入口只在安全开关打开且输注中显示', () {
    const infusing = PatchPumpSnapshot(
      connectionState: PatchPumpConnectionState.ready,
      lifecycleStage: PatchPumpLifecycleStage.infusing,
      sn: 'HS260412345',
    );
    expect(
      patchPumpShowsTempBasalNavLink(
        featureEnabled: true,
        wearMode: false,
        snapshot: infusing,
      ),
      isTrue,
    );
    expect(
      patchPumpShowsTempBasalNavLink(
        featureEnabled: false,
        wearMode: false,
        snapshot: infusing,
      ),
      isFalse,
    );
    expect(
      patchPumpShowsTempBasalNavLink(
        featureEnabled: true,
        wearMode: true,
        snapshot: infusing,
      ),
      isFalse,
    );
  });

  test('结束佩戴成功只认 0x05 stopped，不看 0x17', () {
    expect(
      patchPumpEndWearSucceededFromDeviceStatus(
        PatchPumpProtocolConstants.deviceStatusStopped,
      ),
      isTrue,
    );
    expect(
      patchPumpEndWearSucceededFromDeviceStatus(
        PatchPumpProtocolConstants.deviceStatusInfusing,
      ),
      isFalse,
    );
    expect(patchPumpEndWearSucceededFromDeviceStatus(null), isFalse);
  });
}
