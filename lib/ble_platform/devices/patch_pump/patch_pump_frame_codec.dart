import 'dart:convert';
import 'dart:typed_data';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_decoded_frame.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_payload_cipher.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';

class PatchPumpFrameCodec {
  const PatchPumpFrameCodec();

  static const int fcbEncMask = 0x80;

  /// Builds a plaintext frame (FCB=0).
  Uint8List buildPlain(int seq, int cmd, Uint8List data) =>
      _buildWireFrame(seq: seq, cmd: cmd, data: data, fcb: 0x00);

  /// Builds an encrypted frame (FCB ENC=1).
  Uint8List buildEncrypted(
    int seq,
    int cmd,
    Uint8List data,
    PatchPumpPayloadCipher cipher,
  ) {
    final inner = _buildInnerPayload(seq, cmd, data);
    final encrypted = cipher.encryptPayload(inner);
    return _buildWireFrameFromPayload(encrypted, fcb: fcbEncMask);
  }

  bool isValid(Uint8List frame) => _validateWireFrame(frame);

  bool isEncryptedWireFrame(Uint8List frame) =>
      isValid(frame) && (frame[2] & fcbEncMask) != 0;

  int readCmd(Uint8List frame, {PatchPumpPayloadCipher? cipher}) =>
      decode(frame, cipher ?? const PatchPumpPlaintextPayloadCipher()).cmd;

  int readSeq(Uint8List frame, {PatchPumpPayloadCipher? cipher}) =>
      decode(frame, cipher ?? const PatchPumpPlaintextPayloadCipher()).seq;

  Uint8List readPayload(
    Uint8List frame, {
    PatchPumpPayloadCipher? cipher,
  }) =>
      decode(frame, cipher ?? const PatchPumpPlaintextPayloadCipher()).data;

  PatchPumpDecodedFrame decode(
    Uint8List frame,
    PatchPumpPayloadCipher cipher,
  ) {
    if (!_validateWireFrame(frame)) {
      throw const FormatException('invalid patch pump wire frame');
    }
    final fcb = frame[2];
    final payloadLen = frame[3];
    final wirePayload = Uint8List.sublistView(frame, 4, 4 + payloadLen);
    final encrypted = (fcb & fcbEncMask) != 0;
    final inner = encrypted ? cipher.decryptPayload(wirePayload) : wirePayload;
    if (inner.length < 3) {
      throw const FormatException('patch pump inner payload too short');
    }
    final seq = inner[0] | (inner[1] << 8);
    final cmd = inner[2];
    final dataLen = inner.length - 3;
    final data = dataLen <= 0
        ? Uint8List(0)
        : Uint8List.sublistView(inner, 3, 3 + dataLen);
    return PatchPumpDecodedFrame(
      seq: seq,
      cmd: cmd,
      data: data,
      encrypted: encrypted,
      fcb: fcb,
    );
  }

  Uint8List _buildWireFrame({
    required int seq,
    required int cmd,
    required Uint8List data,
    required int fcb,
  }) =>
      _buildWireFrameFromPayload(_buildInnerPayload(seq, cmd, data), fcb: fcb);

  Uint8List _buildInnerPayload(int seq, int cmd, Uint8List data) {
    final inner = Uint8List(3 + data.length);
    inner[0] = seq & 0xff;
    inner[1] = (seq >> 8) & 0xff;
    inner[2] = cmd & 0xff;
    if (data.isNotEmpty) {
      inner.setRange(3, 3 + data.length, data);
    }
    return inner;
  }

  Uint8List _buildWireFrameFromPayload(Uint8List payload, {required int fcb}) {
    final frame = Uint8List(5 + payload.length);
    frame[0] = PatchPumpProtocolConstants.sync0;
    frame[1] = PatchPumpProtocolConstants.sync1;
    frame[2] = fcb & 0xff;
    frame[3] = payload.length;
    frame.setRange(4, 4 + payload.length, payload);
    frame[frame.length - 1] = _xor8(frame, frame.length - 1);
    return frame;
  }

  bool _validateWireFrame(Uint8List frame) {
    if (frame.length < 8) return false;
    if (frame[0] != PatchPumpProtocolConstants.sync0 ||
        frame[1] != PatchPumpProtocolConstants.sync1) {
      return false;
    }
    final payloadLen = frame[3];
    if (payloadLen < 3 || frame.length != payloadLen + 5) return false;
    return _xor8(frame, frame.length - 1) == frame[frame.length - 1];
  }

  static int _xor8(Uint8List data, int len) {
    var x = 0;
    for (var i = 0; i < len; i++) {
      x ^= data[i];
    }
    return x & 0xff;
  }

  static String bytesToHex(Uint8List bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static Uint8List hexToBytes(String hex) {
    final clean = hex.replaceAll(RegExp(r'\s+'), '');
    if (clean.isEmpty) return Uint8List(0);
    if (clean.length.isOdd) {
      throw const FormatException('hex string must contain complete bytes');
    }
    final bytes = Uint8List(clean.length ~/ 2);
    for (var i = 0; i < bytes.length; i++) {
      final value = int.tryParse(clean.substring(i * 2, i * 2 + 2), radix: 16);
      if (value == null) throw const FormatException('invalid hex string');
      bytes[i] = value;
    }
    return bytes;
  }

  static String decodeAsciiPayload(String payloadHex) {
    final bytes = hexToBytes(payloadHex);
    final zeroIndex = bytes.indexOf(0);
    final content = zeroIndex < 0 ? bytes : bytes.sublist(0, zeroIndex);
    return latin1.decode(content).trim();
  }
}
