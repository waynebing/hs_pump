import 'dart:typed_data';
class TimeStruct {
  final int year;
  final int month;
  final int day;
  final int hour;
  final int minute;
  final int second;
  final int daylightSaving;

  TimeStruct.fromBytes(Uint8List data)
      : year = data.length >= 8
      ? ((data[0] & 255) << 8 | data[1] & 255)
      : 0,
        month = data.length >= 8 ? data[2] : 0,
        day = data.length >= 8 ? data[3] : 0,
        hour = data.length >= 8 ? data[4] : 0,
        minute = data.length >= 8 ? data[5] : 0,
        second = data.length >= 8 ? data[6] : 0,
        daylightSaving = data.length >= 8 ? data[7] : 0;

  TimeStruct.fromDateTime(DateTime dateTime)
      : year = dateTime.year,
        month = dateTime.month,
        day = dateTime.day,
        hour = dateTime.hour,
        minute = dateTime.minute,
        second = dateTime.second,
        daylightSaving = 0;                 // dart中不支持夏令时, 默认为0
        // daylightSaving = dateTime.isDST ? 1 : 0;

  DateTime toDateTime() {
    return DateTime(
      year,
      month,
      day,
      hour,
      minute,
      second,
    );
  }

  @override
  String toString() {
    return 'TimeStruct{year=$year, month=$month, day=$day, hour=$hour, '
        'minute=$minute, second=$second, daylightSaving=$daylightSaving}';
  }
}
