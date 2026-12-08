import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_widget/custom_image_picker.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_selector/file_selector.dart';
import 'package:path/path.dart' as path;
import 'package:ecare_health_flutter/constants/common_color.dart';

class DiagonalLinePainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  DiagonalLinePainter({
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final Offset start = Offset(1.w, 1.w);
    final Offset end = Offset(size.width - 1.w, size.height - 1.w);

    canvas.drawLine(start, end, paint);
  }

  @override
  bool shouldRepaint(covariant DiagonalLinePainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}

class CustomCamera extends StatefulWidget {
  /// 从相机页进入相册时，本次最多可选张数。
  final int maxSelectionCount;

  const CustomCamera({
    super.key,
    this.maxSelectionCount = 10,
  });

  @override
  CustomCameraState createState() => CustomCameraState();
}

class CustomCameraState extends State<CustomCamera> with WidgetsBindingObserver {
  static const String TAG = 'CustomCamera';
  // 设备所有摄像头
  late List<CameraDescription> cameras;
  // 相机初始化后的控制器
  CameraController? cameraController;
  // 相机是否已初始化
  bool isCameraInitialized = false;
  // 默认使用后置摄像头 0：后置摄像头  1：前置摄像头
  int currentCameraIndex = 0;
  // 相册选择器
  final ImagePicker imagePicker = ImagePicker();
  // 相机预览比例
  double? cameraPreviewRatio;
  // 拍照状态锁，防止重复调用
  bool isTakingPhoto = false;
  // 是否选择原图
  bool isSelectOriginal = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    getAllCameras();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // 释放相机资源
    if (cameraController != null) {
      cameraController!.dispose();
    }
    super.dispose();
  }

  // 监听应用生命周期，恢复相机预览
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 如果相机控制器未初始化/未就绪，直接退出方法
    if (cameraController == null || !isCameraInitialized) return;
    if (state == AppLifecycleState.resumed) {
      // App 回到前台
      cameraController!.resumePreview();
      triggerFocus();
    } else if (state == AppLifecycleState.paused) {
      // App 进入后台
      cameraController!.pausePreview();
    }
  }

  // 获取所有摄像头
  Future<void> getAllCameras() async {
    try {
      cameras = await availableCameras();
      if (cameras.isEmpty) {
        ToastUtil.showToast('设备无可用摄像头');
        return;
      }
      await initCamera();
    } catch (e) {
      ToastUtil.showToast('获取摄像头失败');
      LogUtil().logE(tag: TAG, msg: '获取摄像头失败，原因：$e');
    }
  }

  // 初始化相机
  Future<void> initCamera() async {
    try {
      cameraController = CameraController(
        cameras[currentCameraIndex],
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg
      );
      await cameraController!.initialize();
      await cameraController!.setFlashMode(FlashMode.off);
      if (!mounted) return;
      // 设置对焦模式：连续自动对焦 + 近距离对焦
      await cameraController!.setFocusMode(FocusMode.auto);
      // 设置曝光模式：自动曝光
      await cameraController!.setExposureMode(ExposureMode.auto);
      // 开启连续自动对焦
      // await cameraController!.startImageStream((image) {});
      setState(() {
        isCameraInitialized = true;
        // 获取相机传感器的比例
        cameraPreviewRatio = cameraController!.value.aspectRatio;
      });
      // 初始化完成后，触发一次近距离对焦
      triggerFocus();
    } catch (e) {
      ToastUtil.showToast('相机初始化失败');
      LogUtil().logE(tag: TAG, msg: '相机初始化失败，原因：$e');
    }
  }

  // 触发近距离对焦
  Future<void> triggerFocus() async {
    if (!isCameraInitialized || cameraController == null) return;
    try {
      // 对焦到取景框中心位置（320x320的中心）
      final focusPoint = Offset(0.5, 0.7);
      // 对焦 + 锁定曝光
      await cameraController!.setFocusPoint(focusPoint);
      await cameraController!.setExposurePoint(focusPoint);
      // 强制对焦
      await cameraController!.setFocusMode(FocusMode.auto);
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '对焦失败：$e');
    }
  }

  // 切换摄像头（前置/后置）
  Future<void> switchCamera() async {
    try {
      if (cameras.length < 2) {
        ToastUtil.showToast('设备仅支持单个摄像头');
        return;
      }
      currentCameraIndex = currentCameraIndex == 0 ? 1 : 0;
      // 释放旧控制器
      await cameraController!.dispose();
      initCamera();
    } catch (e) {
      ToastUtil.showToast('切换摄像头失败');
      LogUtil().logE(tag: TAG, msg: '切换摄像头失败：$e');
    }
  }

  // 拍照
  Future<void> takePhoto() async {
    if (!isCameraInitialized || cameraController == null) {
      ToastUtil.showToast('相机未就绪，请稍等');
      return;
    }
    if (isTakingPhoto) {
      ToastUtil.showToast('正在拍照，请稍等');
      return;
    }
    try {
      setState(() {
        isTakingPhoto = true;
      });
      // 拍照前再次对焦，保证拍摄清晰
      await triggerFocus();
      // 延迟100ms，确保对焦完成
      await Future.delayed(const Duration(milliseconds: 100));
      final XFile photo = await cameraController!.takePicture();
      final String imgPath = photo.path;
      final String imgName = path.basename(imgPath);
      // 返回拍照结果
      if (mounted) {
        Navigator.pop(context, {
          'type': 'image',
          // 拍照默认非原图
          'isOriginal': false,
          'files': [
            {'path': imgPath, 'name': imgName}
          ],
        });
      }
    } catch (e) {
      ToastUtil.showToast('拍照失败，请重试');
      LogUtil().logE(tag: TAG, msg: '拍照失败：$e');
    } finally {
      if (mounted) {
        setState(() {
          isTakingPhoto = false;
        });
      }
    }
  }

  // 从相册选择
  Future<void> chooseFromGallery() async {
    final Object? result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CustomImagePicker(
          maxSelectionCount: widget.maxSelectionCount,
        ),
      ),
    );
    if (result == null || result is! Map) {
      return;
    }
    final Object? filesRaw = (result as Map)['files'];
    if (filesRaw is! List || filesRaw.isEmpty) {
      return;
    }
    if (!mounted) {
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      'type': 'image',
      'files': filesRaw,
    });
  }

  bool _isPdfFile(XFile file) {
    final String ext = path.extension(file.path).toLowerCase();
    final String nameExt = path.extension(file.name).toLowerCase();
    return ext == '.pdf' || nameExt == '.pdf';
  }

  /// 与 [AiAssistantLogic.doChooseFile] 一致的 PDF 类型组（iOS 需 UTI）。
  static const List<XTypeGroup> _pdfTypeGroups = [
    XTypeGroup(
      label: 'PDF',
      extensions: ['pdf'],
      uniformTypeIdentifiers: ['com.adobe.pdf'],
      mimeTypes: ['application/pdf'],
    ),
  ];

  // 上传文档（仅 PDF）
  Future<void> uploadDocument() async {
    if (!mounted) return;
    var pausedPreview = false;
    try {
      // iOS：相机预览占用呈现层时，系统文档选择器可能弹不出（view not in window hierarchy）。
      if (Platform.isIOS &&
          cameraController != null &&
          isCameraInitialized &&
          cameraController!.value.isInitialized) {
        await cameraController!.pausePreview();
        pausedPreview = true;
      }
      final XFile? file = await openFile(
        acceptedTypeGroups: _pdfTypeGroups,
      );
      if (!mounted) return;
      if (file == null) return;
      if (!_isPdfFile(file)) {
        ToastUtil.showToast('仅支持上传 PDF 文件');
        return;
      }
      Navigator.pop(context, <String, dynamic>{
        'type': 'pdf',
        'files': <Map<String, dynamic>>[
          <String, dynamic>{
            'path': file.path,
            'name': file.name,
            'isOriginal': false,
          },
        ],
      });
    } catch (e) {
      ToastUtil.showToast('文件选择失败');
      LogUtil().logE(tag: TAG, msg: 'uploadDocument 文件选择失败: $e');
    } finally {
      if (pausedPreview &&
          mounted &&
          cameraController != null &&
          isCameraInitialized &&
          cameraController!.value.isInitialized) {
        await cameraController!.resumePreview();
      }
    }
  }

  // 构建返回按钮
  Widget buildBackBtn() {
    return IconButton(
      onPressed: () => Navigator.pop(context),
      icon: Image.asset(
        'images/camera_back.png',
        width: 22.w,
        height: 22.w,
      ),
    );
  }

  // 构建标题
  Widget buildText() {
    return Text(
      '拍照上传',
      style: TextStyle(
        color: Colors.white,
        fontSize: CommonTextStyles.TEXT_SIZE_17,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  // 构建闪光灯、切换摄像头
  Widget buildFlashlightAndSwitch() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            // 给IconButton设置足够的点击区域，避免被遮挡
            SizedBox(
              width: 44.w,
              height: 44.w,
              child: IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () async {
                  if (!isCameraInitialized || cameraController == null || !cameraController!.value.isInitialized) {
                    ToastUtil.showToast('摄像头未初始化完成');
                    return;
                  }
                  try {
                    final currentFlashMode = cameraController!.value.flashMode;
                    final newFlashMode = currentFlashMode == FlashMode.off
                      ? FlashMode.always
                      : FlashMode.off;
                    await cameraController!.setFlashMode(newFlashMode);
                    ToastUtil.showToast(newFlashMode == FlashMode.always ? '闪光灯已开启' : '闪光灯已关闭');
                    if (mounted) {
                      setState(() {});
                    }
                  } catch (e) {
                    ToastUtil.showToast('设备不支持闪光灯');
                  }
                },
                icon: Image.asset(
                  'images/camera_flashlight.png',
                  width: 22.w,
                  height: 22.w,
                ),
              ),
            ),
            if (cameraController != null && cameraController!.value.isInitialized && cameraController!.value.flashMode == FlashMode.off)
              IgnorePointer(
                child: CustomPaint(
                  size: Size(22.w, 22.w),
                  painter: DiagonalLinePainter(
                    color: Colors.white,
                    strokeWidth: 1.5.w,
                  ),
                ),
              ),
          ],
        ),
        // 切换摄像头按钮
        IconButton(
          onPressed: switchCamera,
          icon: Image.asset(
            'images/camera_switch.png',
            width: 22.w,
            height: 22.w,
          ),
        ),
      ],
    );
  }

  Widget _buildCameraActionIcon(String assetPath) {
    return Image.asset(
      assetPath,
      width: 48.w,
      height: 48.w,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      color: COLOR_CDCDCD,
    );
  }

  // 构建相册按钮
  Widget buildAlbumBtn() {
    return InkWell(
      onTap: chooseFromGallery,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(height: 8.w),
          _buildCameraActionIcon('images/ai_upload_image.png'),
          SizedBox(height: 8.w),
          Text(
            '相册',
            style: TextStyle(
              color: Colors.white,
              fontSize: CommonTextStyles.TEXT_SIZE_12,
            ),
          ),
        ],
      ),
    );
  }

  // 构建拍照按钮
  Widget buildCameraBtn() {
    return InkWell(
      onTap: takePhoto,
      child: Container(
        width: 64.w,
        height: 64.w,
        decoration: BoxDecoration(
          color: COLOR_PRIMARY,
          borderRadius: BorderRadius.circular(32.w),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Image.asset(
              'images/camera_btn.png',
              width: 36.w,
              height: 36.w,
            ),
          ],
        ),
      ),
    );
  }

  // 构建文档按钮
  Widget buildDocumentBtn() {
    return InkWell(
      onTap: uploadDocument,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(height: 8.w),
          _buildCameraActionIcon('images/ai_upload_document.png'),
          SizedBox(height: 8.w),
          Text(
            '文档',
            style: TextStyle(
              color: Colors.white,
              fontSize: CommonTextStyles.TEXT_SIZE_12,
            ),
          ),
        ],
      ),
    );
  }

  // 构建拍照区域
  Widget buildCameraArea() {
    return Expanded(
      child: Stack(
        children: [
          // 相机完全初始化后，渲染预览画面
          if (isCameraInitialized && cameraController != null)
            // 约束预览画面铺满Expanded的空间，不会溢出
            Positioned.fill(
              child: AspectRatio(
                // 使用相机原始比例，避免拉伸，同时限制尺寸
                aspectRatio: cameraPreviewRatio ?? 4/3,
                child: CameraPreview(cameraController!),
              ),
            ),
          // 相机未初始化时显示加载中
          if (!isCameraInitialized)
            const Center(
              child: CircularProgressIndicator(
                color: COLOR_7164F0,
                strokeWidth: 2,
              ),
            ),
          // 取景框和提示文字，固定在底部
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.only(bottom: 20.w),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'images/camera_frame.png',
                    width: 320.w,
                    height: 320.w,
                  ),
                  SizedBox(height: 36.w),
                  Text(
                    '请将拍摄对象至于框内',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: CommonTextStyles.TEXT_SIZE_14,
                    ),
                  ),
                  SizedBox(height: 4.w),
                  Text(
                    '保证图文清晰，避免反光',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: CommonTextStyles.TEXT_SIZE_14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: COLOR_6B7280,
      body: SafeArea(
        child: Column(
          children: [
            // 顶部导航栏：标题相对屏幕居中，左右按钮不影响标题位置
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 12.w),
              child: SizedBox(
                height: 44.w,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: buildBackBtn(),
                    ),
                    buildText(),
                    Align(
                      alignment: Alignment.centerRight,
                      child: buildFlashlightAndSwitch(),
                    ),
                  ],
                ),
              ),
            ),
            // 中间取景区域（相机预览 + 取景框）
            buildCameraArea(),
            // 底部操作栏
            Container(
              padding: EdgeInsets.only(top: 60.w),
              height: 180.w,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    COLOR_6B7280,
                    Color(0xff292D32)
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 相册按钮
                  buildAlbumBtn(),
                  // 拍照按钮
                  SizedBox(width: 54.w),
                  buildCameraBtn(),
                  // 文档按钮
                  SizedBox(width: 54.w),
                  buildDocumentBtn(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}