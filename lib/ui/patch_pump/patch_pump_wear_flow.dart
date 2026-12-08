import 'dart:async';

import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_bolus_preset_store.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/patch/presentation/patch_pump_view_model.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_bind_dialog.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_bolus_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/utils/ble_permission_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

class PatchPumpFillGuidePage extends StatelessWidget {
  const PatchPumpFillGuidePage({super.key});

  @override
  Widget build(BuildContext context) {
    return PatchPumpScaffold(
      title: '灌注胰岛素',
      pageBackgroundColor: Colors.white,
      body: Center(
          child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 28.w, vertical: 24.w),
              child: Column(
                children: [
                  const PatchPumpChecklist(items: [
                    '请使用U-100胰岛素灌注',
                    '请仔细阅读说明书完成灌注',
                  ]),
                  const PatchPumpFillGuideArt(),
                  SizedBox(height: 18.w),
                  PatchPumpMainButton(
                    label: '确认',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ))),
    );
  }
}

class PatchPumpFillConfirmPage extends StatefulWidget {
  const PatchPumpFillConfirmPage({super.key, required this.viewModel});

  final PatchPumpViewModel viewModel;

  @override
  State<PatchPumpFillConfirmPage> createState() =>
      _PatchPumpFillConfirmPageState();
}

class _PatchPumpFillConfirmPageState extends State<PatchPumpFillConfirmPage> {
  _FillConfirmStep _step = _FillConfirmStep.reading;
  String? _error;
  int? _amountX100;
  bool _amountUnknown = false;
  bool _confirming = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    setState(() {
      _step = _FillConfirmStep.reading;
      _error = null;
    });
    final result = await widget.viewModel.queryReservoir();
    if (!mounted) return;
    if (!result.isSuccess || result.data == null) {
      setState(() {
        _step = _FillConfirmStep.error;
        _error = result.message.isEmpty ? '读取灌注剂量失败' : result.message;
      });
      return;
    }
    setState(() {
      _amountX100 = result.data!.amountX100;
      _amountUnknown = result.data!.unknown;
      _step = _FillConfirmStep.confirm;
    });
  }

  Future<void> _confirm() async {
    setState(() => _confirming = true);
    final result = await widget.viewModel.confirmFillCompleted();
    if (!mounted) return;
    setState(() => _confirming = false);
    if (!result.isSuccess) {
      showPatchPumpResult(context, result);
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PatchPumpScaffold(
      title: '灌注药量',
      body: ListView(
        padding: EdgeInsets.fromLTRB(16.w, 24.w, 16.w, 24.w),
        children: [
          if (_step == _FillConfirmStep.reading)
            const PatchPumpProgressView(
              icon: Icons.water_drop_outlined,
              title: '正在读取灌注剂量',
              subtitle: '通过蓝牙从泵读取药罐内已灌注剂量',
            )
          else if (_step == _FillConfirmStep.error)
            PatchPumpPageMessage(
              icon: Icons.error_outline,
              title: '读取失败',
              message: _error ?? '读取灌注剂量失败',
              action: Padding(
                padding: EdgeInsets.only(top: 20.w),
                child: PatchPumpMainButton(
                  label: '重新读取',
                  onPressed: _read,
                ),
              ),
            )
          else ...[
            Icon(
              Icons.check_circle_outline,
              size: 58.w,
              color: COLOR_00AE67,
            ),
            SizedBox(height: 16.w),
            Text(
              '请确认灌注剂量',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_18,
                fontWeight: FontWeight.w600,
                color: COLOR_333333,
              ),
            ),
            SizedBox(height: 16.w),
            PatchPumpCard(
              child: Column(
                children: [
                  PatchPumpInfoRow(
                    label: '灌注药量',
                    value: '${formatPatchPumpReservoirAmount(
                      unknown: _amountUnknown,
                      amountX100: _amountX100,
                    )} U',
                  ),
                  const PatchPumpInfoRow(
                    label: '排气/充盈',
                    value: '待确认后开始',
                  ),
                ],
              ),
            ),
            SizedBox(height: 24.w),
            PatchPumpMainButton(
              label: '确认剂量，完成',
              busy: _confirming,
              busyLabel: '正在充盈排气…',
              onPressed: _confirming ? null : _confirm,
            ),
            SizedBox(height: 10.w),
            TextButton(
              style: PatchPumpButtonStyles.mainButtonNegativeStyle,
              onPressed: _confirming ? null : _read,
              child: Text(
                '重新读取',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_16,
                  color: COLOR_333333,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

enum _FillConfirmStep { reading, confirm, error }

class PatchPumpFillGuideArt extends StatelessWidget {
  const PatchPumpFillGuideArt({super.key});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      ImageConfig.patchPumpFillGuide,
      width: 260.w,
      fit: BoxFit.contain,
    );
  }
}

class PatchPumpPrimePage extends StatelessWidget {
  const PatchPumpPrimePage({super.key, required this.viewModel});

  final PatchPumpViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: viewModel,
      builder: (context, _) {
        final stage = viewModel.state.snapshot.lifecycleStage;
        return PatchPumpScaffold(
          title: '泵充盈排气',
          body: ListView(
            padding: EdgeInsets.all(16.w),
            children: [
              if (stage == PatchPumpLifecycleStage.primed)
                PatchPumpDoneView(
                  title: '充盈排气完成',
                  subtitle: '已确认药液到达针头处，可以进行植入。',
                  actionLabel: '完成',
                  onAction: () => Navigator.of(context).pop(true),
                )
              else if (stage == PatchPumpLifecycleStage.priming ||
                  viewModel.state.busyAction == 'startPrime')
                const PatchPumpProgressView(
                  icon: Icons.air,
                  title: '正在充盈排气',
                  subtitle: '请稍候，正在推注排空导管内空气…',
                )
              else
                _PrimeIntro(
                  busy: viewModel.state.isBusy,
                  onStart: () => _start(context),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _start(BuildContext context) async {
    final result = await viewModel.startPrime();
    if (!context.mounted || result.isSuccess) return;
    showPatchPumpResult(context, result);
  }
}

class _PrimeIntro extends StatelessWidget {
  const _PrimeIntro({required this.busy, required this.onStart});

  final bool busy;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Icon(Icons.air, size: 58.w, color: COLOR_PRIMARY),
      SizedBox(height: 16.w),
      Text(
        '开始充盈排气',
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_18,
          fontWeight: FontWeight.w500,
        ),
      ),
      SizedBox(height: 16.w),
      const PatchPumpChecklist(items: [
        '请确认药罐已正确安装，并已完成灌注确认',
        '点击下方按钮，APP 将下发指令控制泵自动完成充盈与排气',
        '完成后请检查导管接头处是否有药液渗出',
      ]),
      SizedBox(height: 24.w),
      PatchPumpMainButton(
        label: '开始充盈排气',
        busy: busy,
        onPressed: busy ? null : onStart,
      ),
    ]);
  }
}

class PatchPumpInsertPage extends StatelessWidget {
  const PatchPumpInsertPage({super.key, required this.viewModel});

  final PatchPumpViewModel viewModel;

  static const _siteTips = [
    '佩戴位置应有脂肪组织覆盖。',
    '佩戴位置应便于接触和观察。',
    '佩戴位置应与前一个位置至少相隔2.5厘米，以避免皮肤刺激。',
    '佩戴位置应与肚脐至少相隔5厘米。',
    '避免佩戴腰带、腰围或紧身衣物时可能摩擦或移动泵的位置。',
    '避免泵受到皮肤褶皱影响的位置。',
    '避免将泵放在痣、纹身或疤痕上，因为这可能降低胰岛素的吸收效果。',
    '避免皮肤有感染的区域',
  ];

  @override
  Widget build(BuildContext context) {
    return PatchPumpScaffold(
      title: '佩戴指引',
      pageBackgroundColor: Colors.white,
      body: ListView(
        padding: EdgeInsets.fromLTRB(16.w, 8.w, 16.w, 24.w),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 240.w),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 10.w),
                child: Image.asset(
                  ImageConfig.patchPumpInsertSites,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          PatchPumpCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '佩戴前请确认',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    fontWeight: FontWeight.w600,
                    color: COLOR_333333,
                  ),
                ),
                SizedBox(height: 10.w),
                for (final tip in _siteTips)
                  Padding(
                    padding: EdgeInsets.only(bottom: 8.w),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 5.w,
                          height: 5.w,
                          margin: EdgeInsets.only(top: 7.w, right: 8.w),
                          decoration: const BoxDecoration(
                            color: COLOR_PRIMARY,
                            shape: BoxShape.circle,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            tip,
                            style: TextStyle(
                              fontSize: 12.5.sp,
                              height: 1.45,
                              color: COLOR_666666,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> bindPatchPumpFromScan({
  required BuildContext context,
  required PatchPumpViewModel viewModel,
}) async {
  final ready = await BluetoothPermissionManager().ensureReadyForBleBind(
    context: context,
  );
  if (!ready || !context.mounted) return;

  final selection = await showPatchPumpBindDialog(
    context: context,
    viewModel: viewModel,
  );
  if (selection == null || selection.sn.isEmpty || !context.mounted) return;

  final adapterState = await FlutterBluePlus.adapterState.first;
  if (!context.mounted) return;
  if (adapterState != BluetoothAdapterState.on) {
    ToastUtil.showToast('请打开蓝牙');
    return;
  }

  final result = await showPatchPumpConnectingDialog(
    context: context,
    deviceSn: selection.sn,
    connect: () => viewModel.scanAndConnect(
      sn: selection.sn,
      mac: selection.mac,
    ),
  );
  if (context.mounted && result != null && !result.isSuccess) {
    showPatchPumpResult(context, result);
  }
}

Future<PatchPumpOperationResult<void>?> showPatchPumpConnectingDialog({
  required BuildContext context,
  required String deviceSn,
  required Future<PatchPumpOperationResult<void>> Function() connect,
}) {
  return showDialog<PatchPumpOperationResult<void>>(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0x730A0F1E),
    useRootNavigator: true,
    builder: (_) => PatchPumpConnectingDialog(
      deviceSn: deviceSn,
      connect: connect,
    ),
  );
}

class PatchPumpConnectingDialog extends StatefulWidget {
  const PatchPumpConnectingDialog({
    super.key,
    required this.deviceSn,
    required this.connect,
  });

  final String deviceSn;
  final Future<PatchPumpOperationResult<void>> Function() connect;

  @override
  State<PatchPumpConnectingDialog> createState() =>
      _PatchPumpConnectingDialogState();
}

class _PatchPumpConnectingDialogState extends State<PatchPumpConnectingDialog> {
  bool _success = false;
  bool _allowPop = false;

  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  Future<void> _run() async {
    final result = await widget.connect();
    if (!mounted) return;
    if (!result.isSuccess) {
      _close(result);
      return;
    }
    setState(() => _success = true);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    _close(result);
  }

  void _close(PatchPumpOperationResult<void> result) {
    if (!mounted || _allowPop) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      final navigator = route?.navigator;
      if (route != null && navigator != null && route.isActive) {
        // 这里只移除“连接成功”自己的路由。设备状态同步可能已经在
        // 上层展示“泵已停止”等二次确认弹窗，不能用 pop/popUntil
        // 把这些必须由用户确认的弹窗一起关闭。
        navigator.removeRoute(route, result);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _allowPop,
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: 311.w,
            margin: EdgeInsets.symmetric(horizontal: 30.w),
            padding: EdgeInsets.fromLTRB(22.w, 26.w, 22.w, 22.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20.w),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _success ? '连接成功' : '连接中',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    fontWeight: FontWeight.w700,
                    color: COLOR_333333,
                  ),
                ),
                SizedBox(height: 8.w),
                Text(
                  _success
                      ? '已连接到 SN: ${widget.deviceSn}'
                      : '正在连接 SN: ${widget.deviceSn}，请稍候',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_14,
                    height: 1.6,
                    color: COLOR_666666,
                  ),
                ),
                if (!_success) ...[
                  SizedBox(height: 16.w),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4.w),
                    child: LinearProgressIndicator(
                      minHeight: 8.w,
                      backgroundColor: COLOR_EBEEF2,
                      color: COLOR_PRIMARY,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<bool?> showPatchPumpFillConfirm() {
  return Get.dialog<bool>(
    const PatchPumpFillConfirmDialog(),
    barrierDismissible: false,
  );
}

class PatchPumpFillConfirmDialog extends StatefulWidget {
  const PatchPumpFillConfirmDialog({super.key});

  @override
  State<PatchPumpFillConfirmDialog> createState() =>
      _PatchPumpFillConfirmDialogState();
}

class _PatchPumpFillConfirmDialogState
    extends State<PatchPumpFillConfirmDialog> {
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: 311.w,
            margin: EdgeInsets.symmetric(horizontal: 30.w),
            padding: EdgeInsets.fromLTRB(22.w, 26.w, 22.w, 22.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20.w),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '确认灌药完成',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    fontWeight: FontWeight.w700,
                    color: patchPumpHomeTextMain,
                  ),
                ),
                SizedBox(height: 8.w),
                Text(
                  '请确认胰岛素已灌注完毕，点击确认后将无法再次灌药',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_14,
                    height: 1.6,
                    color: patchPumpHomeTextSub,
                  ),
                ),
                SizedBox(height: 20.w),
                Row(
                  children: [
                    Expanded(
                      child: _PatchPumpHomeDialogOutlineButton(
                        label: '取消',
                        onPressed: () => Get.back(),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: _PatchPumpHomeDialogPrimaryButton(
                        label: '确认',
                        onPressed: () => Get.back(result: true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PatchPumpHomeDialogPrimaryButton extends StatelessWidget {
  const _PatchPumpHomeDialogPrimaryButton({
    required this.label,
    this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor:
              enabled ? patchPumpHomePrimary : patchPumpHomeTextWeak,
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: patchPumpHomePrimary.withValues(alpha: 0.25),
          padding: EdgeInsets.symmetric(vertical: 14.w),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26.w),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _PatchPumpHomeDialogOutlineButton extends StatelessWidget {
  const _PatchPumpHomeDialogOutlineButton({
    required this.label,
    this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: patchPumpHomeTextSub,
          backgroundColor: Colors.white,
          side: BorderSide(color: patchPumpHomeBorder, width: 1.5.w),
          padding: EdgeInsets.symmetric(vertical: 14.w),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26.w),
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

Future<PatchPumpOperationResult<void>?> showPatchPumpInsertProgress({
  required Future<PatchPumpOperationResult<void>> Function() onInsert,
}) {
  return Get.dialog<PatchPumpOperationResult<void>>(
    PatchPumpInsertProgressDialog(onInsert: onInsert),
    barrierDismissible: false,
  );
}

class PatchPumpInsertProgressDialog extends StatefulWidget {
  const PatchPumpInsertProgressDialog({super.key, required this.onInsert});

  final Future<PatchPumpOperationResult<void>> Function() onInsert;

  @override
  State<PatchPumpInsertProgressDialog> createState() =>
      _PatchPumpInsertProgressDialogState();
}

class _PatchPumpInsertProgressDialogState
    extends State<PatchPumpInsertProgressDialog>
    with SingleTickerProviderStateMixin {
  double _progress = 0;
  bool _running = false;
  AnimationController? _controller;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _cancel() {
    if (_running) return;
    Get.back();
  }

  Future<void> _startInsert() async {
    if (_running) return;
    setState(() => _running = true);
    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _controller = controller;
    controller.addListener(() {
      if (mounted) setState(() => _progress = controller.value * 0.9);
    });
    unawaited(controller.forward());
    final result = await widget.onInsert();
    if (!mounted) return;
    setState(() => _progress = 1);
    await Future<void>.delayed(const Duration(milliseconds: 180));
    if (!mounted) return;
    Get.back(result: result);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_running,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: 311.w,
            margin: EdgeInsets.symmetric(horizontal: 30.w),
            padding: EdgeInsets.fromLTRB(22.w, 26.w, 22.w, 22.w),
            decoration: BoxDecoration(
              color: const Color(0xFFFCFEFE),
              borderRadius: BorderRadius.circular(20.w),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '开始植入',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_16,
                    fontWeight: FontWeight.w700,
                    color: patchPumpHomeTextMain,
                  ),
                ),
                if (!_running) ...[
                  SizedBox(height: 14.w),
                  Padding(
                    padding: EdgeInsets.only(left: 26.w),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '泵已正确佩戴，确认开始植入',
                        style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_13,
                          height: 1.55,
                          color: patchPumpHomeTextSub,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 16.w),
                  Row(
                    children: [
                      Expanded(
                        child: PatchPumpOutlineButton(
                          label: '取消',
                          onPressed: _cancel,
                        ),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: PatchPumpMainButton(
                          label: '开始植入',
                          onPressed: () => unawaited(_startInsert()),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  SizedBox(height: 16.w),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8.w),
                    child: LinearProgressIndicator(
                      value: _progress,
                      minHeight: 8.w,
                      backgroundColor: patchPumpHomePrimaryLight,
                      color: patchPumpHomePrimary,
                    ),
                  ),
                  SizedBox(height: 8.w),
                  Text(
                    '正在植入 ${(_progress * 100).round()}%',
                    textAlign: TextAlign.center,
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
      ),
    );
  }
}

Future<bool?> showPatchPumpCannulaCheck() {
  return Get.dialog<bool>(
    const PatchPumpCannulaCheckDialog(),
    barrierDismissible: false,
  );
}

class PatchPumpCannulaCheckDialog extends StatelessWidget {
  const PatchPumpCannulaCheckDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: 311.w,
            margin: EdgeInsets.symmetric(horizontal: 30.w),
            padding: EdgeInsets.fromLTRB(20.w, 22.w, 20.w, 12.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20.w),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '套管是否已正确植入?',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_18,
                    fontWeight: FontWeight.w700,
                    color: patchPumpHomeTextMain,
                  ),
                ),
                SizedBox(height: 8.w),
                Text(
                  '泵顶部出现粉色即表示套管已正确植入。',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_13,
                    height: 1.6,
                    color: patchPumpHomeTextSub,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 8.w),
                  child: SizedBox(
                    height: 140.w,
                    width: double.infinity,
                    child: Image.asset(
                      ImageConfig.patchPumpCannulaCheck,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Get.back(result: false),
                      child: Text(
                        '否',
                        style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_14,
                          fontWeight: FontWeight.w700,
                          color: patchPumpHomePrimary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Get.back(result: true),
                      child: Text(
                        '是',
                        style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_14,
                          fontWeight: FontWeight.w700,
                          color: patchPumpHomePrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PatchPumpWearConfirmPage extends StatelessWidget {
  const PatchPumpWearConfirmPage({
    super.key,
    required this.viewModel,
    this.includeBolusPreset = false,
  });

  final PatchPumpViewModel viewModel;
  final bool includeBolusPreset;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: viewModel,
      builder: (context, _) {
        final snapshot = viewModel.state.snapshot;
        final basal = snapshot.appliedBasalProfile;
        final busy = viewModel.state.isBusy;
        final implanted = snapshot.insertedAt != null ||
            snapshot.lifecycleStage == PatchPumpLifecycleStage.inserted ||
            snapshot.lifecycleStage == PatchPumpLifecycleStage.infusing ||
            snapshot.lifecycleStage == PatchPumpLifecycleStage.paused;
        return PatchPumpScaffold(
          title: '佩戴信息',
          bottomBar: Padding(
            padding: EdgeInsets.fromLTRB(20.w, 10.w, 20.w, 16.w),
            child: Row(children: [
              Expanded(
                  child: PatchPumpOutlineButton(
                label: '暂不输注',
                onPressed: busy ? null : () => popPatchPumpWearToHome(context),
              )),
              SizedBox(width: 12.w),
              Expanded(
                  child: PatchPumpMainButton(
                label: '启动输注',
                busy: busy,
                busyLabel: '启动中…',
                onPressed: () => _start(context),
              )),
            ]),
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(16.w, 4.w, 16.w, 24.w),
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(4.w, 4.w, 4.w, 12.w),
                child: Text('请核对本次佩戴流程中的配置信息。',
                    style:
                        TextStyle(fontSize: 13.w, color: patchPumpHomeTextSub)),
              ),
              _WearSummaryCard(title: '配置摘要', rows: [
                const PatchPumpInfoRow(label: '设备', value: 'HesiPod 100'),
                PatchPumpInfoRow(
                    label: 'SN号',
                    value: snapshot.sn.isEmpty ? '--' : snapshot.sn),
                PatchPumpInfoRow(
                    label: '灌药状态',
                    value: snapshot.filled == true ? '已灌药' : '未确认',
                    valueColor: snapshot.filled == true
                        ? patchPumpHomeGreen
                        : patchPumpHomeTextSub),
                PatchPumpInfoRow(
                    label: '灌药剂量',
                    value:
                        '${formatPatchPumpReservoirAmount(
                          unknown: snapshot.reservoirUnknown,
                          amountX100: snapshot.reservoirX100,
                        )} U'),
                PatchPumpInfoRow(
                    label: '是否已排气',
                    value: implanted ? '是' : '未确认',
                    valueColor:
                        implanted ? patchPumpHomeGreen : patchPumpHomeTextSub),
                PatchPumpInfoRow(
                    label: '植入状态',
                    value: implanted ? '已植入' : '未确认',
                    valueColor:
                        implanted ? patchPumpHomeGreen : patchPumpHomeTextSub),
              ]),
              SizedBox(height: 14.w),
              _WearSummaryCard(title: '基础率', rows: [
                PatchPumpInfoRow(
                    label: '基础率',
                    value:
                        basal == null ? '未下发' : '${basal.segments.length}段法'),
                PatchPumpInfoRow(
                    label: '基础率日总量',
                    value: basal == null
                        ? '--'
                        : '${basal.dailyUnits.toStringAsFixed(1)} U'),
                PatchPumpInfoRow(
                    label: '当前时段基础率',
                    value: basal == null
                        ? '--'
                        : '${currentPatchPumpRate(basal).toStringAsFixed(2)} U/h'),
              ]),
              if (includeBolusPreset) const _WearBolusPresetCard(),
            ],
          ),
        );
      },
    );
  }

  Future<void> _start(BuildContext context) async {
    final confirmed = await confirmPatchPumpAction(
      context,
      title: '确认启动输注',
      message: '启动后泵将按已下发的基础率开始输注。请确认佩戴位置正确、导管通畅。',
      confirmLabel: '启动输注',
    );
    if (!confirmed || !context.mounted) return;
    final result = await viewModel.startInfusion();
    if (!context.mounted) return;
    if (result.isSuccess) {
      showPatchPumpMessage(
        context,
        title: '已开始输注',
        message: '基础率已下发，贴敷泵已进入输注状态。',
        onClose: () => popPatchPumpWearToHome(context),
      );
    } else {
      showPatchPumpResult(context, result);
    }
  }
}

void popPatchPumpWearToHome(BuildContext context) {
  Navigator.of(context).popUntil((route) => route.isFirst);
}

class _WearSummaryCard extends StatelessWidget {
  const _WearSummaryCard({required this.title, required this.rows});
  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.w),
        boxShadow: patchPumpHomeCardShadows(),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: TextStyle(
                fontSize: 15.w,
                fontWeight: FontWeight.w600,
                color: patchPumpHomeTextMain)),
        SizedBox(height: 10.w),
        for (var i = 0; i < rows.length; i++) ...[
          rows[i],
          if (i < rows.length - 1)
            const Divider(height: 1, color: patchPumpHomeBorder),
        ],
      ]),
    );
  }
}

class _WearBolusPresetCard extends StatelessWidget {
  const _WearBolusPresetCard();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<PatchPumpBolusPreset>>(
      future: PatchPumpBolusPresetStore.loadMeals(),
      builder: (context, snapshot) {
        final meals = snapshot.data ?? const <PatchPumpBolusPreset>[];
        return PatchPumpCard(
          child: Column(
            children: [
              for (final meal in meals)
                PatchPumpInfoRow(
                  label: '${meal.name} · ${meal.type.label}',
                  value: '${meal.amount.toStringAsFixed(1)} U',
                ),
            ],
          ),
        );
      },
    );
  }
}

/// 对照原型 `basal-dispatch-done`：04 下发成功后可选预设大剂量。
class PatchPumpBasalDispatchDonePage extends StatelessWidget {
  const PatchPumpBasalDispatchDonePage({
    super.key,
    required this.viewModel,
  });

  final PatchPumpViewModel viewModel;

  Future<void> _openConfirm(
    BuildContext context, {
    required bool includeBolusPreset,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PatchPumpWearConfirmPage(
          viewModel: viewModel,
          includeBolusPreset: includeBolusPreset,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PatchPumpScaffold(
      title: '基础率下发成功',
      body: Center(
          child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: 28.w, vertical: 24.w),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 80.w,
            height: 80.w,
            decoration: const BoxDecoration(
                color: patchPumpHomeGreenLight, shape: BoxShape.circle),
            child: Icon(Icons.check, size: 30.w, color: patchPumpHomeGreen),
          ),
          SizedBox(height: 18.w),
          Text('基础率下发成功',
              style: TextStyle(
                  fontSize: 22.w,
                  fontWeight: FontWeight.w700,
                  color: patchPumpHomeTextMain)),
          SizedBox(height: 8.w),
          Text('泵已接收新的基础率。可继续预设大剂量，也可暂不预设稍后配置。',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13.w, height: 1.65, color: patchPumpHomeTextSub)),
          SizedBox(height: 24.w),
          Row(children: [
            Expanded(
                child: PatchPumpOutlineButton(
                    label: '暂不预设',
                    onPressed: () => unawaited(
                        _openConfirm(context, includeBolusPreset: false)))),
            SizedBox(width: 12.w),
            Expanded(
                child: PatchPumpMainButton(
                    label: '预设大剂量',
                    onPressed: () async {
                      final saved = await Navigator.of(context).push<bool>(
                          MaterialPageRoute(
                              builder: (_) => PatchPumpBolusPage(
                                  viewModel: viewModel, wearMode: true)));
                      if (!context.mounted || saved == null) return;
                      await _openConfirm(context, includeBolusPreset: saved);
                    })),
          ]),
        ]),
      )),
    );
  }
}

Future<void> runPatchPumpEndWearFlow({
  required BuildContext context,
  required PatchPumpViewModel viewModel,
  bool replaceCurrentRoute = false,
}) async {
  final confirmed = await confirmPatchPumpAction(
    context,
    title: '结束佩戴',
    message: '结束佩戴后，泵将立即停止全部输注，需重新绑定新泵才能继续使用。是否确认结束佩戴？',
    confirmLabel: '确认结束',
    danger: true,
  );
  if (!confirmed || !context.mounted) return;
  final stopResult = await viewModel.endWear();
  if (!context.mounted) return;
  if (!stopResult.isSuccess) {
    showPatchPumpResult(context, stopResult);
    return;
  }
  final unbindResult = await viewModel.unbind();
  if (!context.mounted) return;
  if (!unbindResult.isSuccess) {
    showPatchPumpResult(context, unbindResult);
    return;
  }
  final route = MaterialPageRoute<void>(
    builder: (_) => PatchPumpEndWearDonePage(viewModel: viewModel),
  );
  if (replaceCurrentRoute) {
    await Navigator.of(context).pushReplacement(route);
  } else {
    await Navigator.of(context).push(route);
  }
}

class PatchPumpEndWearDonePage extends StatelessWidget {
  const PatchPumpEndWearDonePage({super.key, required this.viewModel});

  final PatchPumpViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    return PatchPumpScaffold(
      title: '结束佩戴',
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(24.w, 40.w, 24.w, 16.w),
              child: Column(
                children: [
                  Container(
                    width: 110.w,
                    height: 110.w,
                    decoration: const BoxDecoration(
                      color: COLOR_PAGE_BACKGROUND,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.pause_circle_outline,
                      size: 42.w,
                      color: COLOR_666666,
                    ),
                  ),
                  SizedBox(height: 16.w),
                  Text(
                    '已结束佩戴',
                    style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_18,
                      fontWeight: FontWeight.w500,
                      color: Colors.black,
                    ),
                  ),
                  SizedBox(height: 8.w),
                  Text(
                    '泵已停止输注。如需继续使用，请绑定新设备。',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_14,
                      height: 1.55,
                      color: COLOR_666666,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, 10.w, 20.w, bottomSafe + 12.w),
            child: Column(
              children: [
                PatchPumpMainButton(
                  label: '绑定新设备',
                  onPressed: () async {
                    final navigator = Navigator.of(context);
                    navigator.pop();
                    await bindPatchPumpFromScan(
                      context: navigator.context,
                      viewModel: viewModel,
                    );
                  },
                ),
                SizedBox(height: 10.w),
                TextButton(
                  style: PatchPumpButtonStyles.mainButtonNegativeStyle,
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    '返回首页',
                    style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_16,
                      color: COLOR_333333,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
