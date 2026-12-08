import 'dart:convert';
import 'dart:typed_data';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';

class PatchPumpBasalDecodeResult {
  const PatchPumpBasalDecodeResult({
    required this.profile,
    required this.isCompleteDay,
  });

  final PatchPumpBasalProfile profile;
  final bool isCompleteDay;
}

class PatchPumpProtocolMapper {
  const PatchPumpProtocolMapper();

  /// V1.5: fixed 48 half-hour slots, 2 bytes rate x100 each (96 bytes total).
  static const int basalFixedSegmentCount = PatchPumpProtocolConstants.basalFixedSegmentCount;
  static const int basalSegmentDurationSeconds = PatchPumpProtocolConstants.basalSegmentDurationSeconds;
  static const int basalFixedPayloadBytes = PatchPumpProtocolConstants.basalFixedPayloadBytes;

  String encodeUint16(int value) {
    if (value < 0 || value > 0xffff) {
      throw RangeError.range(value, 0, 0xffff, 'value');
    }
    final data = ByteData(2)..setUint16(0, value, Endian.little);
    return bytesToHex(data.buffer.asUint8List());
  }

  String encodeUint32(int value) {
    if (value < 0 || value > 0xffffffff) {
      throw RangeError.range(value, 0, 0xffffffff, 'value');
    }
    final data = ByteData(4)..setUint32(0, value, Endian.little);
    return bytesToHex(data.buffer.asUint8List());
  }

  String encodeTimeRange(DateTime start, DateTime end) {
    if (!end.isAfter(start)) {
      throw ArgumentError.value(end, 'end', 'must be after start');
    }
    final data = ByteData(8)
      ..setUint32(
        0,
        start.millisecondsSinceEpoch ~/ Duration.millisecondsPerSecond,
        Endian.little,
      )
      ..setUint32(
        4,
        end.millisecondsSinceEpoch ~/ Duration.millisecondsPerSecond,
        Endian.little,
      );
    return bytesToHex(data.buffer.asUint8List());
  }

  String encodeBolus(PatchPumpBolusRequest request) {
    if (request.doseX100 <= 0 || request.doseX100 > 0xffff) {
      throw RangeError.range(request.doseX100, 1, 0xffff, 'doseX100');
    }
    final durationSec = request.durationMin * 60;
    if (durationSec < 0 || durationSec > 0xffff) {
      throw RangeError.range(durationSec, 0, 0xffff, 'durationSec');
    }
    final squareDose = request.squareDoseX100;
    if (squareDose < 0 || squareDose > 0xffff) {
      throw RangeError.range(squareDose, 0, 0xffff, 'squareDoseX100');
    }
    final data = ByteData(7)
      ..setUint8(0, request.mode.protocolValue)
      ..setUint16(1, request.doseX100, Endian.little);
    switch (request.mode) {
      case PatchPumpBolusMode.regular:
        data.setUint16(3, 0, Endian.little);
        data.setUint16(5, 0, Endian.little);
      case PatchPumpBolusMode.square:
        data.setUint16(3, durationSec, Endian.little);
        data.setUint16(5, 0, Endian.little);
      case PatchPumpBolusMode.dual:
        data.setUint16(3, squareDose, Endian.little);
        data.setUint16(5, durationSec, Endian.little);
    }
    return bytesToHex(data.buffer.asUint8List());
  }

  PatchPumpBolusRequest decodeBolus(String payloadHex) {
    final bytes = hexToBytes(payloadHex);
    if (bytes.isEmpty) {
      throw const FormatException('bolus payload empty');
    }
    final mode = PatchPumpBolusMode.values.firstWhere(
      (value) => value.protocolValue == bytes[0],
      orElse: () => PatchPumpBolusMode.regular,
    );
    final doseX100 = bytes.length >= 3 ? _readUint16Le(bytes, 1) : 0;
    final field3 = bytes.length >= 5 ? _readUint16Le(bytes, 3) : 0;
    final field5 = bytes.length >= 7 ? _readUint16Le(bytes, 5) : 0;
    return switch (mode) {
      PatchPumpBolusMode.regular => PatchPumpBolusRequest(
          doseX100: doseX100,
          mode: mode,
        ),
      PatchPumpBolusMode.square => PatchPumpBolusRequest(
          doseX100: doseX100,
          mode: mode,
          durationMin: field3 ~/ 60,
        ),
      PatchPumpBolusMode.dual => PatchPumpBolusRequest(
          doseX100: doseX100,
          mode: mode,
          squareDoseX100: field3,
          durationMin: field5 ~/ 60,
        ),
    };
  }

