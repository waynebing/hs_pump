import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class BottomSheetPicker extends StatefulWidget {
  final int initialIndex;
  final Function(int selectIndex) onItemSelected;
  final List<String> items;

  const BottomSheetPicker({
    super.key,
    required this.initialIndex,
    required this.onItemSelected,
    required this.items,
  });

  @override
  BottomSheetPickerState createState() => BottomSheetPickerState();
}

class BottomSheetPickerState extends State<BottomSheetPicker> {
  late int _selectedIndex;
  late List<String> _items;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    _items = widget.items;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 300.w,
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
                  minimumSize: WidgetStateProperty.all(Size(88.w, 44.w)),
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
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_666666,
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                },
              ),
              TextButton(
                style: ButtonStyle(
                  minimumSize: WidgetStateProperty.all(Size(88.w, 44.w)),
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
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: COLOR_PRIMARY,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                onPressed: () {
                  widget.onItemSelected(_selectedIndex);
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
                  items: _items,
                  currentIndex: _selectedIndex,
                  onSelectedItemChanged: (index) {
                    setState(() {
                      _selectedIndex = index;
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
    final itemStyle = TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_20,
      color: COLOR_242424,
      fontWeight: FontWeight.w500,
    );
    return Expanded(
      child: SizedBox(
        height: 250.w,
        child: CupertinoPicker(
          squeeze: 1.05,
          selectionOverlay: Container(
          ),
          scrollController:
          FixedExtentScrollController(initialItem: currentIndex),
          itemExtent: 44.w,
          onSelectedItemChanged: onSelectedItemChanged,
          children: items
              .map((str) => Center(child: Text(str, style: itemStyle)))
              .toList(),
        ),
      ),
    );
  }
}

void showBottomSheetPicker({
  required BuildContext context,
  required int initialIndex,
  required Function(int index) onItemSelected,
  required List<String> items,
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
    builder: (_) => BottomSheetPicker(
      initialIndex: initialIndex,
      onItemSelected: onItemSelected,
      items: items,
    ),
  );
}
