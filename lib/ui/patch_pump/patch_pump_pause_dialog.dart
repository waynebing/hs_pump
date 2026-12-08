import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/pump/patch/presentation/patch_pump_view_model.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

const String patchPumpPauseDialogDescription =
    '暂停后泵将停止所有基础率与大剂量输注。请选择暂停时长。';

const String patchPumpResumeConfirmDescription =
    '恢复后泵将按标准基础率继续输注。是否确认恢复？';

String formatPatchPumpPauseHours(double hours) {
  final minutes = (hours * 60).round();
  if (minutes <= 0) return '';
  if (minutes % 60 == 0) return '${minutes ~/ 60}小时';
  if (minutes > 60) {
    return '${minutes ~/ 60}小时${minutes % 60}分钟';
  }
  return '$minutes分钟';
}

Future<int?> showPatchPumpPauseDurationDialog(BuildContext context) async {
  var hours = 1.0;
  final confirmed = await Get.dialog<bool>(
    StatefulBuilder(
      builder: (context, setState) {
        return PatchPumpCenterDialog(
          title: '暂停胰岛素输注',
          message: patchPumpPauseDialogDescription,
          cancelLabel: '取消',
          confirmLabel: '确认暂停',
          warnConfirm: true,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '暂停时长 (小时)',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_13,
                  color: patchPumpHomeTextSub,
                ),
              ),
              SizedBox(height: 8.w),
              Row(
                children: [
                  PatchPumpCircleStepButton(
                    label: '－',
                    enabled: hours > 0.5,
                    onStep: () {
                      setState(() {
                        hours = ((hours - 0.5) * 10).round() / 10;
                        hours = hours.clamp(0.5, 2.0);
                      });
                      return hours > 0.5;
                    },
                  ),
                  Expanded(
                    child: Text(
                      hours.toStringAsFixed(1),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 26.w,
                        fontWeight: FontWeight.w700,
                        color: patchPumpHomeTextMain,
                        height: 40 / 26,
                      ),
                    ),
                  ),
                  PatchPumpCircleStepButton(
                    label: '＋',
                    enabled: hours < 2.0,
                    onStep: () {
                      setState(() {
                        hours = ((hours + 0.5) * 10).round() / 10;
                        hours = hours.clamp(0.5, 2.0);
                      });
                      return hours < 2.0;
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    ),
    barrierDismissible: false,
  );
  if (confirmed != true) return null;
  return (hours * 60).round();
}

Future<void> runPatchPumpPauseFlow({
  required BuildContext context,
  required PatchPumpViewModel viewModel,
}) async {
  final minutes = await showPatchPumpPauseDurationDialog(context);
  if (minutes == null || !context.mounted) return;
  final result = await viewModel.pauseInfusion(durationMinutes: minutes);
  if (!context.mounted) return;
  if (!result.isSuccess) {
    showPatchPumpResult(context, result);
    return;
  }
  await Get.dialog<bool>(
    PatchPumpCenterDialog(
      title: '已暂停输注',
      message:
          '泵已暂停 ${formatPatchPumpPauseHours(minutes / 60)}，也可提前手动恢复。请及时监测血糖。',
      confirmLabel: '我知道了',
    ),
    barrierDismissible: false,
  );
}

Future<void> runPatchPumpResumeFlow({
  required BuildContext context,
  required PatchPumpViewModel viewModel,
}) async {
  final confirmed = await confirmPatchPumpPrototypeAction(
    title: '确认恢复输注',
    message: patchPumpResumeConfirmDescription,
    confirmLabel: '确认恢复',
  );
  if (!confirmed || !context.mounted) return;
  final result = await viewModel.resumeInfusion();
  if (!context.mounted) return;
  if (!result.isSuccess) {
    showPatchPumpResult(context, result);
  }
}
