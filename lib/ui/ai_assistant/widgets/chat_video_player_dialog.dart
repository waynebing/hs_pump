import 'dart:ui';

import 'package:chewie/chewie.dart';
import 'package:ecare_health_flutter/entity/device_video_entity.dart';
import 'package:ecare_health_flutter/utils/app_system_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:video_player/video_player.dart';

// 设计稿 B 的深色背景与控制层色值，集中放在这里便于以后对照设计稿微调。
const Color _kDesignBStart = Color(0xFF0D1117);
const Color _kDesignBMiddle = Color(0xFF1A2332);
const Color _kDesignBEnd = Color(0xFF0D2137);
const Color _kFrostedBarColor = Color(0xD10F141E);
const Color _kHairlineColor = Color(0x14FFFFFF);
const Color _kControlSurfaceColor = Color(0x1AFFFFFF);
const Color _kControlBorderColor = Color(0x1FFFFFFF);
const Color _kProgressBackgroundColor = Color(0x33FFFFFF);
const Color _kProgressBufferedColor = Color(0x61FFFFFF);
const Color _kCenterPlaySurfaceColor = Color(0x26FFFFFF);
const Color _kCenterPlayBorderColor = Color(0x24FFFFFF);
const Color _kVideoDimColor = Color(0x470D1117);
const String _kFallbackVideoTitle = '胰岛素泵操作指导';

/// 聊天消息里的视频播放弹窗。
///
/// 这里用 Chewie 包装 video_player，主要是为了复用它稳定的全屏路由能力，
/// 同时用自定义控制层还原设计稿 B 的视觉。
class ChatVideoPlayerDialog extends StatefulWidget {
  const ChatVideoPlayerDialog({super.key, required this.video});

  final DeviceVideoEntity video;

  @override
  State<ChatVideoPlayerDialog> createState() => _ChatVideoPlayerDialogState();
}