  String encodeTempBasal({
    required DateTime start,
    required DateTime end,
    required int rateX100,
  }) {
    if (!end.isAfter(start)) {
      throw ArgumentError.value(end, 'end', 'must be after start');
    }
    if (rateX100 < 0 || rateX100 > 0xffff) {
      throw RangeError.range(rateX100, 0, 0xffff, 'rateX100');
    }
    final data = ByteData(10)
      ..setUint32(
        0,
        start.millisecondsSinceEpoch ~/ Duration.millisecondsPerSecond,
        Endian.little,
      )
      ..setUint32(
        4,
        end.millisecondsSinceEpoch ~/ Duration.millisecondsPerSecond,
        Endian.little,
      )
      ..setUint16(8, rateX100, Endian.little);
    return bytesToHex(data.buffer.asUint8List());
  }

  /// V1.5 basal profile is always a single 96-byte payload.
  String encodeBasalPayload(PatchPumpBasalProfile profile) {
    return bytesToHex(_encodeFixedBasalRates(profile));
  }

  PatchPumpBasalDecodeResult decodeBasalPayload(String payloadHex) {
    final bytes = hexToBytes(payloadHex);
    return decodeBasalRates(bytes);
  }

  PatchPumpBasalDecodeResult decodeBasalRates(List<int> bytes) {
    final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    if (data.length != basalFixedPayloadBytes) {
      throw FormatException(
        'invalid basal payload length: expected $basalFixedPayloadBytes bytes',
      );
    }
    final segments = <PatchPumpBasalSegment>[];
    for (var index = 0; index < basalFixedSegmentCount; index++) {
      final offset = index * 2;
      final startSecond = index * basalSegmentDurationSeconds;
      final endSecond = index == basalFixedSegmentCount - 1
          ? 86400
          : (index + 1) * basalSegmentDurationSeconds;
      segments.add(
        PatchPumpBasalSegment(
          sequence: index + 1,
          startSecond: startSecond,
          endSecond: endSecond,
          rateX100: _readUint16Le(data, offset),
        ),
      );
    }
    final profile = PatchPumpBasalProfile(segments);
    return PatchPumpBasalDecodeResult(
      profile: profile,
      isCompleteDay: true,
    );
  }

  bool coversCompleteDay(PatchPumpBasalProfile profile) {
    return _coversCompleteDay(profile);
  }

  String decodeAscii(String payloadHex) {
    final bytes = hexToBytes(payloadHex);
    final zeroIndex = bytes.indexOf(0);
    final content = zeroIndex < 0 ? bytes : bytes.sublist(0, zeroIndex);
    return latin1.decode(content).trim();
  }

  Uint8List _encodeFixedBasalRates(PatchPumpBasalProfile profile) {
    final rates = List<int>.filled(basalFixedSegmentCount, 0);
    final segments = profile.segments;
    if (segments.isEmpty) {
      throw ArgumentError.value(profile, 'profile', 'must contain segments');
    }
    for (var slot = 0; slot < basalFixedSegmentCount; slot++) {
      final slotStart = slot * basalSegmentDurationSeconds;
      rates[slot] = _rateForSecond(segments, slotStart);
    }
    final bytes = Uint8List(basalFixedPayloadBytes);
    for (var index = 0; index < basalFixedSegmentCount; index++) {
      _writeUint16Le(bytes, index * 2, rates[index]);
    }
    return bytes;
  }

  int _rateForSecond(List<PatchPumpBasalSegment> segments, int second) {
    for (final segment in segments) {
      if (second >= segment.startSecond && second < segment.endSecond) {
        return segment.rateX100;
      }
    }
    return segments.last.rateX100;
  }

  bool _coversCompleteDay(PatchPumpBasalProfile profile) {
    final segments = profile.segments;
    if (segments.isEmpty || segments.first.startSecond != 0 || segments.last.endSecond != 86400) {
      return false;
    }
    for (var index = 0; index < segments.length; index++) {
      if (segments[index].sequence != index + 1) return false;
      if (index > 0 && segments[index - 1].endSecond != segments[index].startSecond) {
        return false;
      }
    }
    return true;
  }

  void _writeUint16Le(Uint8List bytes, int offset, int value) {
    bytes[offset] = value & 0xff;
    bytes[offset + 1] = (value >> 8) & 0xff;
  }

  int _readUint16Le(Uint8List bytes, int offset) {
    return bytes[offset] | (bytes[offset + 1] << 8);
  }

  static String bytesToHex(Uint8List bytes) => bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();

  static Uint8List hexToBytes(String hex) {
    final clean = hex.replaceAll(RegExp(r'\s+'), '');
    if (clean.isEmpty) return Uint8List(0);
    if (clean.length.isOdd) {
      throw const FormatException('hex string must contain complete bytes');
    }
    final bytes = Uint8List(clean.length ~/ 2);
    for (var index = 0; index < bytes.length; index++) {
      final value = int.tryParse(
        clean.substring(index * 2, index * 2 + 2),
        radix: 16,
      );
      if (value == null) throw const FormatException('invalid hex string');
      bytes[index] = value;
    }
    return bytes;
  }
}
