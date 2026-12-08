import '../protocol/pump_protocol_util.dart';

/// 按索引拉取历史时的流式应答（协议 §4.4.2，含 §4.4.3 记录体）。
class PumpHistoryStreamAck {
  PumpHistoryStreamAck({
    required this.flag,
    required this.historyType,
    required List<Object> records,
    required this.rawDataHex,
  })  : records = List<Object>.unmodifiable(records),
        record = records.isEmpty ? null : records.first;

  final int flag;
  final int historyType;
  final Object? record;
  final List<Object> records;
  final String rawDataHex;

  bool get uploading => flag == 1;
  bool get batchEnd => flag == 0;
  bool get hasRecords => records.isNotEmpty;

  @override
  String toString() {
    final type = PumpProtocolUtil.indexedHistoryTypeLabel(historyType);
    final body = hasRecords
        ? 'count=${records.length} first=${records.first}'
        : '(无记录体)';
    return 'HistoryStreamAck{uploading=$uploading, batchEnd=$batchEnd, '
        'type=$type, $body, raw=$rawDataHex}';
  }
}