class _ChatVideoPlayerDialogState extends State<ChatVideoPlayerDialog> {
  VideoPlayerController? _videoController;
  ChewieController? _chewieController;
  bool _initialized = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    // 播放页入口固定竖屏，避免按视频宽高或设备重力自动切横屏。
    _enterImmersiveMode();
    _initPlayer();
  }

  /// 初始化视频播放器。
  ///
  /// 进入弹窗时始终竖屏；只有用户点击全屏按钮时才切横屏，退出全屏后回到竖屏。
  Future<void> _initPlayer() async {
    final String url = widget.video.url?.trim() ?? '';
    if (url.isEmpty) {
      if (mounted) setState(() => _errorMessage = '视频地址无效');
      return;
    }
    final VideoPlayerController controller =
        VideoPlayerController.networkUrl(Uri.parse(url));
    _videoController = controller;
    try {
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _chewieController = ChewieController(
        videoPlayerController: controller,
        autoPlay: true,
        fullScreenByDefault: false,
        looping: false,
        aspectRatio: controller.value.aspectRatio > 0
            ? controller.value.aspectRatio
            : 16 / 9,
        showOptions: false,
        allowFullScreen: true,
        allowMuting: false,
        showControls: true,
        customControls: _DesignBVideoControls(
          title: _videoTitle,
        ),
        overlay: const ColoredBox(color: _kVideoDimColor),
        routePageBuilder: _buildFullScreenRoute,
        deviceOrientationsOnEnterFullScreen: const [
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ],
        deviceOrientationsAfterFullScreen: const [
          DeviceOrientation.portraitUp,
        ],
        systemOverlaysAfterFullScreen: const [
          // 与 App 一致：只保留状态栏，不强制拉出底部虚拟导航键
          SystemUiOverlay.top,
        ],
      );
      setState(() => _initialized = true);
    } catch (_) {
      await controller.dispose();
      _videoController = null;
      if (mounted) setState(() => _errorMessage = '视频加载失败，请稍后重试');
    }
  }

  Future<void> _retry() async {
    _chewieController?.dispose();
    _videoController?.dispose();
    _chewieController = null;
    _videoController = null;
    setState(() {
      _errorMessage = null;
      _initialized = false;
    });
    await _initPlayer();
  }

  @override
  void dispose() {
    _restoreSystemUi();
    _chewieController?.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  void _enterImmersiveMode() {
    // edgeToEdge：内容画到状态栏下方。iOS 几乎忽略 statusBarColor，
    // 必须让深色 Dialog 顶满（useSafeArea:false）才能消除灰条。
    AppSystemUi.applyDarkContent(edgeToEdge: true);
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
    ]);
  }

  /// 播放页系统栏：浅色图标（深色背景）。
  static const SystemUiOverlayStyle _playbackSystemUiOverlayStyle =
      AppSystemUi.darkContent;

  /// 关闭弹窗时恢复 App 默认的系统 UI，并强制回到竖屏。
  static void restoreAppSystemUi() {
    AppSystemUi.restoreAppDefault();
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
    ]);
  }

  /// 退出横屏全屏后回到竖屏播放页时的系统栏（隐藏底部虚拟键）。
  static void restorePlaybackSystemUi() {
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: const [SystemUiOverlay.top],
    );
    SystemChrome.setSystemUIOverlayStyle(AppSystemUi.darkContent);
  }

  void _restoreSystemUi() => restoreAppSystemUi();

  void _closeDialog() {
    restoreAppSystemUi();
    Get.back();
  }

  @override
  Widget build(BuildContext context) {
    // 视频还没初始化或加载失败时，Chewie 的自定义控制层还没有出现，
    // 所以这里额外显示一个顶部栏，保证标题和关闭入口始终可见。
    final bool showOverlayBar = _errorMessage != null || !_initialized;

    // Dialog 本身无 useSafeArea；全屏用 Dialog.fullscreen，并由 Get.dialog(useSafeArea:false) 顶满。
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _playbackSystemUiOverlayStyle,
      child: Dialog.fullscreen(
        backgroundColor: _kDesignBStart,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildBody(),
            if (showOverlayBar) _buildTopBar(context, _videoTitle),
          ],
        ),
      ),
    );
  }

  /// 视频标题的兜底规则：优先标题，其次简介，最后使用默认标题。
  String get _videoTitle {
    final String title = widget.video.title?.trim() ?? '';
    if (title.isNotEmpty) return title;

    final String summary = widget.video.summary?.trim() ?? '';
    if (summary.isNotEmpty) return summary;

    return _kFallbackVideoTitle;
  }

  Widget _buildTopBar(BuildContext context, String title) {
    final double statusBarH = MediaQuery.paddingOf(context).top;
    final double barH = statusBarH + 56.w;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            height: barH,
            decoration: const BoxDecoration(
              color: _kFrostedBarColor,
              border: Border(
                bottom: BorderSide(
                  color: _kHairlineColor,
                  width: 1,
                ),
              ),
            ),
            padding: EdgeInsets.fromLTRB(14.w, statusBarH, 14.w, 10.w),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  _CloseCircleButton(
                    size: 32.w,
                    iconSize: 18.w,
                    onTap: _closeDialog,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_errorMessage != null) {
      return _buildGradientBackdrop(
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.videocam_off_outlined,
                color: Colors.white38,
                size: 52.w,
              ),
              SizedBox(height: 14.w),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 32.w),
                child: Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 14.sp),
                ),
              ),
              SizedBox(height: 24.w),
              GestureDetector(
                onTap: _retry,
                child: Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 28.w, vertical: 10.w),
                  decoration: BoxDecoration(
                    color: const Color(0x0FFFFFFF),
                    border: Border.all(color: Colors.white24),
                    borderRadius: BorderRadius.circular(20.w),
                  ),
                  child: Text(
                    '重试',
                    style: TextStyle(color: Colors.white, fontSize: 14.sp),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_initialized && _chewieController != null) {
      return DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              _kDesignBStart,
              _kDesignBMiddle,
              _kDesignBEnd,
            ],
            stops: [0, 0.6, 1],
          ),
        ),
        child: Theme(
          data: Theme.of(context).copyWith(platform: TargetPlatform.iOS),
          child: Chewie(controller: _chewieController!),
        ),
      );
    }

    return _buildGradientBackdrop(
      Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 40.w,
              height: 40.w,
              child: const CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Colors.white,
              ),
            ),
            SizedBox(height: 14.w),
            Text(
              '视频加载中...',
              style: TextStyle(color: Colors.white60, fontSize: 13.sp),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGradientBackdrop(Widget child) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _kDesignBStart,
            _kDesignBMiddle,
            _kDesignBEnd,
          ],
          stops: [0, 0.6, 1],
        ),
      ),
      child: SizedBox.expand(child: child),
    );
  }

  /// Chewie 全屏页面的外壳。
  ///
  /// 单独包一层深色渐变背景，避免横屏切换时露出白底或默认 Scaffold 背景。
  Widget _buildFullScreenRoute(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    ChewieControllerProvider controllerProvider,
  ) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _playbackSystemUiOverlayStyle,
      child: Scaffold(
        backgroundColor: _kDesignBStart,
        resizeToAvoidBottomInset: false,
        body: _buildGradientBackdrop(
          SizedBox.expand(child: controllerProvider),
        ),
      ),
    );
  }
}

