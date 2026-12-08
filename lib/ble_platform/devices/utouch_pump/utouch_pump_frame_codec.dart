import 'dart:typed_data';

import 'package:ecare_health_flutter/pump/utouch/protocol/pump_constants.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_byte_util.dart';

import 'utouch_pump_crc16.dart';

/// 组包 7e7e … 2e2e 明文帧（加解密由 [UtouchPumpCrypto] 完成）。
abstract final class UtouchPumpFrameCodec {
  /// 组装主机发送的明文一帧（未 AES）。
  ///
  /// [cmd16] 指令类别（小端写入，与实机泵一致）。
  /// [afterCmd] 指令后的负载，可为 null。
  static Uint8List buildHostPlainFrame(int cmd16, List<int>? afterCmd) {
    final rest = afterCmd ?? const <int>[];
    final innerLen = 1 + 2 + rest.length;
    final total = 2 + 1 + innerLen + 2 + 2;
    final p = Uint8List(total);
    var i = 0;
    p[i++] = 0x7e;
    p[i++] = 0x7e;
    p[i++] = innerLen;
    p[i++] = PumpConstants.resHost;
    PumpByteUtil.writeUint16Le(p, i, cmd16);
    i += 2;
    if (rest.isNotEmpty) {
      p.setRange(i, i + rest.length, rest);
      i += rest.length;
    }
    final crc = UtouchPumpCrc16.modbus(p, 3, innerLen);
    UtouchPumpCrc16.writeLe(p, i, crc);
    i += 2;
    p[i++] = 0x2e;
    p[i++] = 0x2e;
    return p;
  }

  /// 首次配对请求：指令 0x1010，后随 4 字节保留。
  static Uint8List buildPairingRequest() {
    return buildHostPlainFrame(
      PumpConstants.cmdPairRequest,
      const [0, 0, 0, 0],
    );
  }

  /// 发送 / 重连配对码：6 位十进制 -> 4 字节大端数值。
  static Uint8List buildPairingCodeFrame(int sixDigitDecimalCode) {
    if (sixDigitDecimalCode < 0 || sixDigitDecimalCode > 999999) {
      throw ArgumentError('pairing code must be 0..999999');
    }
    final code = Uint8List.fromList([
      (sixDigitDecimalCode >>> 24) & 0xff,
      (sixDigitDecimalCode >>> 16) & 0xff,
      (sixDigitDecimalCode >>> 8) & 0xff,
      sixDigitDecimalCode & 0xff,
    ]);
    return buildHostPlainFrame(PumpConstants.cmdPairCode, code);
  }

  /// 主机主动断开蓝牙（泵不回复）。
  static Uint8List buildHostDisconnect() {
    return buildHostPlainFrame(PumpConstants.cmdHostDisconnect, null);
  }
}
