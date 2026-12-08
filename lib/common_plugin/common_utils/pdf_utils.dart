import 'dart:io';
import 'dart:math';
import 'package:dio/dio.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';

class PdfUtils {
  static const String TAG = 'DoenloadPdf';
  static final Dio _dio = Dio();

  /// 下载网络PDF到本地临时目录，返回本地PDF文件的绝对路径（null表示下载失败）
  static Future<String?> downloadNetworkPdf(String pdfUrl) async {
    try {
      // 校验URL合法性
      if (!pdfUrl.startsWith(RegExp(r'^https?://'))) {
        ToastUtil.showToast('PDF链接不合法');
        LogUtil().logE(tag: TAG, msg: 'PDF链接不合法，链接地址：$pdfUrl');
        return null;
      }
      // 获取临时目录
      Directory tempDir = await getTemporaryDirectory();
      String tempPath = tempDir.path;
      // 重写文件名字并下载
      String fileName = '${pdfUrl.hashCode}_${DateTime.now().millisecondsSinceEpoch}.pdf';
      String localPdfPath = path.join(tempPath, fileName);
      File localFile = File(localPdfPath);
      // 若文件已下载，直接返回本地路径，避免重复下载
      if (await localFile.exists()) {
        return localPdfPath;
      }
      // 下载PDF文件
      await _dio.download(
        pdfUrl,
        localPdfPath,
        onReceiveProgress: (count, total) {
          // 下载进度回调
          double progress = count / total;
          print('PDF下载进度：${(progress * 100).toStringAsFixed(1)}%');
        },
      );
      // 6. 校验下载文件有效性（非空）
      if (await localFile.exists() && await localFile.length() > 0) {
        return localPdfPath;
      } else {
        ToastUtil.showToast('PDF下载失败');
        LogUtil().logE(tag: TAG, msg: 'PDF下载失败，原因：$e');
        return null;
      }
    } catch (e) {
      String errorMsg = e.toString().length > 20 ? e.toString().substring(0, 20) : e.toString();
      ToastUtil.showToast('PDF加载失败');
      LogUtil().logE(tag: TAG, msg: 'PDF加载失败，原因：$errorMsg');
      return null;
    }
  }
}