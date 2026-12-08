import 'dart:typed_data';

import 'package:ecare_health_flutter/eaglenos/eaglenos_parsed_frame.dart';

class FrameParser {
  static const String _tag = "FrameParser";
  static const List<int> startBytes = [235, 144];
  static const List<int> endBytes = [13, 10];
  static const int responseMinFrameLength = 14;
  static const int reportMinFrameLength = 11;

  FrameParser();

  static ParsedFrame? parseFrame(List<int> data) {
    if (data.length >= reportMinFrameLength &&
        data[0] == startBytes[0] &&
        data[1] == startBytes[1]) {

      ByteData buffer = ByteData.sublistView(Uint8List.fromList(data));
      int offset = 0;
      offset += 2;

      int frameSeq = buffer.getUint16(offset, Endian.big);
      offset += 2;

      int declaredLength = buffer.getUint16(offset, Endian.big);
      offset += 2;

      int commandCode = buffer.getInt8(offset);
      offset += 1;

      switch (commandCode) {
        case 8:
        case 9:
          return _parseAsReport(data, offset, frameSeq, commandCode);
        default:
          return _parseAsResponse(data, offset, frameSeq, commandCode);
      }
    } else {
      _logWarning("Invalid frame: incorrect length or start bytes.");
      return null;
    }
  }

  static ResponseData? _parseAsResponse(List<int> data, int offset, int frameSeq, int commandCode) {
    if (data.length < responseMinFrameLength) {
      return null;
    }

    ByteData buffer = ByteData.sublistView(Uint8List.fromList(data));

    // Read status code
    int statusCode = buffer.getUint8(offset);
    offset += 1;

    // Read extension
    int extension = buffer.getUint16(offset, Endian.big);
    offset += 2;

    // Calculate data segment length
    int dataSegmentLength = data.length - responseMinFrameLength;
    List<int> dataSegment = data.sublist(offset, offset + dataSegmentLength);
    offset += dataSegmentLength;

    // Read checksum
    int checksum = buffer.getUint16(offset, Endian.big);
    offset += 2;

    if (data.length < offset + 2) {
      return null;
    }
    int endByte0 = data[offset];
    int endByte1 = data[offset + 1];

    // Check end bytes
    if (endByte0 == endBytes[0] && endByte1 == endBytes[1]) {
      return ResponseData(
        frameSeq: frameSeq,
        commandCode: commandCode,
        statusCode: statusCode,
        extension: extension,
        dataSegment: dataSegment,
        checksum: checksum,
      );
    } else {
      _logWarning("Response frame end bytes mismatch.");
      return null;
    }
  }

  static ReportData? _parseAsReport(List<int> data, int offset, int frameSeq, int commandCode) {
    if (data.length < reportMinFrameLength) {
      return null;
    }

    ByteData buffer = ByteData.sublistView(Uint8List.fromList(data));
    int dataSegmentLength = data.length - reportMinFrameLength;
    List<int> dataSegment = data.sublist(offset, offset + dataSegmentLength);
    offset += dataSegmentLength;

    // Read checksum
    int checksum = buffer.getUint16(offset, Endian.big);
    offset += 2;

    if (data.length < offset + 2) {
      return null;
    }
    int endByte0 = data[offset];
    int endByte1 = data[offset + 1];


    // Check end bytes
    if (endByte0 == endBytes[0] && endByte1 == endBytes[1]) {
      return ReportData(
        frameSeq: frameSeq,
        commandCode: commandCode,
        dataSegment: dataSegment,
        checksum: checksum,
      );
    } else {
      _logWarning("Report frame end bytes mismatch.");
      return null;
    }
  }

  static void _logWarning(String message) {
    print("FrameParser: $message");
  }
}
