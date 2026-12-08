import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class DateTimePickerBottomSheet extends StatefulWidget {
  final DateTime initialDateTime;
  final Function(DateTime) onDateTimeSelected;

  const DateTimePickerBottomSheet({
    super.key,
    required this.initialDateTime,
    required this.onDateTimeSelected,
  });

  @override
  DateTimePickerBottomSheetState createState() =>
      DateTimePickerBottomSheetState();
}

class DateTimePickerBottomSheetState extends State<DateTimePickerBottomSheet> {
  late int _selectedYear;
  late int _selectedMonth;
  late int _selectedDay;
  late int _selectedHour;
  late int _selectedMinute;

  @override
  void initState() {
    super.initState();
    final dt = widget.initialDateTime;
    _selectedYear = dt.year;
    _selectedMonth = dt.month;
    _selectedDay = dt.day;
    _selectedHour = dt.hour;
    _selectedMinute = dt.minute;
  }

  List<int> _daysInMonth(int year, int month) {
    final lastDay = DateTime(year, month + 1, 0).day;
    return List<int>.generate(lastDay, (i) => i + 1);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    // 生成年份列表，限制到当前年份
    final years = List<int>.generate(now.year - 2019, (i) => 2020 + i);

    // 根据选中的年份确定月份范围
    List<int> generateMonths() {
      if (_selectedYear < now.year) {
        return List<int>.generate(12, (i) => i + 1);
      } else if (_selectedYear == now.year) {
        return List<int>.generate(now.month, (i) => i + 1);
      } else {
        return List<int>.generate(12, (i) => i + 1);
      }
    }

    // 根据选中的年月确定日期范围
    List<int> generateDays() {
      final daysInMonth = _daysInMonth(_selectedYear, _selectedMonth);
      if (_selectedYear < now.year) {
        return daysInMonth;
      } else if (_selectedYear == now.year) {
        if (_selectedMonth < now.month) {
          return daysInMonth;
        } else if (_selectedMonth == now.month) {
          return List<int>.generate(now.day, (i) => i + 1);
        } else {
          return daysInMonth;
        }
      } else {
        return daysInMonth;
      }
    }

    // 根据选中的年月日确定小时范围
    List<int> generateHours() {
      if (_selectedYear < now.year) {
        return List<int>.generate(24, (i) => i);
      } else if (_selectedYear == now.year) {
        if (_selectedMonth < now.month) {
          return List<int>.generate(24, (i) => i);
        } else if (_selectedMonth == now.month) {
          if (_selectedDay < now.day) {
            return List<int>.generate(24, (i) => i);
          } else if (_selectedDay == now.day) {
            return List<int>.generate(now.hour + 1, (i) => i);
          } else {
            return List<int>.generate(24, (i) => i);
          }
        } else {
          return List<int>.generate(24, (i) => i);
        }
      } else {
        return List<int>.generate(24, (i) => i);
      }
    }

    // 根据选中的年月日时确定分钟范围
    List<int> generateMinutes() {
      if (_selectedYear < now.year) {
        return List<int>.generate(60, (i) => i);
      } else if (_selectedYear == now.year) {
        if (_selectedMonth < now.month) {
          return List<int>.generate(60, (i) => i);
        } else if (_selectedMonth == now.month) {
          if (_selectedDay < now.day) {
            return List<int>.generate(60, (i) => i);
          } else if (_selectedDay == now.day) {
            if (_selectedHour < now.hour) {
              return List<int>.generate(60, (i) => i);
            } else if (_selectedHour == now.hour) {
              return List<int>.generate(now.minute + 1, (i) => i);
            } else {
              return List<int>.generate(60, (i) => i);
            }
          } else {
            return List<int>.generate(60, (i) => i);
          }
        } else {
          return List<int>.generate(60, (i) => i);
        }
      } else {
        return List<int>.generate(60, (i) => i);
      }
    }

    // 生成各个时间单位的选择列表
    final months = generateMonths();
    final days = generateDays();
    final hours = generateHours();
    final minutes = generateMinutes();

    return Container(
      height: 280.w,
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                style: ButtonStyle(
                  minimumSize: WidgetStateProperty.all(Size(75.w, 35.w)),
                  foregroundColor: WidgetStateProperty.all(Colors.transparent),
                  backgroundColor: WidgetStateProperty.all(Colors.transparent),
                  shape: WidgetStateProperty.all(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6.w),
                    ),
                  ),
                ),
                child: Text(
                  '取消',
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_14,
                      color: COLOR_333333),
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                },
              ),
              TextButton(
                style: ButtonStyle(
                  minimumSize: WidgetStateProperty.all(Size(75.w, 35.w)),
                  foregroundColor: WidgetStateProperty.all(Colors.transparent),
                  backgroundColor: WidgetStateProperty.all(Colors.transparent),
                  shape: WidgetStateProperty.all(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6.w),
                    ),
                  ),
                ),
                child: Text(
                  '确认',
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_14,
                      color: COLOR_333333),
                ),
                onPressed: () {
                  final dt = DateTime(
                    _selectedYear,
                    _selectedMonth,
                    _selectedDay,
                    _selectedHour,
                    _selectedMinute,
                  );
                  widget.onDateTimeSelected(dt);
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // 年
                _buildPicker(
                  items: years.map((y) => '$y年').toList(),
                  currentIndex: _selectedYear - years.first,
                  onSelectedItemChanged: (index) {
                    setState(() {
                      _selectedYear = years[index];
                      // 调整月份，如果新选的年份没有当前选中的月份
                      final newMonths = generateMonths();
                      if (!newMonths.contains(_selectedMonth)) {
                        _selectedMonth = newMonths.last;
                      }

                      // 调整日期，如果新选的年月没有当前选中的日期
                      final newDays = generateDays();
                      if (!newDays.contains(_selectedDay)) {
                        _selectedDay = newDays.last;
                      }

                      // 调整小时，如果新选的年月日没有当前选中的小时
                      final newHours = generateHours();
                      if (!newHours.contains(_selectedHour)) {
                        _selectedHour = newHours.last;
                      }

                      // 调整分钟，如果新选的年月日时没有当前选中的分钟
                      final newMinutes = generateMinutes();
                      if (!newMinutes.contains(_selectedMinute)) {
                        _selectedMinute = newMinutes.last;
                      }
                    });
                  },
                ),
                // 月
                _buildPicker(
                  items: months.map((m) => '$m月').toList(),
                  currentIndex: _selectedMonth - 1,
                  onSelectedItemChanged: (index) {
                    setState(() {
                      _selectedMonth = months[index];
                      // 调整日期，如果新选的月份没有当前选中的日期
                      final newDays = generateDays();
                      if (!newDays.contains(_selectedDay)) {
                        _selectedDay = newDays.last;
                      }

                      // 调整小时，如果新选的年月日没有当前选中的小时
                      final newHours = generateHours();
                      if (!newHours.contains(_selectedHour)) {
                        _selectedHour = newHours.last;
                      }

                      // 调整分钟，如果新选的年月日时没有当前选中的分钟
                      final newMinutes = generateMinutes();
                      if (!newMinutes.contains(_selectedMinute)) {
                        _selectedMinute = newMinutes.last;
                      }
                    });
                  },
                ),
                // 日
                _buildPicker(
                  items: days.map((d) => '$d日').toList(),
                  currentIndex: _selectedDay - 1,
                  onSelectedItemChanged: (index) {
                    setState(() {
                      _selectedDay = days[index];
                      // 调整小时，如果新选的年月日没有当前选中的小时
                      final newHours = generateHours();
                      if (!newHours.contains(_selectedHour)) {
                        _selectedHour = newHours.last;
                      }

                      // 调整分钟，如果新选的年月日时没有当前选中的分钟
                      final newMinutes = generateMinutes();
                      if (!newMinutes.contains(_selectedMinute)) {
                        _selectedMinute = newMinutes.last;
                      }
                    });
                  },
                ),
                // 时
                _buildPicker(
                  items: hours
                      .map((h) => h.toString().padLeft(2, '0') + '时')
                      .toList(),
                  currentIndex: _selectedHour,
                  onSelectedItemChanged: (index) {
                    setState(() {
                      _selectedHour = hours[index];
                      // 调整分钟，如果新选的年月日时没有当前选中的分钟
                      final newMinutes = generateMinutes();
                      if (!newMinutes.contains(_selectedMinute)) {
                        _selectedMinute = newMinutes.last;
                      }
                    });
                  },
                ),
                // 分
                _buildPicker(
                  items: minutes
                      .map((m) => m.toString().padLeft(2, '0') + '分')
                      .toList(),
                  currentIndex: _selectedMinute,
                  onSelectedItemChanged: (index) {
                    setState(() {
                      _selectedMinute = minutes[index];
                    });
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPicker({
    required List<String> items,
    required int currentIndex,
    required ValueChanged<int> onSelectedItemChanged,
  }) {
    return Expanded(
      child: SizedBox(
        height: 230.w,
        child: CupertinoPicker(
          squeeze: 1.1,
          selectionOverlay: Container(
          ),
          scrollController:
              FixedExtentScrollController(initialItem: currentIndex),
          itemExtent: 35.w,
          onSelectedItemChanged: onSelectedItemChanged,
          children: items
              .map((str) =>
                  Center(child: Text(str, style: TextStyle(fontSize: 16.w))))
              .toList(),
        ),
      ),
    );
  }
}

void showDateTimePickerBottomSheet({
  required BuildContext context,
  required DateTime initialDateTime,
  required Function(DateTime) onDateTimeSelected,
}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(8.w),
      ),
    ),
    builder: (_) => DateTimePickerBottomSheet(
      initialDateTime: initialDateTime,
      onDateTimeSelected: onDateTimeSelected,
    ),
  );
}
