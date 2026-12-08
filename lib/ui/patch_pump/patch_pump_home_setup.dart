import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_home_action.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 首页 01/02 佩戴准备：灌药清单或准备植入引导。
class PatchPumpHomeSetupCard extends StatelessWidget {
  const PatchPumpHomeSetupCard({
    super.key,
    required this.snapshot,
    required this.showingInsertPrep,
    required this.busy,
    required this.onBind,
    required this.onNext,
    required this.onCancel,
    required this.onStartInsert,
    this.insertSucceeded = false,
    this.onMarkFilled,
  });

  final PatchPumpSnapshot snapshot;
  final bool showingInsertPrep;
  final bool busy;
  final bool insertSucceeded;
  final VoidCallback onBind;
  final VoidCallback onNext;
  final VoidCallback onCancel;
  final VoidCallback onStartInsert;

  /// 临时测试入口：01 状态 0x05 暂无 filled 时，把状态机改成已灌药并走正式充盈。
  /// 正式流程仍以设备上报灌药为准，后续应删除。
  final VoidCallback? onMarkFilled;

  bool get _bound => snapshot.isBound;
  bool get _fillDone => patchPumpHomeSetupFillDone(snapshot);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(top: 10.w, bottom: 14.w),
      padding: EdgeInsets.fromLTRB(18.w, 16.w, 18.w, 14.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.w),
        boxShadow: patchPumpHomeCardShadows(),
      ),
      child: showingInsertPrep ? _buildInsertPrep() : _buildFillPage(),
    );
  }

  Widget _buildFillPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SetupStep(
          number: 1,
          title: '绑定设备',
          status: _bound ? '已完成' : '未完成',
          state: _bound ? _SetupStepState.done : _SetupStepState.current,
          showLine: true,
          action: _bound
              ? null
              : _SetupActionButton(label: '去绑定', onPressed: onBind),
        ),
        _SetupStep(
          number: 2,
          title: '抽取注入胰岛素',
          status: _fillDone ? '已完成（ > 100U）' : '未注入',
          state: !_bound
              ? _SetupStepState.wait
              : (_fillDone ? _SetupStepState.done : _SetupStepState.current),
          showLine: false,
          titleAction: (_bound && !_fillDone && onMarkFilled != null)
              ? _DebugFillButton(onPressed: onMarkFilled!)
              : null,
          extra: Padding(
            padding: EdgeInsets.only(top: 8.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '请使用U-100胰岛素，仔细阅读说明书完成灌注。',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_13,
                    height: 1.5,
                    color: patchPumpHomeTextSub,
                  ),
                ),
                SizedBox(height: 8.w),
                const Center(
                  child: Image(
                    image: AssetImage(ImageConfig.patchPumpFillGuide),
                    width: 160,
                    fit: BoxFit.contain,
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: 8.w),
        _SetupActionButton(
          label: '下一步',
          onPressed: (_fillDone && !busy) ? onNext : null,
          fullWidth: true,
        ),
      ],
    );
  }

  Widget _buildInsertPrep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _InsertGuideStep(number: 3, text: '清洁准备贴敷泵的部位。'),
        const _InsertGuideStep(
          number: 4,
          text: '取下护盖并检查套管。撕下背纸。',
        ),
        Padding(
          padding: EdgeInsets.only(bottom: 16.w),
          child: SizedBox(
            height: 112.w,
            width: double.infinity,
            child: Image.asset(
              ImageConfig.patchPumpInsertWearPeel,
              fit: BoxFit.contain,
            ),
          ),
        ),
        _InsertGuideStep(
          number: 5,
          text: '检查泵并贴敷到已清洁部位。',
          extra: Padding(
            padding: EdgeInsets.only(top: 8.w, bottom: 4.w),
            child: Image.asset(
              ImageConfig.patchPumpInsertSites,
              width: double.infinity,
              height: 132.w,
              fit: BoxFit.contain,
            ),
          ),
        ),
        const _InsertGuideStep(
          number: 6,
          text: '点击开始植入插入导针。',
          emphasize: '开始植入',
          last: true,
        ),
        if (insertSucceeded)
          Container(
            margin: EdgeInsets.only(top: 8.w),
            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 12.w),
            decoration: BoxDecoration(
              color: patchPumpHomePrimaryLight,
              border: Border.all(color: patchPumpHomePrimary, width: 1.5.w),
              borderRadius: BorderRadius.circular(8.w),
            ),
            alignment: Alignment.center,
            child: Text(
              '植入成功',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_15,
                fontWeight: FontWeight.w700,
                color: patchPumpHomeGreen,
              ),
            ),
          )
        else ...[
          SizedBox(height: 4.w),
          Row(
            children: [
              Expanded(
                child: _SetupOutlineButton(label: '取消', onPressed: onCancel),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: _SetupActionButton(
                  label: '开始植入',
                  onPressed: busy ? null : onStartInsert,
                  fullWidth: true,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

enum _SetupStepState { done, current, wait }

class _SetupStep extends StatelessWidget {
  const _SetupStep({
    required this.number,
    required this.title,
    required this.status,
    required this.state,
    required this.showLine,
    this.action,
    this.titleAction,
    this.extra,
  });

  final int number;
  final String title;
  final String status;
  final _SetupStepState state;
  final bool showLine;
  final Widget? action;
  final Widget? titleAction;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final done = state == _SetupStepState.done;
    final current = state == _SetupStepState.current;
    final nameColor = done
        ? patchPumpHomeTextMain
        : current
            ? patchPumpHomePrimary
            : patchPumpHomeTextWeak;
    final statusColor = done
        ? patchPumpHomeGreen
        : current
            ? patchPumpHomePrimary
            : patchPumpHomeTextWeak;
    return ConstrainedBox(
      // 原型 .home-setup-item 的最小高度：完成绑定、按钮隐藏后也不收缩。
      constraints: BoxConstraints(minHeight: 108.w),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 22.w,
              child: Column(
                children: [
                  Container(
                    width: 22.w,
                    height: 22.w,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: done
                          ? patchPumpHomeGreen
                          : current
                              ? patchPumpHomePrimary
                              : Colors.white,
                      shape: BoxShape.circle,
                      border: done || current
                          ? null
                          : Border.all(
                              color: const Color(0xFFD9DEE8),
                              width: 1.5.w,
                            ),
                      boxShadow: current
                          ? [
                              BoxShadow(
                                color: patchPumpHomePrimaryLight,
                                blurRadius: 0,
                                spreadRadius: 4.w,
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      done ? '✓' : '$number',
                      style: TextStyle(
                        fontSize: 12.w,
                        fontWeight: FontWeight.w700,
                        color: done || current
                            ? Colors.white
                            : patchPumpHomeTextWeak,
                        height: 1,
                      ),
                    ),
                  ),
                  if (showLine)
                    Expanded(
                      child: Container(
                        width: 2.w,
                        constraints: BoxConstraints(minHeight: 36.w),
                        margin: EdgeInsets.symmetric(vertical: 6.w),
                        color:
                            done ? patchPumpHomeGreen : const Color(0xFFE6EAF2),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(width: 14.w),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: showLine ? 32.w : 4.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: CommonTextStyles.TEXT_SIZE_15,
                              fontWeight: FontWeight.w600,
                              color: nameColor,
                            ),
                          ),
                        ),
                        if (titleAction != null) ...[
                          SizedBox(width: 8.w),
                          titleAction!,
                        ],
                        const Spacer(),
                        SizedBox(width: 8.w),
                        Text(
                          status,
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_12,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                    if (action != null) ...[
                      SizedBox(height: 14.w),
                      action!,
                    ],
                    if (extra != null) extra!,
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InsertGuideStep extends StatelessWidget {
  const _InsertGuideStep({
    required this.number,
    required this.text,
    this.extra,
    this.emphasize,
    this.last = false,
  });

  final int number;
  final String text;
  final Widget? extra;
  final String? emphasize;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 22.w,
            child: Column(
              children: [
                Container(
                  width: 22.w,
                  height: 22.w,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: patchPumpHomePrimary,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$number',
                    style: TextStyle(
                      fontSize: 12.w,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      height: 1,
                    ),
                  ),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 1.5.w,
                      margin: EdgeInsets.only(top: 6.w),
                      color: const Color(0xFFE0E4EC),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 8.w : 22.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _emphasizedText(text, emphasize),
                  if (extra != null) extra!,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emphasizedText(String text, String? emphasize) {
    final style = TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_13,
      height: 1.55,
      color: patchPumpHomeTextMain,
    );
    if (emphasize == null || !text.contains(emphasize)) {
      return Text(text, style: style);
    }
    final index = text.indexOf(emphasize);
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: text.substring(0, index)),
          TextSpan(
            text: emphasize,
            style: style.copyWith(fontWeight: FontWeight.w700),
          ),
          TextSpan(text: text.substring(index + emphasize.length)),
        ],
      ),
    );
  }
}

class _DebugFillButton extends StatelessWidget {
  const _DebugFillButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 24.w,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: patchPumpHomePrimary,
          foregroundColor: Colors.white,
          padding: EdgeInsets.symmetric(horizontal: 10.w),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.w),
          ),
        ),
        child: Text(
          '已灌药',
          style: TextStyle(
            fontSize: 11.w,
            fontWeight: FontWeight.w600,
            height: 1,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _SetupActionButton extends StatelessWidget {
  const _SetupActionButton({
    required this.label,
    this.onPressed,
    this.fullWidth = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final button = SizedBox(
      height: fullWidth ? 44.w : 36.w,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor:
              enabled ? patchPumpHomePrimary : const Color(0xFFC5C9D2),
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18.w),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_14,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
    if (fullWidth) return button;
    return Align(
      child: FractionallySizedBox(
        widthFactor: 0.72,
        child: button,
      ),
    );
  }
}

class _SetupOutlineButton extends StatelessWidget {
  const _SetupOutlineButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44.w,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: patchPumpHomeTextSub,
          backgroundColor: Colors.white,
          side: BorderSide(color: patchPumpHomeBorder, width: 1.5.w),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22.w),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            fontWeight: FontWeight.w600,
            color: patchPumpHomeTextSub,
          ),
        ),
      ),
    );
  }
}
