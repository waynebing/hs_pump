import 'dart:typed_data';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_frame_codec.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';

class PatchPumpFrameDecoder {
  static const int _minFrameSize = 8;
  static const int _maxFrameSize = 247;

  final BytesBuilder _buffer = BytesBuilder(copy: false);

  List<Uint8List> append(Uint8List chunk) {
    final frames = <Uint8List>[];
    if (chunk.isEmpty) return frames;
    _buffer.add(chunk);
    final data = _buffer.takeBytes();
    var cursor = 0;
    while (cursor + 1 < data.length) {
      if (data[cursor] != PatchPumpProtocolConstants.sync0 ||
          data[cursor + 1] != PatchPumpProtocolConstants.sync1) {
        cursor++;
        continue;
      }
      if (data.length - cursor < 4) break;
      final frameLength = data[cursor + 3] + 5;
      if (frameLength < _minFrameSize || frameLength > _maxFrameSize) {
        cursor++;
        continue;
      }
      if (data.length - cursor < frameLength) break;
      final frame = Uint8List.sublistView(data, cursor, cursor + frameLength);
      if (const PatchPumpFrameCodec().isValid(frame)) {
        frames.add(frame);
        cursor += frameLength;
      } else {
        cursor++;
      }
    }
    if (cursor < data.length) {
      _buffer.add(Uint8List.sublistView(data, cursor));
    }
    return frames;
  }

  void reset() {
    _buffer.clear();
  }
}
