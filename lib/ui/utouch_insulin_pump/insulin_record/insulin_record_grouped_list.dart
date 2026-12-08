import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/entity/pump_data_by_date_entity.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/insulin_record/utouch_insulin_record_display.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 胰岛素记录按日期分组列表（联影泵与贴敷泵共用）。
class InsulinRecordGroupedListView extends StatelessWidget {
  const InsulinRecordGroupedListView({
    super.key,
    required this.loading,
    required this.dayRows,
    required this.emptyTip,
    required this.scrollController,
    required this.onRefresh,
    required this.onScrollNotification,
    required this.showListFooter,
    required this.isLoadingMore,
    required this.showNoMoreFooter,
  });

  final bool loading;
  final List<PumpDataByDateDayRow> dayRows;
  final String emptyTip;
  final ScrollController scrollController;
  final Future<void> Function() onRefresh;
  final bool Function(ScrollNotification notification) onScrollNotification;
  final bool showListFooter;
  final bool isLoadingMore;
  final bool showNoMoreFooter;

  @override
  Widget build(BuildContext context) {
    if (loading && dayRows.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (dayRows.isEmpty) {
      return _emptyWidget(emptyTip);
    }
    return NotificationListener<ScrollNotification>(
      onNotification: onScrollNotification,
      child: RefreshIndicator(
        color: COLOR_PRIMARY,
        onRefresh: onRefresh,
        child: ListView.builder(
          controller: scrollController,
          physics: const AlwaysScrollableScrollPhysics(
            parent: ClampingScrollPhysics(),
          ),
          padding: EdgeInsets.only(bottom: 20.w),
          itemCount: dayRows.length + (showListFooter ? 1 : 0),
          itemBuilder: (context, index) {
            if (index < dayRows.length) {
              return RepaintBoundary(
                child: _daySection(dayRows[index]),
              );
            }
            return _listFooter(
              isLoadingMore: isLoadingMore,
              showNoMoreFooter: showNoMoreFooter,
            );
          },
        ),
      ),
    );
  }
}

Widget _listFooter({
  required bool isLoadingMore,
  required bool showNoMoreFooter,
}) {
  if (isLoadingMore) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 16.w),
      child: Center(
        child: SizedBox(
          width: 22.w,
          height: 22.w,
          child: const CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
  if (showNoMoreFooter) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 16.w),
      child: Center(
        child: Text(
          '没有更多数据',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_14,
            color: COLOR_999999,
          ),
        ),
      ),
    );
  }
  return SizedBox(height: 48.w);
}

Widget _daySection(PumpDataByDateDayRow dayRow) {
  final records =
      UtouchInsulinRecordDisplay.mergeForDisplay(dayRow.data ?? []);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: EdgeInsets.fromLTRB(12.w, 16.w, 12.w, 8.w),
        child: Row(
          children: [
            Text(
              dayRow.measureDate ?? '--',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_14,
                fontWeight: FontWeight.w500,
                color: Colors.black,
              ),
            ),
            const Spacer(),
            Text(
              '日总量: ',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_14,
                fontWeight: FontWeight.w500,
                color: COLOR_666666,
              ),
            ),
            Text(
              '${UtouchInsulinRecordDisplay.dailyTotalLabel(dayRow.totalDose)}U',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_14,
                fontWeight: FontWeight.w500,
                color: Colors.black,
              ),
            ),
            SizedBox(width: 12.w)
          ],
        ),
      ),
      Container(
        margin: EdgeInsets.symmetric(horizontal: 12.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8.w),
          boxShadow: cardBoxShadows(),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            _tableHeader(),
            if (records.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 20.w),
                child: Text(
                  '暂无记录',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_14,
                    color: COLOR_999999,
                  ),
                ),
              )
            else ...[
              SizedBox(height: 15.w),
              for (int i = 0; i < records.length; i++)
                _tableRow(records[i], i == records.length - 1),
            ],
          ],
        ),
      ),
    ],
  );
}

Widget _tableHeader() {
  return Container(
    color: COLOR_F8F9FB,
    height: 44.w,
    width: double.infinity,
    padding: EdgeInsets.only(left: 16.w),
    child: Row(
      children: [
        Expanded(flex: 3, child: _headerCell('类型')),
        Expanded(flex: 3, child: _headerCell('时段')),
        Expanded(flex: 2, child: _headerCell('执行时间')),
        Expanded(
          flex: 2,
          child: _headerCell('剂量(U)', align: TextAlign.center),
        ),
      ],
    ),
  );
}

Widget _headerCell(String text, {TextAlign align = TextAlign.left}) {
  return Text(
    text,
    textAlign: align,
    style: TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_14,
      color: COLOR_666666,
      fontWeight: FontWeight.w500,
    ),
  );
}

Widget _tableRow(PumpDataByDateRecord record, bool isLast) {
  return Container(
    padding: EdgeInsets.only(left: 16.w, bottom: 20.w),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: _dataCell(
            UtouchInsulinRecordDisplay.typeLabel(record),
            align: TextAlign.left,
          ),
        ),
        Expanded(
          flex: 3,
          child: _dataCell(
            UtouchInsulinRecordDisplay.timePeriodLabel(record),
            align: TextAlign.left,
          ),
        ),
        Expanded(
          flex: 2,
          child: _dataCell(
            UtouchInsulinRecordDisplay.execTimeLabel(record),
            align: TextAlign.left,
          ),
        ),
        Expanded(
          flex: 2,
          child: _dataCell(
            UtouchInsulinRecordDisplay.doseLabel(record),
            align: TextAlign.center,
          ),
        ),
      ],
    ),
  );
}

Widget _dataCell(String text, {TextAlign align = TextAlign.left}) {
  return Text(
    text,
    textAlign: align,
    style: TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_14,
      color: Colors.black,
      fontWeight: FontWeight.w500,
    ),
  );
}

Widget _emptyWidget(String emptyTip) {
  return SizedBox(
    width: double.infinity,
    child: Column(
      children: [
        SizedBox(height: 150.w),
        Image.asset(
          ImageConfig.glucose_empty,
          width: 80.w,
          height: 80.w,
        ),
        SizedBox(height: 16.w),
        Text(
          emptyTip.isNotEmpty ? emptyTip : '无胰岛素记录',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            color: COLOR_999999,
          ),
        ),
      ],
    ),
  );
}
