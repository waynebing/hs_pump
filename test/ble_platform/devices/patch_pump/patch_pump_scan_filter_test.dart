import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_scan_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const filter = PatchPumpScanFilter();

  group('PatchPumpScanFilter 目标广播过滤', () {
    test('HSIP- 广播名可以通过并解析 SN', () {
      expect(
        filter.matchesScanResult(mac: 'AA:BB', name: 'HSIP-2608900473'),
        isTrue,
      );
      expect(
        filter.parseDisplaySn(name: 'HSIP-2608900473'),
        '2608900473',
      );
    });

    test('其它蓝牙设备不能仅凭 MAC 进入泵列表', () {
      expect(
        filter.matchesScanResult(mac: 'AA:BB', name: 'RandomPump'),
        isFalse,
      );
      expect(filter.parseDisplaySn(name: 'RandomPump'), 'RANDOMPUMP');
    });

    test('HS 前缀大小写与首尾空白兼容', () {
      for (final name in [
        'HSIP-2608900473',
        'hs-ip01',
        'HS2608900473',
        ' hs-device '
      ]) {
        expect(filter.matchesScanResult(mac: 'AA:BB', name: name), isTrue,
            reason: name);
      }
    });

    test('非 HS 或空名称即使服务匹配也必须排除', () {
      for (final name in [null, '', 'RandomPump', 'Headphones', 'Device-HS']) {
        expect(
            filter.matchesScanResult(
                mac: 'AA:BB',
                name: name,
                serviceUuids: ['0000fff0-0000-1000-8000-00805f9b34fb'],
                serviceData: {'fff0': '2608900473'}),
            isFalse,
            reason: '$name');
      }
    });
    test('没有 MAC 的结果仍丢弃', () {
      expect(
          filter.matchesScanResult(mac: '', name: 'HSIP-2608900473'), isFalse);
    });
  });
}
