import 'dart:developer';
import 'dart:math';

import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:get/get.dart';

class PdfPreviewPage extends StatefulWidget {
  // 本地PDF文件路径（必传，非网络URL）
  final String pdfPath;
  // PDF文件名（用于标题栏显示）
  final String pdfName;

  const PdfPreviewPage({
    super.key,
    required this.pdfPath,
    required this.pdfName,
  });

  @override
  State<PdfPreviewPage> createState() => _PdfPreviewPageState();
}

class _PdfPreviewPageState extends State<PdfPreviewPage> {
  // 当前页码（从1开始显示）
  int currentPage = 0;
  // PDF总页码
  int totalPages = 0;
  // 加载状态
  bool isLoading = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1.w,
        leading: IconButton(
          icon: Image.asset(
            ImageConfig.pageBack,
            width: 24.w,
            height: 24.w,
            color: COLOR_242424,
          ),
          onPressed: () => Get.back(),
          padding: EdgeInsets.zero,
        ),
        title: Text(
          // 文件名超长省略
          widget.pdfName.length > 12 ? '${widget.pdfName.substring(0, 12)}...' : widget.pdfName,
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            color: COLOR_242424,
            fontWeight: FontWeight.w500,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: EdgeInsets.only(right: 16.w),
            child: Center(
              child: Text(
                isLoading ? '加载中...' : '$currentPage/$totalPages',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                  color: COLOR_6B7280,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          PDFView(
            // 本地文件路径
            filePath: widget.pdfPath,
            // 允许滑动翻页
            enableSwipe: true,
            // 横向翻页（符合PDF阅读习惯）
            swipeHorizontal: true,
            autoSpacing: false,
            // 快速翻页（滑动惯性）
            pageFling: true,
            // 翻页吸附（定位到整页）
            pageSnap: true,
            // 从第1页开始（索引0）
            defaultPage: 0,
            // 宽高自适应，无留白
            fitPolicy: FitPolicy.BOTH,
            onRender: (pages) {
              // PDF渲染完成回调
              setState(() {
                totalPages = pages ?? 0;
                isLoading = false;
              });
            },
            onError: (error) {
              // 渲染失败回调
              setState(() => isLoading = false);
              ToastUtil.showToast('PDF渲染错误');
              LogUtil().logE(tag: 'PdfPreview', msg: 'PDF渲染错误，原因：$error');
            },
            onPageChanged: (int? page, int? total) {
              // 页码变化回调（更新当前页）
              if (page != null && total != null) {
                setState(() {
                  currentPage = page + 1;
                  totalPages = total;
                });
              }
            },
            // 启用所有手势（缩放、滑动、点击）
            gestureRecognizers: Set()
              ..add(Factory<PanGestureRecognizer>(() => PanGestureRecognizer()))
              ..add(Factory<ScaleGestureRecognizer>(() => ScaleGestureRecognizer()))
              ..add(Factory<TapGestureRecognizer>(() => TapGestureRecognizer())),
          ),
          if (isLoading)
            const Center(
              child: CircularProgressIndicator(
                color: COLOR_7164F0,
                strokeWidth: 2,
              ),
            ),
        ],
      ),
    );
  }
}