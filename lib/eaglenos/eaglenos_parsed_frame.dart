class ParsedFrame {
  final int frameSeq;
  final int commandCode;
  int statusCode;
  final List<int> dataSegment;
  final int checksum;

  ParsedFrame({
    required this.frameSeq,
    required this.commandCode,
    this.statusCode = 0,
    required this.dataSegment,
    required this.checksum,
  });
}

class ResponseData extends ParsedFrame {
  final int extension;

  ResponseData({
    required super.frameSeq,
    required super.commandCode,
    required super.statusCode,
    required super.dataSegment,
    required super.checksum,
    required this.extension,
  });
}

/// 报告数据类，继承自ParsedFrame
class ReportData extends ParsedFrame {
  ReportData({
    required super.frameSeq,
    required super.commandCode,
    required super.dataSegment,
    required super.checksum,
  });
}