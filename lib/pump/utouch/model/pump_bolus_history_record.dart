import '../protocol/pump_protocol_util.dart';
import 'pump_wall_time.dart';

/// 大剂量历史（协议 4.1 / 4.7 单条 12 字节）。
class PumpBolusHistoryRecord {
  const PumpBolusHistoryRecord({
    required this.code,
    required this.endTime,
    required this.timeByte,
    required this.typeByte,
    required this.doseUnits,
    required this.reserved,
    required this.recent2hLayout,
  });

  final int code;
  final PumpWallTime endTime;
  final int timeByte;
  final int typeByte;
  final double doseUnits;
  final int reserved;
  final bool recent2hLayout;

  @override
  String toString() {
    return 'BolusHistory{code=0x${PumpProtocolUtil.formatByteHex(code)}, '
        'end=$endTime, timeB=$timeByte, '
        'type=${PumpProtocolUtil.bolusTypeLabel(typeByte)}'
        '(0x${PumpProtocolUtil.formatByteHex(typeByte)}), '
        'dose=$doseUnits U, recent2h=$recent2hLayout}';
  }
}
