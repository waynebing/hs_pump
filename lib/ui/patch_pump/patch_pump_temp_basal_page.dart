import 'dart:async';

import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_segment.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_temp_basal_preview.dart';
import 'package:ecare_health_flutter/pump/patch/presentation/patch_pump_view_model.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_basal_overlay_chart.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

class PatchPumpTempBasalPage extends StatefulWidget {
  const PatchPumpTempBasalPage({super.key, required this.viewModel});

  final PatchPumpViewModel viewModel;

  @override
  State<PatchPumpTempBasalPage> createState() => _PatchPumpTempBasalPageState();
}

class _PatchPumpTempBasalPageState extends State<PatchPumpTempBasalPage> {
  PatchPumpTempBasalKind _kind = PatchPumpTempBasalKind.percent;
  int _percentDelta = 20;
  double _rate = 1.2;
  double _durationHours = 0.5;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    final profile = widget.viewModel.state.snapshot.appliedBasalProfile;
    if (profile != null && profile.segments.isNotEmpty) {
      final now = DateTime.now();
      final nowSec = now
              .difference(DateTime(now.year, now.month, now.day))
              .inSeconds %
          86400;
      final current = profile.segments.firstWhere(
        (segment) =>
            nowSec >= segment.startSecond && nowSec < segment.endSecond,
        orElse: () => profile.segments.first,
      );
      _rate = (current.rateX100 / 100.0).clamp(
        PatchPumpTempBasalLimits.minRateUph,
        PatchPumpTempBasalLimits.maxRateUph,
      );
    }
  }

  List<PumpBasalSegment> get _baseSegments {
    final profile = widget.viewModel.state.snapshot.appliedBasalProfile ??
        widget.viewModel.state.snapshot.basalPreset;
    if (profile == null || profile.segments.isEmpty) {
      return [
        PumpBasalSegment(startMinutes: 0, endMinutes: 24 * 60, rateUph: 1.0),
      ];
    }
    return patchPumpBasalProfileToSegments(profile);
  }

  List<PatchPumpTempBasalBar> get _previewBars {
    final now = DateTime.now();
    return patchPumpTempBasalPreviewBars(
      base: _baseSegments,
      windowStartMinutes: now.hour * 60 + now.minute,
      durationMinutes: (_durationHours * 60).round(),
      kind: _kind,
      percentDelta: _percentDelta,
      fixedRateUph: _rate,
    );
  }

  Future<void> _dispatch() async {
    final snapshot = widget.viewModel.state.snapshot;
    if (!snapshot.canSendTherapy ||
        snapshot.lifecycleStage != PatchPumpLifecycleStage.infusing) {
      showPatchPumpTherapyGate(
        context,
        reason: snapshot.therapyTemplateOnlyReason,
      );
      return;
    }
    final confirmed = await confirmPatchPumpPrototypeAction(
      title: '确认输注',
      message: patchPumpTempBasalConfirmMessage(
        kind: _kind,
        percentDelta: _percentDelta,
        rateUph: _rate,
        durationHours: _durationHours,
      ),
      confirmLabel: '确认',
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final result = await widget.viewModel.applyTempBasal(
      kind: _kind,
      percentDelta: _percentDelta,
      rateX100: (_rate * 100).round(),
      durationMinutes: (_durationHours * 60).round(),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!result.isSuccess) {
      showPatchPumpResult(context, result);
      return;
    }
    await Get.dialog<bool>(
      const PatchPumpCenterDialog(
        title: '已下发临时基础率',
        message: '泵将按调整后的基础率运行，到期自动恢复。',
        confirmLabel: '完成',
      ),
      barrierDismissible: false,
    );
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _openDurationPicker() async {
    final picked = await showPatchPumpTempDurationPicker(
      context,
      hours: _durationHours,
    );
    if (picked == null || !mounted) return;
    setState(() => _durationHours = picked);
  }

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    return PatchPumpScaffold(
      title: '设置临时基础率',
      pageBackgroundColor: patchPumpHomeBg,
      navBackgroundColor: patchPumpHomeBg,
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(16.w, 8.w, 16.w, 16.w),
              children: [
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.fromLTRB(16.w, 14.w, 16.w, 10.w),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16.w),
                    boxShadow: patchPumpHomeCardShadows(),
                  ),
                  child: PatchPumpBasalOverlayChart(bars: _previewBars),
                ),
                SizedBox(height: 14.w),
                Row(
                  children: [
                    Expanded(
                      child: PatchPumpSchemeChip(
                        label: '按百分比',
                        selected: _kind == PatchPumpTempBasalKind.percent,
                        onTap: () => setState(
                          () => _kind = PatchPumpTempBasalKind.percent,
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: PatchPumpSchemeChip(
                        label: '按固定值',
                        selected: _kind == PatchPumpTempBasalKind.absolute,
                        onTap: () => setState(
                          () => _kind = PatchPumpTempBasalKind.absolute,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 14.w),
                if (_kind == PatchPumpTempBasalKind.percent)
                  _stepperCard(
                    hint: '相对当前标准调整',
                    valueText:
                        '${_percentDelta >= 0 ? '+' : ''}$_percentDelta',
                    unit: '%',
                    onMinus: () => setState(() {
                      _percentDelta = (_percentDelta -
                              PatchPumpTempBasalLimits.percentStep)
                          .clamp(
                        PatchPumpTempBasalLimits.minPercent,
                        PatchPumpTempBasalLimits.maxPercent,
                      );
                    }),
                    onPlus: () => setState(() {
                      _percentDelta = (_percentDelta +
                              PatchPumpTempBasalLimits.percentStep)
                          .clamp(
                        PatchPumpTempBasalLimits.minPercent,
                        PatchPumpTempBasalLimits.maxPercent,
                      );
                    }),
                  )
                else
                  _stepperCard(
                    hint: '设置临时固定基础率',
                    valueText: _rate.toStringAsFixed(1),
                    unit: 'U/h',
                    onMinus: () => setState(() {
                      _rate = ((_rate - PatchPumpTempBasalLimits.rateStep) * 10)
                              .round() /
                          10;
                      _rate = _rate.clamp(
                        PatchPumpTempBasalLimits.minRateUph,
                        PatchPumpTempBasalLimits.maxRateUph,
                      );
                    }),
                    onPlus: () => setState(() {
                      _rate = ((_rate + PatchPumpTempBasalLimits.rateStep) * 10)
                              .round() /
                          10;
                      _rate = _rate.clamp(
                        PatchPumpTempBasalLimits.minRateUph,
                        PatchPumpTempBasalLimits.maxRateUph,
                      );
                    }),
                  ),
                SizedBox(height: 16.w),
                Text(
                  '持续时长（小时）',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_13,
                    fontWeight: FontWeight.w700,
                    color: patchPumpHomeTextMain,
                  ),
                ),
                SizedBox(height: 10.w),
                _stepperCard(
                  hint: '',
                  valueText: _durationHours.toStringAsFixed(1),
                  unit: '',
                  valueTappable: true,
                  onValueTap: () => unawaited(_openDurationPicker()),
                  onMinus: () => setState(() {
                    _durationHours = PatchPumpTempBasalLimits.clampDurationHours(
                      _durationHours - 0.5,
                    );
                  }),
                  onPlus: () => setState(() {
                    _durationHours = PatchPumpTempBasalLimits.clampDurationHours(
                      _durationHours + 0.5,
                    );
                  }),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, 10.w, 20.w, bottomSafe + 12.w),
            child: TextButton(
              style: _busy
                  ? PatchPumpButtonStyles.mainButtonUnableStyle.copyWith(
                      minimumSize:
                          WidgetStateProperty.all(Size(double.infinity, 45.w)),
                    )
                  : PatchPumpButtonStyles.mainButtonPositiveStyle.copyWith(
                      minimumSize:
                          WidgetStateProperty.all(Size(double.infinity, 45.w)),
                    ),
              onPressed: _busy ? null : () => unawaited(_dispatch()),
              child: Text(
                _busy ? '下发中…' : '开始输注临时基础率',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_16,
                  color: _busy ? COLOR_666666 : Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepperCard({
    required String hint,
    required String valueText,
    required String unit,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
    bool valueTappable = false,
    VoidCallback? onValueTap,
  }) {
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 16.w, 16.w, 16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.w),
        boxShadow: patchPumpHomeCardShadows(),
      ),
      child: Column(
        children: [
          if (hint.isNotEmpty)
            Text(
              hint,
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_12,
                color: patchPumpHomeTextSub,
              ),
            ),
          if (hint.isNotEmpty) SizedBox(height: 8.w),
          Row(
            children: [
              PatchPumpCircleStepButton(
                label: '－',
                enabled: true,
                onStep: () {
                  onMinus();
                  return true;
                },
              ),
              Expanded(
                child: GestureDetector(
                  onTap: valueTappable ? onValueTap : null,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        valueText,
                        style: TextStyle(
                          fontSize: 26.w,
                          fontWeight: FontWeight.w700,
                          color: patchPumpHomeTextMain,
                        ),
                      ),
                      if (unit.isNotEmpty) ...[
                        SizedBox(width: 4.w),
                        Text(
                          unit,
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_14,
                            color: patchPumpHomeTextSub,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              PatchPumpCircleStepButton(
                label: '＋',
                enabled: true,
                onStep: () {
                  onPlus();
                  return true;
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<double?> showPatchPumpTempDurationPicker(
  BuildContext context, {
  required double hours,
}) {
  final clamped = PatchPumpTempBasalLimits.clampDurationHours(hours);
  var hourIndex = clamped.floor().clamp(0, 12);
  var minuteIs30 = (clamped - hourIndex) >= 0.5;
  if (hourIndex == 0 && !minuteIs30) minuteIs30 = true;
  if (hourIndex == 12) minuteIs30 = false;

  return showModalBottomSheet<double>(
    context: context,
    backgroundColor: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16.w)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: SizedBox(
          height: 280.w,
          child: StatefulBuilder(
            builder: (context, setModal) {
              void syncConstraints() {
                if (hourIndex == 0 && !minuteIs30) {
                  minuteIs30 = true;
                }
                if (hourIndex == 12 && minuteIs30) {
                  minuteIs30 = false;
                }
              }

              return Column(
                children: [
                  SizedBox(
                    height: 48.w,
                    child: Row(
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: Text(
                            '取消',
                            style: TextStyle(
                              fontSize: CommonTextStyles.TEXT_SIZE_16,
                              color: patchPumpHomeTextSub,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            '持续时长',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: CommonTextStyles.TEXT_SIZE_16,
                              fontWeight: FontWeight.w700,
                              color: patchPumpHomeTextMain,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            syncConstraints();
                            final value = hourIndex + (minuteIs30 ? 0.5 : 0.0);
                            Navigator.of(ctx).pop(
                              PatchPumpTempBasalLimits.clampDurationHours(value),
                            );
                          },
                          child: Text(
                            '完成',
                            style: TextStyle(
                              fontSize: CommonTextStyles.TEXT_SIZE_16,
                              fontWeight: FontWeight.w600,
                              color: patchPumpHomePrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Expanded(
                                child: CupertinoPicker(
                                  scrollController: FixedExtentScrollController(
                                    initialItem: hourIndex,
                                  ),
                                  itemExtent: 36.w,
                                  onSelectedItemChanged: (index) {
                                    setModal(() {
                                      hourIndex = index;
                                      syncConstraints();
                                    });
                                  },
                                  children: [
                                    for (var h = 0; h <= 12; h++)
                                      Center(
                                        child: Text(
                                          '$h',
                                          style: TextStyle(
                                            fontSize:
                                                CommonTextStyles.TEXT_SIZE_18,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Text(
                                '小时',
                                style: TextStyle(
                                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                                  color: patchPumpHomeTextSub,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Row(
                            children: [
                              Expanded(
                                child: CupertinoPicker(
                                  scrollController: FixedExtentScrollController(
                                    initialItem: minuteIs30 ? 1 : 0,
                                  ),
                                  itemExtent: 36.w,
                                  onSelectedItemChanged: (index) {
                                    setModal(() {
                                      minuteIs30 = index == 1;
                                      syncConstraints();
                                    });
                                  },
                                  children: [
                                    for (final label in ['00', '30'])
                                      Center(
                                        child: Text(
                                          label,
                                          style: TextStyle(
                                            fontSize:
                                                CommonTextStyles.TEXT_SIZE_18,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Text(
                                '分钟',
                                style: TextStyle(
                                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                                  color: patchPumpHomeTextSub,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );
    },
  );
}
