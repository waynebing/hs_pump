import 'package:date_format/date_format.dart';

class DateTimeUtil{

  static String formartDate(int timeStamp){
    return formatDate(DateTime.now(), [yyyy, '-', mm, '-', dd]);
  }
  static String formartNowDate(){
    return formatDate(DateTime.now(), [yyyy, '-', mm, '-', dd,' ',HH, ':', nn, ':', ss , '.' , SSS]);
  }

  ///获取当前时间时间戳
  static int getTimeStamp(){
    return DateTime.now().millisecondsSinceEpoch;
  }
}