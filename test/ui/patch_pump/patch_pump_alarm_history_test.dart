import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_frame_codec.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_record_mapper.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_alarm_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter_test/flutter_test.dart';

PumpAlertData _alert({
  required String time,
  required int type,
  int? id,
  String sn = 'SN1',
}) {
  return PumpAlertData(
    id: id,
    pumpSN: sn,
    alertTime: time,
    alertType: type,
    alarmStatus: 1,
    needUpload: false,
  );
}

void main() {
  test('0x21 历史指令展示中文标题', () {
    const expectedTitles = <int, String>{
      PatchPumpProtocolConstants.historyEventTimeSync: '时间同步指令',
      PatchPumpProtocolConstants.historyEventPrimeCommand: '下发充盈指令',
      PatchPumpProtocolConstants.historyEventPrimeExecute: '执行充盈',
      PatchPumpProtocolConstants.historyEventInsertCommand: '下发植入指令',
      PatchPumpProtocolConstants.historyEventInsertExecute: '执行植入',
      PatchPumpProtocolConstants.historyEventStopDevice: '停止设备',
      PatchPumpProtocolConstants.historyEventInfusionControl: '输注控制',
      PatchPumpProtocolConstants.historyEventBolusInfusion: '大剂量输注',
      PatchPumpProtocolConstants.historyEventTempBasalInfusion: '临时基础率输注',
      PatchPumpProtocolConstants.historyEventRegularBolusRateLimit:
          '常规大剂量速率限制',
    };

    for (final entry in expectedTitles.entries) {
      expect(patchPumpAlertTypeLabel(entry.key), entry.value);
      expect(
        patchPumpAlarmCopyForCode(entry.key).message,
        isNot('暂无报警详情'),
      );
    }
  });

  group('composePatchPumpAlertHistory', () {
    test('设备 0x21 应答即使早于绑定时间也要展示，并以设备覆盖同刻本地', () {
      final local = [
        _alert(time: '2026-09-04 15:18:40', type: 0x0001, id: 11),
      ];
      final device = [
        _alert(time: '2026-09-04 13:05:13', type: 0x8001),
        _alert(time: '2026-09-04 13:33:13', type: 0x0004),
        _alert(time: '2026-09-04 15:18:40', type: 0x0001),
      ];

      final merged = composePatchPumpAlertHistory(
        local: local,
        device: device,
      );

      expect(merged, hasLength(3));
      expect(
        merged.map((row) => row.alertType).toSet(),
        {0x0001, 0x8001, 0x0004},
      );
      expect(merged.first.alertTime, '2026-09-04 15:18:40');
      expect(merged.first.id, isNull);
      expect(
        merged.any((row) => row.alertTime == '2026-09-04 13:05:13'),
        isTrue,
      );
    });

    test('设备无应答时保留本地记录', () {
      final local = [
        _alert(time: '2026-09-04 15:18:40', type: 0x0001, id: 11),
      ];
      final merged = composePatchPumpAlertHistory(
        local: local,
        device: const [],
      );
      expect(merged, hasLength(1));
      expect(merged.single.id, 11);
    });
  });

  test('0x21 应答全部映射为报警，不因绑定时间丢弃', () {
    const frameHex =
        '5AA500EB19002189519A6A01800000C5519A6A0180000001529A6A020000003D529A6A0200000079529A6A03800000B5529A6A05800000F1529A6A038000002D539A6A0480000069539A6A01800000A5539A6A02800000E1539A6A028000001D549A6A0300000059549A6A0400000095549A6A04000000D1549A6A058000000D559A6A0200000049559A6A0280000085559A6A05800000C1559A6A03000000FD559A6A0180000039569A6A0280000075569A6A04800000B1569A6A03800000ED569A6A0280000029579A6A0300000065579A6A03000000A1579A6A04000000DD579A6A0180000019589A6A040000000D';
    final parsed = const PatchPumpProtocol().parseFrame(
      frame: PatchPumpFrameCodec.hexToBytes(frameHex),
    );
    final protocolRecords = (parsed['records'] as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);

    expect(protocolRecords, hasLength(29));
    expect(protocolRecords.first['eventCode'], 0x8001);

    final alerts =
        PatchPumpRecordMapper.alertsFromDeviceEventRecords(protocolRecords);
    expect(alerts, hasLength(29));
    expect(alerts.first['alertType'], 0x8001);
    expect(alerts.every((row) => '${row['alertTime']}'.isNotEmpty), isTrue);
    expect(
      alerts.map((row) => row['alertType']).toSet(),
      containsAll(<int>[
        PatchPumpProtocolConstants.eventBatteryDepleted,
        PatchPumpProtocolConstants.eventReservoirEmpty,
        PatchPumpProtocolConstants.eventTemperatureHigh,
        PatchPumpProtocolConstants.eventTemperatureLow,
        PatchPumpProtocolConstants.eventReservoirLowWarning,
      ]),
    );
  });
}
