import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/utils/app_system_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'scan_bind_doctor_logic.dart';
import 'scan_bind_doctor_state.dart';

//扫描二维码界面
class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<StatefulWidget> createState() {
    return ScanPageState();
  }
}

class ScanPageState extends State<ScanPage>
    with SingleTickerProviderStateMixin {
  final ScanLogic logic = Get.put(ScanLogic());
  final ScanState state = Get.find<ScanLogic>().state;

  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();

    // 医院扫码：edgeToEdge + 顶栏 Widget 铺灰，不设全局 statusBarColor，
    // 避免退出时全局灰样式残留/闪一下。
    if (logic.isHospitalLinkScan) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive);
    }

    _animationController = AnimationController(
      vsync: this,
      duration: Duration(seconds: 3),
    )..repeat(reverse: false);
    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.linear),
    );
  }

  @override
  void dispose() {
    // 兜底：系统返回等路径若未走 leave，仍恢复 UI Mode。
    ScanLogic.restoreAppSystemUi();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    logic.setContext(context);
    return GetBuilder<ScanLogic>(
      builder: (logic) {
        return _buildBody();
      },
    );
  }

  Widget _buildBody() {
    final scaffold = PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        logic.leaveAndBack(result: result ?? '');
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0D0F14),
        body: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0xFF0D0F14)),
            if (state.showScanner) _buildMobileScanner(),
            if (!state.isLeavingPage) _animateWidget(),
            // 离开时保留顶栏到路由销毁，避免先拆灰顶再 pop 造成状态栏区域闪黑。
            ScanPageChrome(
              isHospitalLinkScan: logic.isHospitalLinkScan,
              headerTop: _hospitalHeaderTop(),
              manualButtonBottom: _hospitalManualButtonBottom(),
              onBack: () => logic.leaveAndBack(),
              onManualAdd: logic.goManualHospitalLink,
            ),
          ],
        ),
      ),
    );

    if (!logic.isHospitalLinkScan) {
      return scaffold;
    }

    // 路由级样式：深色扫码页用浅色状态栏字；退出时靠 restoreAppSystemUi 恢复。
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.darkContent,
      child: scaffold,
    );
  }

  Widget _buildMobileScanner() {
    return MobileScanner(
      controller: MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        detectionTimeoutMs: 1500,
      ),
      onDetect: logic.parseBarcode,
      errorBuilder: (context, exception) {
        if (exception.errorCode == MobileScannerErrorCode.permissionDenied) {
          state.completer.complete(true);
        }
        return const ColoredBox(color: Color(0xFF0D0F14));
      },
    );
  }

  _animateWidget() {
    if (logic.isHospitalLinkScan) {
      return const SizedBox.shrink();
    }
    final size = MediaQuery.of(context).size;
    final targetHeight = size.height * logic.scanAreaHeightFraction;
    final verticalOffset = (size.height - targetHeight) / 2;
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        double scanLinePos =
            verticalOffset + _animation.value * (targetHeight - 4);
        return Positioned(
          left: 0,
          right: 0,
          top: scanLinePos,
          child: _scanLine(),
        );
      },
    );
  }

  Widget _scanLine() {
    return Container(
      height: 4,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.green.withValues(alpha: 0.0),
            Colors.greenAccent.withValues(alpha: 0.85),
            Colors.green.withValues(alpha: 0.0),
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
    );
  }

  double _hospitalHeaderTop() {
    return MediaQuery.of(context).padding.top;
  }

  double _hospitalManualButtonBottom() {
    return MediaQuery.of(context).padding.bottom;
  }
}

class ScanPageChrome extends StatelessWidget {
  const ScanPageChrome({
    super.key,
    required this.isHospitalLinkScan,
    required this.headerTop,
    required this.manualButtonBottom,
    required this.onBack,
    this.onManualAdd,
    this.title = '扫码加入',
    this.hint = '扫描医生二维码获取医生服务',
    this.subHint,
    this.manualLabel = '手动添加',
    this.showManualButton = true,
    this.manualButtonKey = const ValueKey<String>('hospital-manual-add-button'),
  });

  final bool isHospitalLinkScan;
  final double headerTop;
  final double manualButtonBottom;
  final VoidCallback onBack;
  final VoidCallback? onManualAdd;
  final String title;
  final String hint;
  final String? subHint;
  final String manualLabel;
  final bool showManualButton;
  final Key manualButtonKey;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (isHospitalLinkScan) ...[
          _buildHospitalTopBar(),
          _buildHospitalScanFrame(),
          _buildHospitalActions(),
        ] else
          _buildBackButton(),
      ],
    );
  }

  Widget _buildBackButton() {
    return Positioned(
      top: 0,
      left: 0,
      child: InkWell(
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        onTap: onBack,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 40.w, horizontal: 20.w),
          child: Image.asset(
            ImageConfig.imgExitScan,
            width: 24.w,
            height: 24.w,
          ),
        ),
      ),
    );
  }

  Widget _buildHospitalTopBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        height: headerTop + 68.w,
        padding: EdgeInsets.only(top: headerTop),
        color: COLOR_6B7280,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 12.w),
          child: SizedBox(
            height: 44.w,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    onPressed: onBack,
                    icon: Image.asset(
                      'images/camera_back.png',
                      width: 22.w,
                      height: 22.w,
                    ),
                  ),
                ),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_17,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHospitalScanFrame() {
    return Positioned(
      top: headerTop + 68.w,
      left: 0,
      right: 0,
      bottom: _hospitalActionsHeight,
      child: const HospitalScanFrame(),
    );
  }

  double get _hospitalActionsHeight =>
      (showManualButton ? 180.w : 128.w) +
      manualButtonBottom +
      (_hasSubHint ? 36.w : 0);

  bool get _hasSubHint => subHint != null && subHint!.isNotEmpty;

  Widget _buildHospitalActions() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        height: _hospitalActionsHeight,
        padding: EdgeInsets.only(top: _hasSubHint ? 36.w : 48.w, bottom: manualButtonBottom),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              COLOR_6B7280,
              Color(0xFF292D32),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          children: [
            Text(
              hint,
              style: TextStyle(
                color: Colors.white,
                fontSize: CommonTextStyles.TEXT_SIZE_16,
              ),
            ),
            if (subHint != null && subHint!.isNotEmpty) ...[
              SizedBox(height: 8.w),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 24.w),
                child: Text(
                  subHint!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: CommonTextStyles.TEXT_SIZE_13,
                    height: 1.4,
                  ),
                ),
              ),
            ],
            if (showManualButton) ...[
              SizedBox(height: subHint == null ? 36.w : 22.w),
              InkWell(
                onTap: onManualAdd,
                child: Container(
                  key: manualButtonKey,
                  width: 240.w,
                  height: 52.w,
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        manualLabel,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: CommonTextStyles.TEXT_SIZE_14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(width: 4.w),
                      Image.asset(
                        ImageConfig.imgRightArrow,
                        width: 7.w,
                        height: 12.w,
                        color: Colors.white,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class HospitalScanFrame extends StatelessWidget {
  const HospitalScanFrame({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.center,
      child: Image.asset(
        'images/camera_frame.png',
        width: 320.w,
        height: 320.w,
      ),
    );
  }
}
