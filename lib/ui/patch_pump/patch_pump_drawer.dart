import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_proto_icons.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 对照原型 `.app-drawer-panel` 的 78% / 300px，略放宽以单行容纳固件版本。
const double kPatchPumpDrawerWidthFactor = 0.82;
const double kPatchPumpDrawerMaxWidth = 320;

const Duration kPatchPumpDrawerDuration = Duration(milliseconds: 280);
const Curve _kDrawerOpenCurve = Curves.easeOutCubic;
const Curve _kDrawerCloseCurve = Curves.easeInCubic;

Future<void> showPatchPumpAppDrawer({
  required BuildContext context,
  required PatchPumpSnapshot snapshot,
  required VoidCallback onNewWear,
  required VoidCallback onEndWear,
  required VoidCallback onSafety,
  VoidCallback? onSafetyCode,
  VoidCallback? onFirmware,
}) {
  return showGeneralDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: '关闭菜单',
    barrierColor: Colors.transparent,
    transitionDuration: kPatchPumpDrawerDuration,
    transitionBuilder: (context, animation, secondaryAnimation, child) => child,
    pageBuilder: (ctx, animation, secondaryAnimation) {
      void dismiss() {
        Navigator.of(ctx, rootNavigator: true).pop();
      }

      return PatchPumpAppDrawer(
        animation: animation,
        snapshot: snapshot,
        onDismiss: dismiss,
        onNewWear: () {
          dismiss();
          onNewWear();
        },
        onEndWear: () {
          dismiss();
          onEndWear();
        },
        onSafety: () {
          dismiss();
          onSafety();
        },
        onSafetyCode: onSafetyCode == null
            ? null
            : () {
                dismiss();
                onSafetyCode();
              },
        onFirmware: onFirmware == null
            ? null
            : () {
                dismiss();
                onFirmware();
              },
      );
    },
  );
}

/// 数据页左侧抽屉，对照原型 `app-drawer`。全屏覆盖底栏。
class PatchPumpAppDrawer extends StatefulWidget {
  const PatchPumpAppDrawer({
    super.key,
    required this.snapshot,
    required this.onDismiss,
    required this.onNewWear,
    required this.onEndWear,
    required this.onSafety,
    this.onSafetyCode,
    this.onFirmware,
    this.animation = const AlwaysStoppedAnimation<double>(1),
  });

  final PatchPumpSnapshot snapshot;
  final VoidCallback onDismiss;
  final VoidCallback onNewWear;
  final VoidCallback onEndWear;
  final VoidCallback onSafety;
  final VoidCallback? onSafetyCode;
  final VoidCallback? onFirmware;
  final Animation<double> animation;

  @override
  State<PatchPumpAppDrawer> createState() => _PatchPumpAppDrawerState();
}

class _PatchPumpAppDrawerState extends State<PatchPumpAppDrawer> {
  late CurvedAnimation _panelMotion;
  late CurvedAnimation _maskMotion;

  @override
  void initState() {
    super.initState();
    _bindMotion(widget.animation);
  }