/// 设计稿 B 的自定义视频控制层。
///
/// Chewie 负责播放状态和全屏切换，这个 Widget 只负责把控制按钮、标题、
/// 进度条和时间做成设计稿里的样式。
class _DesignBVideoControls extends StatelessWidget {
  const _DesignBVideoControls({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final ChewieController chewieController = ChewieController.of(context);
    final VideoPlayerController videoController =
        chewieController.videoPlayerController;
    final _PlayerMetrics metrics = _PlayerMetrics.of(context);
    final bool isFullScreen = chewieController.isFullScreen;

    return AnimatedBuilder(
      animation: videoController,
      builder: (BuildContext context, _) {
        final VideoPlayerValue value = videoController.value;
        final bool paused = !value.isPlaying;

        return Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x300D1117),
                        Color(0x000D1117),
                        Color(0x440D2137),
                      ],
                      stops: [0, 0.45, 1],
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => chewieController.togglePause(),
                child: Center(
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: paused ? 1 : 0,
                      duration: const Duration(milliseconds: 180),
                      child: Container(
                        width: metrics.playButtonSize,
                        height: metrics.playButtonSize,
                        decoration: BoxDecoration(
                          color: _kCenterPlaySurfaceColor,
                          borderRadius:
                              BorderRadius.circular(metrics.playButtonSize / 2),
                          border: Border.all(
                            color: _kCenterPlayBorderColor,
                          ),
                        ),
                        child: Icon(Icons.play_arrow_rounded,
                            color: Colors.white, size: metrics.playIconSize),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // 普通竖屏弹窗显示标题栏；横屏全屏时隐藏标题栏，避免挡住视频画面。
            if (!isFullScreen)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: Container(
                      height: metrics.topBarHeight,
                      decoration: const BoxDecoration(
                        color: _kFrostedBarColor,
                        border: Border(
                          bottom: BorderSide(
                            color: _kHairlineColor,
                            width: 1,
                          ),
                        ),
                      ),
                      padding: EdgeInsets.fromLTRB(
                        metrics.horizontalPadding,
                        metrics.topInset,
                        metrics.horizontalPadding,
                        metrics.topBarBottomPadding,
                      ),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: metrics.titleFontSize,
                                  fontWeight: FontWeight.w600,
                                  height: 1.3,
                                ),
                              ),
                            ),
                            SizedBox(width: metrics.controlGap),
                            _CloseCircleButton(
                              size: metrics.closeButtonSize,
                              iconSize: metrics.closeIconSize,
                              onTap: () {
                                _closePlayer(context, chewieController);
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            // 全屏时只保留右上角关闭按钮，给横屏视频尽量完整的观看空间。
            if (isFullScreen)
              Positioned(
                top: metrics.closeTop,
                right: metrics.horizontalPadding,
                child: _CloseCircleButton(
                  size: metrics.closeButtonSize,
                  iconSize: metrics.closeIconSize,
                  onTap: () {
                    _closePlayer(context, chewieController);
                  },
                ),
              ),
            Positioned(
              left: metrics.horizontalPadding,
              right: metrics.horizontalPadding,
              bottom: metrics.progressBottom,
              child: SizedBox(
                height: metrics.progressTouchHeight,
                child: MaterialVideoProgressBar(
                  videoController,
                  barHeight: metrics.progressBarHeight,
                  handleHeight: metrics.progressHandleRadius,
                  draggableProgressBar: true,
                  colors: ChewieProgressColors(
                    playedColor: Colors.white,
                    handleColor: Colors.white,
                    bufferedColor: _kProgressBufferedColor,
                    backgroundColor: _kProgressBackgroundColor,
                  ),
                ),
              ),
            ),
            Positioned(
              left: metrics.horizontalPadding,
              right: metrics.horizontalPadding,
              bottom: metrics.controlsBottom,
              child: Row(
                children: [
                  Text(
                    _formatPosition(value.position, value.duration),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: metrics.captionFontSize,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => _toggleFullScreen(chewieController),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: metrics.pillHorizontalPadding,
                        vertical: metrics.pillVerticalPadding,
                      ),
                      decoration: BoxDecoration(
                        color: _kControlSurfaceColor,
                        borderRadius: BorderRadius.circular(metrics.pillRadius),
                        border: Border.all(
                          color: _kControlBorderColor,
                        ),
                      ),
                      child: Text(
                        chewieController.isFullScreen ? '退出全屏' : '全屏',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: metrics.captionFontSize,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _closePlayer(
    BuildContext context,
    ChewieController chewieController,
  ) async {
    // 全屏状态下只退回竖屏播放页，避免把整个视频弹窗关闭。
    if (chewieController.isFullScreen) {
      await Navigator.of(
        context,
        rootNavigator: chewieController.useRootNavigator,
      ).maybePop();
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
      _ChatVideoPlayerDialogState.restorePlaybackSystemUi();
      return;
    }
    _ChatVideoPlayerDialogState.restoreAppSystemUi();
    Get.back();
  }

  Future<void> _toggleFullScreen(ChewieController chewieController) async {
    if (chewieController.isFullScreen) {
      chewieController.exitFullScreen();
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
      _ChatVideoPlayerDialogState.restorePlaybackSystemUi();
      return;
    }
    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setSystemUIOverlayStyle(
      _ChatVideoPlayerDialogState._playbackSystemUiOverlayStyle,
    );
    chewieController.enterFullScreen();
  }

  String _formatPosition(Duration position, Duration duration) {
    return '${_formatDuration(position)} / ${_formatDuration(duration)}';
  }

  String _formatDuration(Duration duration) {
    if (duration.inHours > 0) {
      final String minutes =
          (duration.inMinutes % 60).toString().padLeft(2, '0');
      final String seconds =
          (duration.inSeconds % 60).toString().padLeft(2, '0');
      return '${duration.inHours}:$minutes:$seconds';
    }
    final int totalMinutes = duration.inMinutes;
    final String seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$totalMinutes:$seconds';
  }
}

class _CloseCircleButton extends StatelessWidget {
  const _CloseCircleButton({
    required this.onTap,
    required this.size,
    required this.iconSize,
  });

  final VoidCallback onTap;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          color: _kControlSurfaceColor,
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.close,
          color: Colors.white,
          size: iconSize,
        ),
      ),
    );
  }
}

/// 播放器控件尺寸配置。
///
/// 不同手机屏幕宽高、安全区不一样，所有控制层尺寸统一从这里计算，
/// 避免在页面里散落大量固定数值导致小屏太挤、大屏太空。
class _PlayerMetrics {
  const _PlayerMetrics({
    required this.topInset,
    required this.horizontalPadding,
    required this.topBarHeight,
    required this.topBarBottomPadding,
    required this.controlGap,
    required this.closeButtonSize,
    required this.closeIconSize,
    required this.closeTop,
    required this.progressBottom,
    required this.controlsBottom,
    required this.progressTouchHeight,
    required this.progressBarHeight,
    required this.progressHandleRadius,
    required this.titleFontSize,
    required this.captionFontSize,
    required this.playButtonSize,
    required this.playIconSize,
    required this.pillHorizontalPadding,
    required this.pillVerticalPadding,
    required this.pillRadius,
  });

  final double topInset;
  final double horizontalPadding;
  final double topBarHeight;
  final double topBarBottomPadding;
  final double controlGap;
  final double closeButtonSize;
  final double closeIconSize;
  final double closeTop;
  final double progressBottom;
  final double controlsBottom;
  final double progressTouchHeight;
  final double progressBarHeight;
  final double progressHandleRadius;
  final double titleFontSize;
  final double captionFontSize;
  final double playButtonSize;
  final double playIconSize;
  final double pillHorizontalPadding;
  final double pillVerticalPadding;
  final double pillRadius;

  static _PlayerMetrics of(BuildContext context) {
    final MediaQueryData mediaQuery = MediaQuery.of(context);
    final Size size = mediaQuery.size;
    final EdgeInsets padding = mediaQuery.padding;
    final bool isLandscape = size.width > size.height;
    // 用 shortestSide 作为缩放基准：竖屏时接近屏幕宽度，横屏时接近屏幕高度。
    // clamp 限制缩放上下限，避免折叠屏/小屏手机把控件放得过大或过小。
    final double scale = (size.shortestSide / 375).clamp(0.86, 1.08);
    double s(double value) => value * scale;

    final double horizontalPadding = isLandscape ? s(18) : s(14);
    final double bottomInset = padding.bottom;
    // 底部控制区叠加安全区高度，适配有手势条、刘海或圆角的手机。
    final double controlsBottom = bottomInset + (isLandscape ? s(10) : s(12));

    return _PlayerMetrics(
      topInset: padding.top,
      horizontalPadding: horizontalPadding,
      topBarHeight: padding.top + s(54),
      topBarBottomPadding: s(10),
      controlGap: s(10),
      closeButtonSize: s(32),
      closeIconSize: s(18),
      closeTop: padding.top + s(10),
      progressBottom: controlsBottom + s(34),
      controlsBottom: controlsBottom,
      progressTouchHeight: s(16),
      progressBarHeight: s(3),
      progressHandleRadius: s(6),
      titleFontSize: s(13),
      captionFontSize: s(11),
      playButtonSize: s(48),
      playIconSize: s(28),
      pillHorizontalPadding: s(12),
      pillVerticalPadding: s(5),
      pillRadius: s(12),
    );
  }
}
