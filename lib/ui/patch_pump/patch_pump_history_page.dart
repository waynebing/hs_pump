import 'dart:async';

import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/pump/patch/presentation/patch_pump_view_model.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_history_display.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 贴敷泵胰岛素图谱「更多数据」：按日分组展示基础率 / 大剂量。
class PatchPumpHistoryPage extends StatefulWidget {
  const PatchPumpHistoryPage({super.key, required this.viewModel});

  final PatchPumpViewModel viewModel;

  @override
  State<PatchPumpHistoryPage> createState() => _PatchPumpHistoryPageState();
}

class _PatchPumpHistoryPageState extends State<PatchPumpHistoryPage> {
  bool _loading = true;
  String? _error;
  List<PatchPumpHistoryDayGroup> _dayGroups = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_loadHistory());
  }

  DateTime get _queryEnd => DateTime.now();

  DateTime _queryStart(DateTime end) {
    final boundAt = widget.viewModel.state.snapshot.boundAt;
    var start = boundAt ?? end.subtract(const Duration(hours: 24));
    if (!end.isAfter(start)) {
      start = end.subtract(const Duration(seconds: 1));
    }
    return start;
  }

  Future<void> _loadHistory() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final end = _queryEnd;
    final start = _queryStart(end);
    final infusionResult = await widget.viewModel.queryInfusionHistory(
      start: start,
      end: end,
    );
    if (!mounted) return;
    final infusion = infusionResult.data;
    final groups = PatchPumpHistoryDisplay.fromRecords(
      basalRecords: infusion?.basalRecords ?? const [],
      bolusRecords: infusion?.bolusRecords ?? const [],
    );
    setState(() {
      _loading = false;
      _dayGroups = groups;
      if (!infusionResult.isSuccess && groups.isEmpty) {
        _error = infusionResult.message.isNotEmpty
            ? infusionResult.message
            : '读取历史失败';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return PatchPumpScaffold(
      title: '历史数据',
      pageBackgroundColor: patchPumpHomeBg,
      body: RefreshIndicator(
        color: patchPumpHomePrimary,
        onRefresh: _loadHistory,
        child: _loading && _dayGroups.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(height: 120.w),
                  const Center(child: CircularProgressIndicator()),
                ],
              )
            : _dayGroups.isEmpty
                ? _emptyView()
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.only(bottom: 24.w),
                    itemCount: _dayGroups.length + 1,
                    itemBuilder: (context, index) {
                      if (index == _dayGroups.length) {
                        return _noMoreFooter();
                      }
                      return _daySection(_dayGroups[index]);
                    },
                  ),
      ),
    );
  }

  Widget _emptyView() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: 150.w),
        Center(
          child: Image.asset(
            ImageConfig.glucose_empty,
            width: 80.w,
            height: 80.w,
          ),
        ),
        SizedBox(height: 16.w),
        Center(
          child: Text(
            _error ?? '无胰岛素记录',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: COLOR_999999,
            ),
          ),
        ),
      ],
    );
  }

  Widget _daySection(PatchPumpHistoryDayGroup day) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16.w, 16.w, 16.w, 8.w),
          child: Row(
            children: [
              Text(
                day.dateLabel,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                  fontWeight: FontWeight.w500,
                  color: patchPumpHomeTextMain,
                ),
              ),
              const Spacer(),
              Text(
                '日总量: ',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                  fontWeight: FontWeight.w500,
                  color: patchPumpHomeTextSub,
                ),
              ),
              Text(
                day.totalDoseLabel,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                  fontWeight: FontWeight.w600,
                  color: patchPumpHomeTextMain,
                ),
              ),
            ],
          ),
        ),
        Container(
          margin: EdgeInsets.symmetric(horizontal: 12.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12.w),
            boxShadow: patchPumpHomeCardShadows(),
          ),
          child: Column(
            children: [
              for (var i = 0; i < day.entries.length; i++)
                _entryRow(
                  day.entries[i],
                  showDivider: i != day.entries.length - 1,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _entryRow(PatchPumpHistoryEntry entry, {required bool showDivider}) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(14.w, 14.w, 14.w, 14.w),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _typeIcon(basal: entry.isBasal),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.title,
                            style: TextStyle(
                              fontSize: CommonTextStyles.TEXT_SIZE_14,
                              fontWeight: FontWeight.w600,
                              color: patchPumpHomeTextMain,
                            ),
                          ),
                        ),
                        Text(
                          entry.doseLabel,
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_14,
                            fontWeight: FontWeight.w600,
                            color: patchPumpHomeTextMain,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 4.w),
                    Row(
                      children: [
                        Text(
                          entry.startLabel,
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_12,
                            color: patchPumpHomeTextSub,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          entry.endLabel,
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_12,
                            color: patchPumpHomeTextSub,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (showDivider)
          Padding(
            padding: EdgeInsets.only(left: 60.w),
            child: Divider(
              height: 1.w,
              thickness: 1.w,
              color: patchPumpHomeBorder,
            ),
          ),
      ],
    );
  }

  Widget _typeIcon({required bool basal}) {
    final color = basal ? patchPumpHomeGreen : patchPumpHomeOrange;
    return Container(
      width: 36.w,
      height: 36.w,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Icon(
        basal ? Icons.check : Icons.restaurant,
        size: 18.w,
        color: Colors.white,
      ),
    );
  }

  Widget _noMoreFooter() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 20.w),
      child: Center(
        child: Text(
          '没有更多数据',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_13,
            color: patchPumpHomeTextWeak,
          ),
        ),
      ),
    );
  }
}
