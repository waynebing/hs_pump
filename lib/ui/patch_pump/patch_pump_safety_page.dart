import 'dart:async';

import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_safety_feature_store.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/patch/presentation/patch_pump_view_model.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 对照原型 `safety-settings`。
/// 最大基础率、最大大剂量、常规大剂量输注速度、低药量报警会下发 0x82 / 0x83 / 0x1D / 0x1E；其余项仅保存在本机。
class PatchPumpSafetyPage extends StatefulWidget {
  const PatchPumpSafetyPage({super.key, required this.viewModel});

  final PatchPumpViewModel viewModel;

  @override
  State<PatchPumpSafetyPage> createState() => _PatchPumpSafetyPageState();
}

class _PatchPumpSafetyPageState extends State<PatchPumpSafetyPage> {
  static const _lowMedKey = PatchPumpSafetyFeatureStore.lowMedKey;
  static const _infusionRateKey = PatchPumpSafetyFeatureStore.infusionRateKey;
  static const _tempBasalKey = PatchPumpSafetyFeatureStore.tempBasalKey;
  static const _squareBolusKey = PatchPumpSafetyFeatureStore.squareBolusKey;

  late double _maxBasal;
  late double _maxBolus;
  late double _maxDaily;
  var _lowMed = 50.0;
  var _infusionRate = 3.0;
  var _tempBasalEnabled = false;
  var _squareBolusEnabled = false;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    final policy = widget.viewModel.state.snapshot.safetyPolicy;
    _maxBasal = policy.maxBasalRateX100 / 100.0;
    _maxBolus = policy.maxBolusX100 / 100.0;
    _maxDaily = policy.maxDailyBolusX100 / 100.0;
    _infusionRate = policy.regularBolusRateX100 / 100.0;
    _lowMed = policy.reservoirLowLimitX100 / 100.0;
    unawaited(_restoreLocal());
  }

  Future<void> _restoreLocal() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _infusionRate = prefs.getDouble(_infusionRateKey) ?? 3;
      _tempBasalEnabled = prefs.getBool(_tempBasalKey) ?? false;
      _squareBolusEnabled = prefs.getBool(_squareBolusKey) ?? false;
    });
  }

  Future<void> _persistLocal() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_lowMedKey, _lowMed);
    await prefs.setDouble(_infusionRateKey, _infusionRate);
    await prefs.setBool(_tempBasalKey, _tempBasalEnabled);
    await prefs.setBool(_squareBolusKey, _squareBolusEnabled);
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    await _persistLocal();
    final result = await widget.viewModel.applySafetyLimits(
      PatchPumpSafetyPolicy(
        maxBasalRateX100: (_maxBasal * 100).round(),
        maxDailyBasalX100: (_maxDaily * 100).round(),
        maxBolusX100: (_maxBolus * 100).round(),
        maxDailyBolusX100: (_maxDaily * 100).round(),
        regularBolusRateX100: (_infusionRate * 100).round(),
        reservoirLowLimitX100: (_lowMed * 100).round(),
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!result.isSuccess) {
      showPatchPumpResult(context, result);
      return;
    }
    final connected = widget.viewModel.state.snapshot.isReady;
    showPatchPumpMessage(
      context,
      title: '已保存',
      message: connected
          ? '已保存并下发最大基础率、最大大剂量、常规大剂量输注速度、低药量报警阈值。其余参数保存在本机。'
          : '已保存到本机。连接泵后会下发最大基础率、最大大剂量、常规大剂量输注速度和低药量报警阈值。',
      onClose: () {
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    return PatchPumpScaffold(
      title: '安全参数设置',
      pageBackgroundColor: patchPumpHomeBg,
      navBackgroundColor: patchPumpHomeBg,
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(16.w, 8.w, 16.w, 16.w),
              children: [
                _sectionTitle('最大基础率'),
                _stepperField(
                  valueText: InsulinDosageFormat.forDoseDisplay(_maxBasal),
                  unit: 'U/h',
                  onMinus: () => setState(() {
                    _maxBasal = ((_maxBasal - 0.1) * 10).round() / 10;
                    _maxBasal = _maxBasal.clamp(0.1, 10.0);
                  }),
                  onPlus: () => setState(() {
                    _maxBasal = ((_maxBasal + 0.1) * 10).round() / 10;
                    _maxBasal = _maxBasal.clamp(0.1, 10.0);
                  }),
                ),
                _sectionTitle('最大大剂量'),
                _stepperField(
                  valueText: InsulinDosageFormat.forDoseDisplay(_maxBolus),
                  unit: 'U',
                  onMinus: () => setState(() {
                    _maxBolus = ((_maxBolus - 0.5) * 10).round() / 10;
                    _maxBolus = _maxBolus.clamp(0.5, 25.0);
                  }),
                  onPlus: () => setState(() {
                    _maxBolus = ((_maxBolus + 0.5) * 10).round() / 10;
                    _maxBolus = _maxBolus.clamp(0.5, 25.0);
                  }),
                ),
                _sectionTitle('低药量报警'),
                _stepperField(
                  valueText: _lowMed.round().toString(),
                  unit: 'U',
                  onMinus: () => setState(() {
                    _lowMed = (_lowMed - 1).clamp(5.0, 80.0);
                  }),
                  onPlus: () => setState(() {
                    _lowMed = (_lowMed + 1).clamp(5.0, 80.0);
                  }),
                ),
                _sectionTitle('常规大剂量输注速度'),
                _stepperField(
                  valueText: _infusionRate.round().toString(),
                  unit: 'U/min',
                  onMinus: () => setState(() {
                    _infusionRate = (_infusionRate - 1).clamp(1.0, 15.0);
                  }),
                  onPlus: () => setState(() {
                    _infusionRate = (_infusionRate + 1).clamp(1.0, 15.0);
                  }),
                ),
                SizedBox(height: 18.w),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16.w),
                    boxShadow: patchPumpHomeCardShadows(),
                  ),
                  child: Column(
                    children: [
                      _switchRow(
                        label: '临时基础率',
                        value: _tempBasalEnabled,
                        onChanged: (value) =>
                            setState(() => _tempBasalEnabled = value),
                        showDivider: true,
                      ),
                      _switchRow(
                        label: '方波/双波大剂量',
                        value: _squareBolusEnabled,
                        onChanged: (value) =>
                            setState(() => _squareBolusEnabled = value),
                        showDivider: false,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, 10.w, 20.w, bottomSafe + 12.w),
            child: SizedBox(
              width: double.infinity,
              child: TextButton(
                style: _busy
                    ? PatchPumpButtonStyles.mainButtonUnableStyle.copyWith(
                        minimumSize: WidgetStateProperty.all(
                          Size(double.infinity, 45.w),
                        ),
                      )
                    : PatchPumpButtonStyles.mainButtonPositiveStyle.copyWith(
                        minimumSize: WidgetStateProperty.all(
                          Size(double.infinity, 45.w),
                        ),
                      ),
                onPressed: _busy ? null : () => unawaited(_save()),
                child: Text(
                  _busy ? '保存中…' : '保存',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    color: _busy ? COLOR_666666 : Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4.w, 14.w, 4.w, 10.w),
      child: Text(
        title,
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_13,
          fontWeight: FontWeight.w700,
          color: patchPumpHomeTextMain,
        ),
      ),
    );
  }

  Widget _stepperField({
    required String valueText,
    required String unit,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
  }) {
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 14.w, 16.w, 14.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.w),
        boxShadow: patchPumpHomeCardShadows(),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            valueText,
            style: TextStyle(
              fontSize: 22.w,
              fontWeight: FontWeight.w700,
              color: patchPumpHomeTextMain,
            ),
          ),
          SizedBox(width: 4.w),
          Text(
            unit,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_13,
              fontWeight: FontWeight.w500,
              color: patchPumpHomeTextSub,
            ),
          ),
          const Spacer(),
          _roundStepButton(label: '－', onTap: onMinus),
          SizedBox(width: 14.w),
          _roundStepButton(label: '＋', onTap: onPlus),
        ],
      ),
    );
  }

  Widget _roundStepButton({
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32.w,
        height: 32.w,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: patchPumpHomePrimaryLight2, width: 1.5),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 18.w,
            fontWeight: FontWeight.w700,
            height: 1,
            color: patchPumpHomePrimary,
          ),
        ),
      ),
    );
  }

  Widget _switchRow({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
    required bool showDivider,
  }) {
    return Column(
      children: [
        InkWell(
          onTap: () => onChanged(!value),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.w),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 14.5,
                      color: patchPumpHomeTextMain,
                    ),
                  ),
                ),
                _ProtoSwitch(value: value, onChanged: onChanged),
              ],
            ),
          ),
        ),
        if (showDivider) Container(height: 1, color: patchPumpHomeBorder),
      ],
    );
  }
}

class _ProtoSwitch extends StatelessWidget {
  const _ProtoSwitch({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 44.w,
        height: 26.w,
        padding: EdgeInsets.all(2.w),
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          color: value ? patchPumpHomePrimary : patchPumpHomeBorder,
          borderRadius: BorderRadius.circular(14.w),
        ),
        child: Container(
          width: 22.w,
          height: 22.w,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 3,
                offset: const Offset(0, 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
