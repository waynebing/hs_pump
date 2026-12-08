import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_sn.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PatchPumpSn 广播名未定档时的宽松解析', () {
    test('HSIP- 连字符广播名可以提取 SN', () {
      expect(PatchPumpSn.fromBroadcastName('HSIP-2608900473'), '2608900473');
      expect(PatchPumpSn.parse('HSIP-2608900473'), '2608900473');
      expect(PatchPumpSn.normalize('HSIP-2608900473'), '2608900473');
    });

    test('历史 hs-ip 前缀仍可解析', () {
      expect(PatchPumpSn.fromBroadcastName('hs-ip01'), '01');
      expect(PatchPumpSn.parse('hs-ip01'), '01');
    });

    test('无前缀的字母数字名可以直接作为 SN', () {
      expect(PatchPumpSn.fromBroadcastName('HS2608900473'), 'HS2608900473');
      expect(PatchPumpSn.normalize('01'), '01');
    });

    test('扫描匹配忽略前缀、连字符与大小写', () {
      expect(
        PatchPumpSn.matchesAdvertisement(
          target: '2608900473',
          advertisedSn: '2608900473',
          name: 'HSIP-2608900473',
        ),
        isTrue,
      );
      expect(
        PatchPumpSn.matchesAdvertisement(
          target: 'HSIP-2608900473',
          name: 'hsip-2608900473',
        ),
        isTrue,
      );
      expect(
        PatchPumpSn.matchesAdvertisement(
          target: '01',
          name: 'hs-ip01',
        ),
        isTrue,
      );
      expect(
        PatchPumpSn.matchesAdvertisement(
          target: '2608900473',
          name: 'OtherDevice',
        ),
        isFalse,
      );
    });
  });
}
