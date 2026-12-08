import 'dart:async';

import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_sn.dart';
import 'package:ecare_health_flutter/ui/scan_bind_doctor/scan_bind_doctor_logic.dart';
import 'package:ecare_health_flutter/ui/scan_bind_doctor/scan_bind_doctor_page.dart';
import 'package:ecare_health_flutter/utils/app_system_ui.dart';
import 'package:ecare_health_flutter/utils/permission_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

/// 扫描包装盒二维码，将 SN 回填到绑定弹窗。
class PatchPumpScanPage extends StatefulWidget {
  const PatchPumpScanPage({super.key});

  @override
  State<PatchPumpScanPage> createState() => _PatchPumpScanPageState();
}

class _PatchPumpScanPageState extends State<PatchPumpScanPage> {
  bool _showScanner = false;
  bool _leaving = false;
  bool _handling = false;
  MobileScannerController? _scanner;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_requestCamera());
    });
  }

  @override
  void dispose() {
    unawaited(_scanner?.dispose());
    ScanLogic.restoreAppSystemUi();
    super.dispose();
  }

  Future<void> _requestCamera() async {
    final result = await PermissionUtils.requestPermissionsWithTip([
      Permission.camera,
    ]);
    if (!mounted || _leaving) return;
    if (result == PermissionRequestResult.cancelled) {
      _leave();
      return;
    }
    if (result != PermissionRequestResult.granted) {
      PermissionUtils.promptGoToSettingsFor(
        PermissionSettingsKind.camera,
        onCancel: _leave,
        onOpenSettings: _leave,
      );
      return;
    }
    _scanner = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      detectionTimeoutMs: 1500,
    );
    setState(() => _showScanner = true);
  }

  void _leave() {
    if (_leaving) return;
    _leaving = true;
    _showScanner = false;
    ScanLogic.restoreAppSystemUi();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_leaving || _handling || !_showScanner) return;
    final raw = capture.barcodes.first.rawValue ??
        capture.barcodes.first.displayValue;
    final sn = PatchPumpSn.parse(raw);
    if (sn == null) {
      ToastUtil.showToast('请扫描正确的贴敷泵二维码');
      return;
    }
    _handling = true;
    await HapticFeedback.selectionClick();
    await _finishWithSn(sn);
  }

  Future<void> _finishWithSn(String sn) async {
    if (_leaving) return;
    _handling = true;
    if (_showScanner) {
      setState(() => _showScanner = false);
    }
    ScanLogic.restoreAppSystemUi();
    if (!mounted) return;
    _leaving = true;
    Navigator.of(context).pop(sn);
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _leave();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0D0F14),
        body: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0xFF0D0F14)),
            if (_showScanner && _scanner != null)
              MobileScanner(
                controller: _scanner!,
                onDetect: _onDetect,
                errorBuilder: (context, exception) {
                  return const ColoredBox(color: Color(0xFF0D0F14));
                },
              ),
            ScanPageChrome(
              isHospitalLinkScan: true,
              headerTop: MediaQuery.of(context).padding.top,
              manualButtonBottom: MediaQuery.of(context).padding.bottom,
              title: '扫码连接',
              hint: '扫描胰岛素泵二维码',
              subHint: '请打开手机蓝牙及定位权限，并将泵放在手机附近',
              showManualButton: false,
              onBack: _leave,
            ),
          ],
        ),
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.darkContent,
      child: scaffold,
    );
  }
}
