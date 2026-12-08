import 'dart:async';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/patch/presentation/patch_pump_view_model.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_proto_icons.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 泵端记录与本地库按 SN + 类型 + 时间去重后合并，后写入的覆盖先写入的。
List<PumpAlertData> mergePatchPumpAlertHistory({
  required List<PumpAlertData> local,
  required List<PumpAlertData> remote,
}) {
  final map = <String, PumpAlertData>{};
  void put(PumpAlertData row) {
    map['${row.pumpSN}|${row.alertType}|${row.alertTime}'] = row;
  }

  for (final row in local) {
    put(row);
  }
  for (final row in remote) {
    put(row);
  }
  final list = map.values.toList();
  list.sort((a, b) => b.alertTime.compareTo(a.alertTime));
  return list;
}

/// 报警中心历史：以设备 0x21 应答为准全量展示，再并入本地库中设备未带回的记录。
List<PumpAlertData> composePatchPumpAlertHistory({
  required List<PumpAlertData> local,
  required List<PumpAlertData> device,
}) {
  return mergePatchPumpAlertHistory(local: local, remote: device);
}

class PatchPumpAlarmPage extends StatefulWidget {
  const PatchPumpAlarmPage({super.key, required this.viewModel});

  final PatchPumpViewModel viewModel;

  @override
  State<PatchPumpAlarmPage> createState() => _PatchPumpAlarmPageState();
}

class _PatchPumpAlarmPageState extends State<PatchPumpAlarmPage> {
  int _tab = 0;
  bool _historyLoading = false;
  bool _historyLoaded = false;
  String? _historyError;
  List<PumpAlertData> _history = const [];

  Future<void> _loadHistory() async {
    setState(() {
      _historyLoading = _history.isEmpty;
      _historyError = null;
    });
    final end = DateTime.now();
    final start = widget.viewModel.state.snapshot.boundAt ?? end;
    try {
      final local = await widget.viewModel.loadLocalDeviceEventHistory(
        clipToVisibleWindow: false,
      );
      if (!mounted) return;
      setState(() {
        _history = local;
        _historyLoading = false;
        _historyLoaded = true;
        _historyError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _historyLoading = false;
        _historyLoaded = true;
        if (_history.isEmpty) {
          _historyError = error.toString();
        }
      });
    }

    try {
      final result = await widget.viewModel.queryDeviceEventHistory(
        start: start,
        end: end,
      );
      if (!mounted) return;
      final remote = result.data ?? const <PumpAlertData>[];
      setState(() {
        if (result.isSuccess || remote.isNotEmpty) {
          _history = composePatchPumpAlertHistory(
            local: _history,
            device: remote,
          );
        }
      });
    } catch (_) {}
  }

  void _selectTab(int index) {
    setState(() => _tab = index);
    if (index == 1 && !_historyLoaded && !_historyLoading) {
      unawaited(_loadHistory());
    }
  }

