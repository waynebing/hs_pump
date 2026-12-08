import '../protocol/pump_protocol_util.dart';

/// 协议墙钟时间（年字节 = 完整年 − 2000）。
class PumpWallTime {
  PumpWallTime(
    int yearByte,
    int month,
    int day,
    int hour,
    int minute,
    int second,
  )   : yearByte = yearByte & 0xff,
        month = month & 0xff,
        day = day & 0xff,
        hour = hour & 0xff,
        minute = minute & 0xff,
        second = second & 0xff,
        epochMillis = PumpProtocolUtil.wallMillis(
          yearByte & 0xff,
          month & 0xff,
          day & 0xff,
          hour & 0xff,
          minute & 0xff,
          second & 0xff,
        );

  final int yearByte;
  final int month;
  final int day;
  final int hour;
  final int minute;
  final int second;
  final int epochMillis;

  int get fullYear => PumpProtocolUtil.yearOffset + yearByte;

  @override
  String toString() {
    return '${PumpProtocolUtil.formatWallTime(yearByte, month, day, hour, minute, second)} '
        '(epochMs=$epochMillis)';
  }
}
