import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

/// AI 聊天图片上传前压缩。
///
/// 服务器公网带宽只有约 2Mbps 时，手机原图（常 3~10MB）先传到 Backend 再转 OSS
/// 会非常慢。这里在 App 侧先压到可识别体积，接口仍走 `/v1/uploadFiles`，不改业务契约。
class ImageUploadCompress {
  static const String _tag = 'ImageUploadCompress';

  /// 长边上限：报告文字仍可辨认，同时显著减小上行体积。
  static const int maxEdge = 1600;

  /// JPEG 质量：偏体积优先，仍适合饮食/报告图。
  static const int quality = 80;

  /// 小于该体积不再压，避免小图浪费 CPU。
  static const int minBytes = 300 * 1024;

  /// 返回用于上传的本地路径；失败时回退原路径，保证上传不中断。
  static Future<String> prepareForUpload(
    String filePath, {
    bool keepOriginal = false,
  }) async {
    try {
      if (keepOriginal) {
        return filePath;
      }
      final File src = File(filePath);
      if (!await src.exists()) {
        return filePath;
      }
      final int originalBytes = await src.length();
      if (originalBytes < minBytes) {
        return filePath;
      }

      final Uint8List? compressed = await FlutterImageCompress.compressWithFile(
        src.absolute.path,
        minWidth: maxEdge,
        minHeight: maxEdge,
        quality: quality,
        format: CompressFormat.jpeg,
        keepExif: false,
      );
      if (compressed == null || compressed.isEmpty) {
        LogUtil().logD(tag: _tag, msg: 'compress returned empty, use original');
        return filePath;
      }
      if (compressed.length >= (originalBytes * 0.9).round()) {
        return filePath;
      }

      final Directory tmp = await getTemporaryDirectory();
      final File outFile = File(
        path.join(
          tmp.path,
          'ai_upload_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
      );
      await outFile.writeAsBytes(compressed, flush: true);

      LogUtil().logD(
        tag: _tag,
        msg:
            'compressed $originalBytes -> ${compressed.length} bytes, edge<=$maxEdge, q=$quality',
      );
      return outFile.path;
    } catch (e) {
      LogUtil().logE(tag: _tag, msg: 'compress failed, fallback original: $e');
      return filePath;
    }
  }
}