  @override
  Widget build(BuildContext context) {
    return PatchPumpScaffold(
      title: '报警中心',
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(12.w, 8.w, 12.w, 4.w),
            child: Row(
              children: [
                _AlarmTab(
                  label: '实时报警',
                  selected: _tab == 0,
                  onTap: () => _selectTab(0),
                ),
                _AlarmTab(
                  label: '历史记录',
                  selected: _tab == 1,
                  onTap: () => _selectTab(1),
                ),
              ],
            ),
          ),
          Expanded(
            child: _tab == 0 ? _buildLive() : _buildHistory(),
          ),
        ],
      ),
    );
  }

  Widget _buildLive() {
    return AnimatedBuilder(
      animation: widget.viewModel,
      builder: (context, _) {
        final alarms = widget.viewModel.state.snapshot.activeAlarms;
        if (alarms.isEmpty) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: const [_AlarmEmpty(label: '暂无实时报警')],
          );
        }
        return ListView(
          padding: EdgeInsets.fromLTRB(12.w, 8.w, 12.w, 24.w),
          children: alarms
              .map(
                (alarm) => _AlarmRow(
                  title: patchPumpAlarmCopyForCode(
                    alarm.code,
                    name: alarm.name,
                  ).title,
                  timeText: formatPatchPumpBolusTime(alarm.occurredAt),
                  critical: alarm.severity == PatchPumpAlarmSeverity.critical,
                  glyph: patchPumpAlarmGlyphForName(
                    patchPumpResolvedAlarmName(
                      code: alarm.code,
                      name: alarm.name,
                    ),
                  ),
                  onTap: () => showPatchPumpAlarmDetail(
                    context,
                    alarm.name,
                    code: alarm.code,
                  ),
                  onMute: () => widget.viewModel.stopBuzzer(),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _buildHistory() {
    return RefreshIndicator(
      onRefresh: _loadHistory,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(12.w, 8.w, 12.w, 24.w),
        children: [
          if (_historyLoading)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 32.w),
              child: const Center(child: CircularProgressIndicator()),
            )
          else if (_historyError != null && _history.isEmpty)
            PatchPumpPageMessage(
              icon: Icons.error_outline,
              title: '读取失败',
              message: _historyError!,
              action: Padding(
                padding: EdgeInsets.only(top: 16.w),
                child: PatchPumpMainButton(
                  label: '重新读取',
                  onPressed: _loadHistory,
                ),
              ),
            )
          else if (_history.isEmpty)
            const _AlarmEmpty(label: '暂无历史报警')
          else
            ..._history.map(
              (record) {
                final name = PatchPumpProtocolConstants.eventName(record.alertType);
                return _AlarmRow(
                  title: patchPumpAlertTypeLabel(record.alertType),
                  timeText: record.alertTime,
                  critical: PatchPumpProtocolConstants.isEmergencyEvent(
                    record.alertType,
                  ),
                  glyph: patchPumpAlarmGlyphForName(name),
                  onTap: () => showPatchPumpAlarmDetail(
                    context,
                    name,
                    code: record.alertType,
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _AlarmTab extends StatelessWidget {
  const _AlarmTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(vertical: 10.w),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_15,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? COLOR_PRIMARY : COLOR_666666,
                ),
              ),
            ),
            Container(
              height: 2.w,
              color: selected ? COLOR_PRIMARY : Colors.transparent,
            ),
          ],
        ),
      ),
    );
  }
}

class _AlarmEmpty extends StatelessWidget {
  const _AlarmEmpty({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 28.w, horizontal: 16.w),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_13,
          color: patchPumpHomeTextSub,
        ),
      ),
    );
  }
}

class _AlarmRow extends StatelessWidget {
  const _AlarmRow({
    required this.title,
    required this.timeText,
    required this.critical,
    required this.glyph,
    required this.onTap,
    this.onMute,
  });

  final String title;
  final String timeText;
  final bool critical;
  final PatchPumpAlarmGlyph glyph;
  final VoidCallback onTap;
  final VoidCallback? onMute;

  @override
  Widget build(BuildContext context) {
    final color = critical ? patchPumpHomeRed : patchPumpHomeOrange;
    final background = critical ? patchPumpHomeRedLight : patchPumpHomeOrangeLight;
    return Padding(
      padding: EdgeInsets.only(bottom: 10.w),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.w),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16.w),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.w),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16.w),
              boxShadow: patchPumpHomeCardShadows(),
            ),
            child: Row(
              children: [
                Container(
                  width: 38.w,
                  height: 38.w,
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(10.w),
                  ),
                  alignment: Alignment.center,
                  child: PatchPumpAlarmGlyphIcon(
                    glyph: glyph,
                    color: color,
                    size: 18.w,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_15,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                      SizedBox(height: 3.w),
                      Text(
                        timeText,
                        style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_12,
                          color: patchPumpHomeTextSub,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onMute != null)
                  TextButton(
                    onPressed: onMute,
                    child: const Text('消音'),
                  )
                else
                  Icon(
                    Icons.chevron_right,
                    size: 18.w,
                    color: patchPumpHomeTextSub,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
