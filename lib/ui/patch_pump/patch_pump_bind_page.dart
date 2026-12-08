import 'dart:async';

import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_sn.dart';
import 'package:ecare_health_flutter/pump/patch/presentation/patch_pump_view_model.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:ecare_health_flutter/utils/ble_permission_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 按包装盒 SN 扫描附近贴敷泵并鉴权绑定。
class PatchPumpBindPage extends StatefulWidget {
  const PatchPumpBindPage({
    super.key,
    required this.viewModel,
    required this.targetSn,
  });

  final PatchPumpViewModel viewModel;
  final String targetSn;

  @override
  State<PatchPumpBindPage> createState() => _PatchPumpBindPageState();
}

class _PatchPumpBindPageState extends State<PatchPumpBindPage> {
  int _step = 1;
  bool _busy = false;
  String _statusText = '正在查找附近设备，请稍候…';

  PatchPumpSnapshot get snapshot => widget.viewModel.state.snapshot;

  String get _targetSn => PatchPumpSn.normalize(widget.targetSn) ?? widget.targetSn.trim();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_startLookup());
    });
  }

  Future<void> _startLookup() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _step = 1;
      _statusText = '正在连接 SN: $_targetSn，请稍候…';
    });
    final ready = await BluetoothPermissionManager().ensureReadyForBleBind(
      context: context,
    );
    if (!mounted) return;
    if (!ready) {
      setState(() => _busy = false);
      return;
    }
    final result = await widget.viewModel.scanAndConnect(sn: _targetSn);
    if (!mounted) return;
    if (!result.isSuccess) {
      setState(() => _busy = false);
      showPatchPumpResult(context, result);
      return;
    }
    setState(() {
      _busy = false;
      _step = 2;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.viewModel,
      builder: (context, _) => PatchPumpScaffold(
        title: _step == 2 ? '绑定成功' : '设备绑定',
        body: SingleChildScrollView(
          padding: EdgeInsets.all(16.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _BindStepper(current: _step == 2 ? 2 : 1),
              SizedBox(height: 22.w),
              if (_step == 2) _buildSuccess() else _buildConnecting(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConnecting() {
    return Column(
      children: [
        PatchPumpProgressView(
          icon: Icons.lock_outline,
          title: '正在连接 SN: $_targetSn',
          subtitle: _statusText,
        ),
        if (!_busy) ...[
          SizedBox(height: 24.w),
          PatchPumpMainButton(label: '重新查找', onPressed: _startLookup),
        ],
      ],
    );
  }

  Widget _buildSuccess() {
    final filled = snapshot.filled == true;
    return Column(children: [
      Icon(Icons.check_circle_outline, size: 58.w, color: COLOR_00AE67),
      SizedBox(height: 16.w),
      Text(
        '绑定成功',
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_18,
          fontWeight: FontWeight.w500,
        ),
      ),
      SizedBox(height: 6.w),
      Text(
        '已与设备建立安全连接',
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_14,
          color: COLOR_666666,
        ),
      ),
      SizedBox(height: 16.w),
      PatchPumpCard(
        child: Column(children: [
          PatchPumpInfoRow(
            label: 'SN号',
            value: snapshot.sn.isEmpty ? _targetSn : snapshot.sn,
          ),
          PatchPumpInfoRow(
            label: '灌药状态',
            value: filled ? '已灌药' : '未灌药',
          ),
          if (filled)
            PatchPumpInfoRow(
              label: '灌药剂量',
              value: '${formatPatchPumpReservoirAmount(
                unknown: snapshot.reservoirUnknown,
                amountX100: snapshot.reservoirX100,
              )} U',
            ),
          PatchPumpInfoRow(
            label: '当前状态',
            value: patchPumpStageText(snapshot.lifecycleStage),
          ),
        ]),
      ),
      SizedBox(height: 24.w),
      PatchPumpMainButton(
        label: '下一步',
        onPressed: () => Navigator.of(context).pop(true),
      ),
    ]);
  }
}

class _BindStepper extends StatelessWidget {
  const _BindStepper({required this.current});

  final int current;

  @override
  Widget build(BuildContext context) {
    const labels = ['扫码', '绑定', '完成'];
    return Row(children: [
      for (var i = 0; i < labels.length; i++) ...[
        Expanded(
          child: Column(children: [
            Container(
              width: 25.w,
              height: 25.w,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: i <= current ? COLOR_PRIMARY : COLOR_EBEEF2,
                shape: BoxShape.circle,
              ),
              child: Text(
                '${i + 1}',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: i <= current ? Colors.white : COLOR_999999,
                ),
              ),
            ),
            SizedBox(height: 5.w),
            Text(
              labels[i],
              style: TextStyle(
                fontSize: 11.sp,
                color: i <= current ? COLOR_PRIMARY : COLOR_999999,
              ),
            ),
          ]),
        ),
        if (i != labels.length - 1)
          Expanded(
            child: Container(
              height: 2.w,
              color: i < current ? COLOR_PRIMARY : COLOR_EBEEF2,
            ),
          ),
      ],
    ]);
  }
}
