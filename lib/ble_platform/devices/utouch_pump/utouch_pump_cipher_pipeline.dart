import 'dart:typed_data';

import 'package:ecare_health_flutter/pump/utouch/protocol/pump_frame.dart';

import 'utouch_pump_crypto.dart';

typedef UtouchPumpPlainFrameConsumer = void Function(Uint8List frame);

/// AES-ECB 通知解密流水线，从密文块中提取完整明文帧。
class UtouchPumpCipherPipeline {
  final BytesBuilder _cipherBuffer = BytesBuilder(copy: false);
  Uint8List _plainBuffer = Uint8List(0);

  void reset() {
    _cipherBuffer.clear();
    _plainBuffer = Uint8List(0);
  }

  /// 喂入 notify 密文块；返回 false 表示 AES 解密失败。
  bool feedCipherChunk(
    Uint8List? sessionKey16,
    List<int>? chunk,
    UtouchPumpPlainFrameConsumer consumer,
  ) {
    if (sessionKey16 == null) {
      return true;
    }
    if (chunk == null || chunk.isEmpty) {
      return true;
    }

    _cipherBuffer.add(chunk);
    final all = _cipherBuffer.toBytes();
    final take = (all.length ~/ 16) * 16;
    if (take <= 0) {
      return true;
    }

    final decryptBuf = Uint8List.sublistView(all, 0, take);
    _cipherBuffer.clear();
    if (all.length > take) {
      _cipherBuffer.add(all.sublist(take));
    }

    for (var o = 0; o + 16 <= decryptBuf.length; o += 16) {
      final block = Uint8List.sublistView(decryptBuf, o, o + 16);
      final plain = UtouchPumpCrypto.aesEcbDecrypt(sessionKey16, block);
      if (plain == null) {
        return false;
      }
      _appendPlain(plain);
    }

    _drainCompleteFrames(consumer);
    return true;
  }

  void _appendPlain(Uint8List chunk) {
    final merged = Uint8List(_plainBuffer.length + chunk.length);
    merged.setRange(0, _plainBuffer.length, _plainBuffer);
    merged.setRange(_plainBuffer.length, merged.length, chunk);
    _plainBuffer = merged;
  }

  void _drainCompleteFrames(UtouchPumpPlainFrameConsumer consumer) {
    while (true) {
      final span = PumpFrame.findFirstCompleteFrameSpan(
        _plainBuffer,
        _plainBuffer.length,
      );
      if (span == null) {
        break;
      }
      final start = span[0];
      final flen = span[1];
      final frame = Uint8List.fromList(
        PumpFrame.sliceFrame(_plainBuffer, start, flen),
      );
      _plainBuffer = Uint8List.sublistView(_plainBuffer, start + flen);
      consumer(frame);
    }
  }
}