  @override
  void didUpdateWidget(PatchPumpAppDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      _disposeMotion();
      _bindMotion(widget.animation);
    }
  }

  void _bindMotion(Animation<double> parent) {
    _panelMotion = CurvedAnimation(
      parent: parent,
      curve: _kDrawerOpenCurve,
      reverseCurve: _kDrawerCloseCurve,
    );
    _maskMotion = CurvedAnimation(
      parent: parent,
      curve: const Interval(0, 0.7, curve: Curves.easeOut),
      reverseCurve: const Interval(0, 1, curve: Curves.easeIn),
    );
  }

  void _disposeMotion() {
    _panelMotion.dispose();
    _maskMotion.dispose();
  }

  @override
  void dispose() {
    _disposeMotion();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = widget.snapshot;
    final bound = snapshot.isBound;
    final connected = patchPumpShowsDrawerDeviceExtras(snapshot);
    final newWearOn = patchPumpDrawerNewWearEnabled(snapshot);
    final endWearOn = patchPumpDrawerEndWearEnabled(snapshot);
    final status = patchPumpDrawerStatusText(snapshot);
    final tone = patchPumpDrawerStatusTone(snapshot);
    final firmware = snapshot.firmwareVersion;
    return Material(
      color: Colors.transparent,
      child: SizedBox.expand(
        child: Stack(
          children: [
            Positioned.fill(
              child: FadeTransition(
                opacity: _maskMotion,
                child: GestureDetector(
                  onTap: widget.onDismiss,
                  behavior: HitTestBehavior.opaque,
                  child: const ColoredBox(color: Color(0x660A0F1E)),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: kPatchPumpDrawerWidthFactor,
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: kPatchPumpDrawerMaxWidth.w,
                  ),
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(-1, 0),
                      end: Offset.zero,
                    ).animate(_panelMotion),
                    child: DecoratedBox(
                      key: const ValueKey('patch-pump-drawer-panel'),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0x1F141E3C),
                            blurRadius: 28.w,
                            offset: Offset(8.w, 0),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.white,
                        child: SafeArea(
                          right: false,
                          child: SingleChildScrollView(
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                20.w,
                                8.w,
                                20.w,
                                24.w,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _DrawerPumpInfo(
                                    bound: bound,
                                    connected: connected,
                                    sn: snapshot.sn,
                                    status: status,
                                    tone: tone,
                                    firmware: firmware,
                                    onSafetyCode: widget.onSafetyCode,
                                    onFirmware: widget.onFirmware,
                                  ),
                                  _DrawerItem(
                                    label: '新佩戴',
                                    enabled: newWearOn,
                                    onTap: newWearOn ? widget.onNewWear : null,
                                  ),
                                  _DrawerItem(
                                    label: '结束佩戴',
                                    enabled: endWearOn,
                                    danger: endWearOn,
                                    showChevron: true,
                                    onTap: endWearOn ? widget.onEndWear : null,
                                  ),
                                  _DrawerItem(
                                    label: '参数设置',
                                    enabled: true,
                                    showChevron: true,
                                    onTap: widget.onSafety,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerPumpInfo extends StatelessWidget {
  const _DrawerPumpInfo({
    required this.bound,
    required this.connected,
    required this.sn,
    required this.status,
    required this.tone,
    required this.firmware,
    this.onSafetyCode,
    this.onFirmware,
  });

  final bool bound;
  final bool connected;
  final String sn;
  final String status;
  final PatchPumpDrawerStatusTone tone;
  final String? firmware;
  final VoidCallback? onSafetyCode;
  final VoidCallback? onFirmware;

  @override
  Widget build(BuildContext context) {
    final statusColor = switch (tone) {
      PatchPumpDrawerStatusTone.run => patchPumpHomeGreen,
      PatchPumpDrawerStatusTone.pause => patchPumpHomeOrange,
      PatchPumpDrawerStatusTone.stop => patchPumpHomeRed,
      PatchPumpDrawerStatusTone.idle => patchPumpHomeTextSub,
    };
    final statusBg = switch (tone) {
      PatchPumpDrawerStatusTone.run => patchPumpHomeGreenLight,
      PatchPumpDrawerStatusTone.pause => patchPumpHomeOrangeLight,
      PatchPumpDrawerStatusTone.stop => patchPumpHomeRedLight,
      PatchPumpDrawerStatusTone.idle => Colors.white,
    };
    return Container(
      margin: EdgeInsets.only(bottom: 12.w),
      padding: EdgeInsets.fromLTRB(18.w, 18.w, 18.w, 20.w),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFEEF4FF), Color(0xFFF5F6FA)],
        ),
        border: Border.all(color: patchPumpHomePrimaryLight2),
        borderRadius: BorderRadius.circular(16.w),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 48.w,
                height: 48.w,
                decoration: BoxDecoration(
                  color:
                      connected ? patchPumpHomePrimary : patchPumpHomeTextWeak,
                  borderRadius: BorderRadius.circular(14.w),
                  boxShadow: connected
                      ? [
                          BoxShadow(
                            color: patchPumpHomePrimary.withValues(alpha: 0.25),
                            blurRadius: 10.w,
                            offset: Offset(0, 4.w),
                          ),
                        ]
                      : const [],
                ),
                alignment: Alignment.center,
                child: PatchPumpDrawerDeviceIcon(
                  color: Colors.white,
                  size: 22.w,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bound ? 'HesiPod 100' : '暂无设备',
                      style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_16,
                        fontWeight: FontWeight.w700,
                        color: patchPumpHomeTextMain,
                        height: 1.3,
                      ),
                    ),
                    SizedBox(height: 5.w),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            bound ? (sn.isEmpty ? '--' : sn) : '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: CommonTextStyles.TEXT_SIZE_12,
                              fontWeight: FontWeight.w500,
                              color: patchPumpHomeTextSub,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8.w,
                            vertical: 3.w,
                          ),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(
                              fontSize: 11.w,
                              fontWeight: FontWeight.w600,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (connected) ...[
            _DrawerInfoLink(
              icon: PatchPumpDrawerLockIcon(
                color: patchPumpHomeTextSub,
                size: 14.w,
              ),
              label: '安全码',
              trailing: Text(
                '>',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_15,
                  height: 1,
                  color: patchPumpHomeTextSub,
                ),
              ),
              showTopDivider: true,
              onTap: onSafetyCode,
            ),
            _DrawerInfoLink(
              icon: PatchPumpDrawerChipIcon(
                color: patchPumpHomeTextSub,
                size: 14.w,
              ),
              label: '泵固件版本',
              trailing: Text(
                patchPumpDrawerFirmwareText(firmware),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_13,
                  fontWeight: FontWeight.w400,
                  color: patchPumpHomeTextSub,
                ),
              ),
              compact: true,
              onTap: onFirmware,
            ),
          ],
        ],
      ),
    );
  }
}

class _DrawerInfoLink extends StatelessWidget {
  const _DrawerInfoLink({
    required this.icon,
    required this.label,
    required this.trailing,
    this.showTopDivider = false,
    this.compact = false,
    this.onTap,
  });

  final Widget icon;
  final String label;
  final Widget trailing;
  final bool showTopDivider;
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: showTopDivider ? 14.w : 10.w),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: showTopDivider
              ? Border(
                  top: BorderSide(color: patchPumpHomePrimaryLight2, width: 1.w),
                )
              : null,
        ),
        child: Padding(
          padding: EdgeInsets.only(top: showTopDivider ? 12.w : 4.w),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(8.w),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: compact ? 0 : 28.w),
              child: Row(
                children: [
                  icon,
                  SizedBox(width: 6.w),
                  Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_13,
                      color: patchPumpHomeTextSub,
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: trailing,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.label,
    required this.enabled,
    this.danger = false,
    this.showChevron = false,
    this.onTap,
  });

  final String label;
  final bool enabled;
  final bool danger;
  final bool showChevron;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = !enabled
        ? patchPumpHomeTextWeak
        : danger
            ? patchPumpHomeRed
            : patchPumpHomeTextMain;
    return InkWell(
      onTap: enabled ? onTap : null,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 14.w),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: patchPumpHomeBorder),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_15,
                  height: 1.4,
                  color: color,
                ),
              ),
            ),
            if (showChevron)
              Text(
                '>',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_15,
                  color: color,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
