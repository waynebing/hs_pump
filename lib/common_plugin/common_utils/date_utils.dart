import 'package:intl/intl.dart';

class MyDateUtil {
  static int countBetweenDays(DateTime startTime, DateTime endTime) {
    return endTime.difference(startTime).inDays;
  }

  static String formatString(String date) {
    try {
      return DateFormat('yyyy-MM-dd').format(DateTime.parse(date));
    } catch (e) {
      return date;
    }
  }

  static String formatDateYMd(DateTime date) {
    try {
      return DateFormat('yyyy-MM-dd').format(date);
    } catch (e) {
      return '';
    }
  }

  static String formatyMdHm(String date) {
    try {
      return DateFormat('yyyy-MM-dd HH:mm').format(DateTime.parse(date));
    } catch (e) {
      return date;
    }
  }

  static String formatyMdHmSlash(String date) {
    try {
      return DateFormat('yyyy/MM/dd HH:mm').format(DateTime.parse(date));
    } catch (e) {
      return date;
    }
  }

  static String formatStryMdHmss(String date) {
    try {
      return DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.parse(date));
    } catch (e) {
      return date;
    }
  }

  static String formatyDateMdHmss(DateTime date) {
    try {
      return DateFormat('yyyy-MM-dd HH:mm:ss').format(date);
    } catch (e) {
      return '';
    }
  }

  /// CGM 入库用：秒/毫秒归零到分钟。
  static String measureTimeToMinute(DateTime date) {
    return formatyDateMdHmss(
      date.copyWith(second: 0, millisecond: 0, microsecond: 0),
    );
  }

  /// 将已有 measureTime 字符串归一化到分钟。
  static String normalizeMeasureTimeToMinute(String measureTime) {
    try {
      return measureTimeToMinute(DateTime.parse(measureTime));
    } catch (e) {
      return measureTime;
    }
  }

  static String formatyMdHmssFromStr(String date) {
    try {
      return DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.parse(date));
    } catch (e) {
      return date;
    }
  }

  static String formatByCharacter(String date) {
    try {
      return DateFormat('yyyy年MM月dd日').format(DateTime.parse(date));
    } catch (e) {
      return date;
    }
  }

  static String dateToMD(String date) {
    try {
      return DateFormat('MM-dd').format(DateTime.parse(date));
    } catch (e) {
      return date;
    }
  }

  static String dateToHM(String date) {
    try {
      final dt = DateTime.parse(date);
      final local = dt.isUtc ? dt.toLocal() : dt;
      return DateFormat('HH:mm').format(local);
    } catch (e) {
      return date;
    }
  }

  /// 格式化为：`3月18日 17:30`（适配原型图中的“月/日 + 时:分”展示）
  static String formatMonthDayHm(String date) {
    try {
      final dt = DateTime.parse(date);
      final local = dt.isUtc ? dt.toLocal() : dt;
      return DateFormat('M月d日 HH:mm').format(local);
    } catch (e) {
      return date;
    }
  }

  static String getShortTime(String dateStr) {
    String str = '';

    try {
      DateTime date = DateTime.parse(dateStr);
      DateTime curDate = DateTime.now();

      if (curDate.difference(date).inMinutes <= 10) {
        str = "刚刚";
      } else if (curDate.difference(date).inDays > 365) {
        str = date.toString();
      } else if (curDate.difference(date).inDays > 30) {
        str = date.toString();
      } else if (curDate.difference(date).inDays > 1) {
        str = "1天前";
      } else if (curDate.difference(date).inHours > 0) {
        str = '${curDate.difference(date).inHours}' + "小时前";
      } else if (curDate.difference(date).inMinutes < 60) {
        str = '${curDate.difference(date).inMinutes}' + '分钟前';
      }
    } catch (e) {
      return '';
    }

    return str;
  }

  static double getDaysFromCurrent(String dateStr) {

    try {
      DateTime date = DateTime.parse(dateStr);
      DateTime dateNoew = DateTime.now();
      int currentMills = dateNoew.millisecondsSinceEpoch;
      int applyMills = date.millisecondsSinceEpoch;
      var difference = (currentMills - applyMills)/(24*60*60*1000);
      return difference;
    } catch (e) {
      return 0;
    }
  }

  static int getMinutesFromCurrent(String dateStr) {
    try {
      DateTime date = DateTime.parse(dateStr);
      DateTime curDate = DateTime.now();
      var difference = curDate.difference(date).inMinutes;
      return difference;
    } catch (e) {
      return -1;
    }
  }

  static int getSecondsFromCurrent(String dateStr) {
    try {
      DateTime date = DateTime.parse(dateStr);
      DateTime curDate = DateTime.now();
      var difference = curDate.difference(date).inSeconds;
      return difference;
    } catch (e) {
      return -1;
    }
  }

  static bool isCommonDay(String current, String measureTime) {

    try {
      DateTime date = DateTime.parse(measureTime);
      DateTime curDate = DateTime.parse(current);
      return curDate.year == date.year && curDate.month == date.month && curDate.day == date.day;
    } catch (e) {
      return false;
    }
  }

  /// 测量时间距当前是否在 24 小时内（滚动窗口，非自然日）。
  static bool isMeasureTimeWithin24Hours(String measureTime) {
    final trimmed = measureTime.trim();
    if (trimmed.isEmpty) {
      return false;
    }
    final measuredAt = DateTime.tryParse(trimmed);
    if (measuredAt == null) {
      return false;
    }
    final local = measuredAt.isUtc ? measuredAt.toLocal() : measuredAt;
    final diffSeconds = calculateTimeDiffSecond(local, DateTime.now());
    return diffSeconds < 24 * 3600;
  }

  static String currentDay() {
    try {
      DateTime curDate = DateTime.now();
      return DateFormat('yyyy-MM-dd').format(curDate);
    } catch (e) {
      return '';
    }
  }

  static String formatYMD(String date) {
    try {
      DateTime time = DateTime.parse(date);
      String timeStr = '${time.year}/${time.month}/${time.day}';
      return timeStr;
    } catch (e) {
      return date;
    }
  }

  static String formatMdHm(String date) {
    try {
      return DateFormat('MM-dd HH:mm').format(DateTime.parse(date));
    } catch (e) {
      return date;
    }
  }

  static String timeAdd(String date,int addMill) {
    try {
      int srcMill = DateTime.parse(date).millisecondsSinceEpoch;
      return DateFormat('yyy-MM-dd HH:mm:ss').format(DateTime.fromMillisecondsSinceEpoch(srcMill+addMill));
    } catch (e) {
      return date;
    }
  }

  static int getMillisecondsTime(String dateStr) {
    try {
      DateTime date = DateTime.parse(dateStr);
      return date.millisecondsSinceEpoch;
    } catch (e) {
      return 0;
    }
  }

  static String formatMillSecondsToMdHms(int seconds) {
    try {
      return DateFormat('yyy-MM-dd HH:mm:ss').format(DateTime.fromMillisecondsSinceEpoch(seconds));
    } catch (e) {
      return '';
    }
  }

  static int calculateTimeDiffSecond(DateTime startTime, DateTime endTime) {
    return endTime.difference(startTime).inSeconds;
  }
}
