import '../protocol/pump_protocol_util.dart';
import 'pump_wall_time.dart';

/// 日输注总量历史（协议 4.4，8 字节/条，指令 0x0231）。
class PumpDailyTotalHistoryRecord {
  const PumpDailyTotalHistoryRecord({
    required this.code,
    required this.date,
    required this.basalUnits,
    required this.bolusUnits,
    required this.totalUnits,
  });

  final int code;
  final PumpWallTime date;
  final double basalUnits;
  final double bolusUnits;
  final double totalUnits;

  @override
  String toString() {
    return 'DailyTotalHistory{code=0x${PumpProtocolUtil.formatByteHex(code)}, '
        'date=$date, basal=$basalUnits U, bolus=$bolusUnits U, '
        'total=$totalUnits U}';
  }
}
