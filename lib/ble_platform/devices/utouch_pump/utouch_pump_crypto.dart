import 'dart:typed_data';

import 'package:ecare_health_flutter/pump/utouch/protocol/pump_constants.dart';
import 'package:pointycastle/export.dart';

/// 协议 3.2 密钥解析 + 3.3 AES128-ECB（明文补零到 16 字节整数倍）。
abstract final class UtouchPumpCrypto {
  /// 与协议文档一致的 generate_key：64 字节混淆输入 -> 16 字节 AES 密钥。
  static Uint8List? generateKey(List<int> input64) {
    if (input64.length < PumpConstants.obfuscatedKeyLen) {
      return null;
    }
    final output = Uint8List(PumpConstants.aesKeyLen);
    for (var i = 0; i < 64; i++) {
      final v = input64[i] & 0xff;
      output[i % 16] = (output[i % 16] ^ v) & 0xff;
      output[(i + 5) % 16] = (output[(i + 5) % 16] + v) & 0xff;
      final rot = ((v >>> 4) | (v << 4)) & 0xff;
      output[(i + 11) % 16] = (output[(i + 11) % 16] ^ rot) & 0xff;
    }
    for (var i = 0; i < 16; i++) {
      final a = output[i] & 0xff;
      final b = output[(i + 7) % 16] & 0xff;
      final c = output[(i + 13) % 16] & 0xff;
      output[i] = ((a + b) ^ c) & 0xff;
    }
    return output;
  }

  static Uint8List? aesEcbEncrypt(Uint8List key16, List<int> plain) {
    try {
      final padded = pkcsZeroPad(plain);
      return _processEcb(key16, padded, encrypt: true);
    } catch (_) {
      return null;
    }
  }

  static Uint8List? aesEcbDecrypt(Uint8List key16, List<int> cipher) {
    if (cipher.isEmpty || cipher.length % 16 != 0) {
      return null;
    }
    try {
      return _processEcb(key16, Uint8List.fromList(cipher), encrypt: false);
    } catch (_) {
      return null;
    }
  }

  /// 协议：不足 16 字节整数倍则补零（NoPadding + 自补零）。
  static Uint8List pkcsZeroPad(List<int> plain) {
    final rem = plain.length % 16;
    final pad = rem == 0 ? 0 : 16 - rem;
    if (pad == 0) {
      return Uint8List.fromList(plain);
    }
    final out = Uint8List(plain.length + pad);
    out.setRange(0, plain.length, plain);
    return out;
  }

  static Uint8List _processEcb(
    Uint8List key16,
    Uint8List input, {
    required bool encrypt,
  }) {
    final cipher = ECBBlockCipher(AESEngine())
      ..init(encrypt, KeyParameter(key16));
    final out = Uint8List(input.length);
    for (var offset = 0; offset < input.length; offset += 16) {
      cipher.processBlock(input, offset, out, offset);
    }
    return out;
  }
}
