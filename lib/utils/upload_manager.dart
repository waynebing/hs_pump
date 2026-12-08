import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show Uint8List;

import 'package:dio/dio.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_return_code.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';
import 'package:ecare_health_flutter/entity/upload_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:path_provider/path_provider.dart';

class UploadManager {
  final String TAG = 'UploadManager';
  static final UploadManager _instance = UploadManager._internal();

  factory UploadManager() => _instance;

  UploadManager._internal(){
    init();
  }

  final HttpManager _httpManager = HttpManager();
  final Map<String, UploadTask> _activeTasks = {};
  late Directory _statusDir;

  Future<void> init() async {
    _statusDir = await getApplicationDocumentsDirectory();
  }

  // 获取任务状态文件路径
  String _getStatusFilePath(String taskId) {
    return '${_statusDir.path}/upload_status_$taskId.json';
  }

  // 保存上传状态
  Future<void> _saveUploadStatus(String taskId, UploadStatus status) async {
    try {
      final file = File(_getStatusFilePath(taskId));
      await file.writeAsString(jsonEncode(status.toJson()));
    } catch (e) {
      LogUtil().logD(tag: TAG, msg: '保存上传状态失败: $e');
    }
  }

  // 加载上传状态
  Future<UploadStatus?> _loadUploadStatus(String taskId) async {
    final file = File(_getStatusFilePath(taskId));
    if (await file.exists()) {
      try {
        final content = await file.readAsString();
        final json = jsonDecode(content);
        return UploadStatus.fromJson(json);
      } catch (e) {
        LogUtil().logD(tag: TAG, msg: '加载上传状态失败: $e');
        return null;
      }
    }
    return null;
  }

  // 删除上传状态
  Future<void> _deleteUploadStatus(String taskId) async {
    final file = File(_getStatusFilePath(taskId));
    if (await file.exists()) {
      await file.delete();
    }
  }

  // 开始上传
  Future<UploadResult> startUpload({
    required String url,
    required String filePath,
    String? taskId,
    int chunkSize = 1024 * 1024,
    Function(String,int,int)? onProgress,
    CancelToken? cancelToken,
    String baseKey = HttpManager.baseDioKey,
    Function(String)? onCancel,
    Function(String,String)? onError,
  }) async {
    taskId = taskId ?? generateTaskId(filePath);

    UploadStatus? status = await _loadUploadStatus(taskId);
    status ??= UploadStatus(
      taskId: taskId,
      filePath: filePath,
      totalSize: File(filePath).lengthSync(),
      uploadedBytes: 0,
      chunks: [],
      chunkSize: chunkSize,
      completed: false,
    );

    if (status.completed) {
      return UploadResult.success(
        message: '文件已上传完成',
        status: status,
      );
    }

    final task = UploadTask(
      taskId: taskId,
      url: url,
      filePath: filePath,
      status: status,
      chunkSize: chunkSize,
      onProgress: onProgress,
      cancelToken: cancelToken,
      baseKey: baseKey,
      onCancel: onCancel,
      onError: onError,
    );

    _activeTasks[taskId] = task;

    try {
      final result = await _performUpload(task);
      _activeTasks.remove(taskId);
      return result;
    } catch (e) {
      _activeTasks.remove(taskId);
      return UploadResult.error(
        message: e.toString(),
        status: task.status,
      );
    }
  }

  // 执行上传
  Future<UploadResult> _performUpload(UploadTask task) async {
    final file = File(task.filePath);
    final totalSize = task.status.totalSize;
    final raf = file.openSync();

    try {
      int currentOffset = task.status.uploadedBytes;

      while (currentOffset < totalSize) {
        // 检查取消状态
        if (task.cancelToken?.isCancelled == true) {
          // 调用取消回调而不是抛出异常
          task.onCancel?.call(task.taskId);
          return UploadResult.cancelled(
            message: '上传已取消',
            status: task.status,
          );
        }

        int currentChunkSize = (currentOffset + task.chunkSize > totalSize)
            ? (totalSize - currentOffset)
            : task.chunkSize;

        final chunk = await _readChunk(raf, currentOffset, currentChunkSize);

        final chunkResult = await _uploadChunk(
          task: task,
          chunk: chunk,
          offset: currentOffset,
          size: currentChunkSize,
        );

        // 检查上传结果
        if (chunkResult.status != RETURN_SUCCESS_STATUS) {
          task.onError?.call(task.taskId, chunkResult.message ?? '上传块失败');
          return UploadResult.error(
            message: chunkResult.message ?? '上传失败',
            status: task.status,
          );
        }

        // 更新状态
        task.status.uploadedBytes = currentOffset + currentChunkSize;
        task.status.chunks.add(UploadChunkInfo(
          offset: currentOffset,
          size: currentChunkSize,
          uploaded: true,
        ));

        await _saveUploadStatus(task.taskId, task.status);

        if (task.onProgress != null) {
          task.onProgress!(task.taskId, task.status.uploadedBytes, totalSize);
        }

        currentOffset += currentChunkSize;
      }

      task.status.completed = true;
      await _saveUploadStatus(task.taskId, task.status);

      return UploadResult.success(
        message: '上传成功',
        status: task.status,
      );
    } finally {
      await raf.close();
    }
  }

  // 读取文件块
  Future<List<int>> _readChunk(
      RandomAccessFile raf, int offset, int length) async {
    // 移动到指定位置
    await raf.setPosition(offset);

    // 读取指定长度的数据
    final buffer = Uint8List(length);
    final bytesRead = await raf.readInto(buffer);

    // 如果读取的字节数少于预期，截取实际读取的部分
    if (bytesRead < length) {
      return buffer.sublist(0, bytesRead);
    }

    return buffer;
  }

  // 上传单个块
  Future<ResultBean> _uploadChunk({
    required UploadTask task,
    required List<int> chunk,
    required int offset,
    required int size,
  }) async {
    final formData = FormData.fromMap({
      'file_chunk':
          MultipartFile.fromBytes(chunk, filename: 'chunk_${offset}_$size'),
      'offset': offset,
      'chunk_size': size,
      'total_size': task.status.totalSize,
      'task_id': task.taskId,
    });

    return await _httpManager.upload(
      task.url,
      formData: formData,
      cancelToken: task.cancelToken,
      onUploadProgress: (sent, total) {
        final actualProgress = task.status.uploadedBytes - size + sent;
        if (task.onProgress != null) {
          task.onProgress!(task.taskId, actualProgress, task.status.totalSize);
        }
      },
      baseKey: task.baseKey,
    );
  }

  // 暂停上传
  Future<UploadResult> pauseUpload(String taskId) async {
    final task = _activeTasks[taskId];
    if (task != null && task.cancelToken != null) {
      task.cancelToken?.cancel('Upload paused by user');
      task.onCancel?.call(taskId);
      return UploadResult.cancelled(
        message: '上传已暂停',
        status: task.status,
      );
    }
    return UploadResult.error(message: '任务不存在', status: null);
  }

  // 取消上传
  Future<void> cancelUpload(String taskId) async {
    await pauseUpload(taskId);
    await _deleteUploadStatus(taskId);
  }

  // 获取上传状态
  Future<UploadStatus?> getUploadStatus(String taskId) async {
    return await _loadUploadStatus(taskId);
  }

  // 清理所有状态文件
  Future<void> clearAllStatus() async {
    final dir = _statusDir;
    if (await dir.exists()) {
      final files = await dir.list().toList();
      for (final file in files) {
        if (file.path.contains('upload_status_')) {
          await file.delete();
        }
      }
    }
  }

  String generateTaskId(String filePath) {
    final file = File(filePath);
    final stat = file.statSync();
    return '${filePath.hashCode}_${stat.modified.millisecondsSinceEpoch}';
  }

  //上传整个文件
  Future<UploadResult> uploadSingleFile({
    required String url,
    required String filePath,
    String? taskId,
    Function(String,int,int)? onProgress,
    CancelToken? cancelToken,
    Map<String, dynamic>? additionalParams,
    String baseKey = HttpManager.baseDioKey,
    Function(String)? onCancel,
    Function(String,String)? onError,
    Function(String)? onTaskId,
  }) async {
    taskId = taskId ?? generateTaskId(filePath);
    onTaskId?.call(taskId);

    final file = File(filePath);
    if (!await file.exists()) {
      return UploadResult.error(
        message: '文件不存在',
        status: null,
      );
    }

    final totalSize = file.lengthSync();
    final status = UploadStatus(
      taskId: taskId,
      filePath: filePath,
      totalSize: totalSize,
      uploadedBytes: 0,
      chunks: [],
      chunkSize: totalSize,
      completed: false,
    );

    final task = UploadTask(
      taskId: taskId,
      url: url,
      filePath: filePath,
      status: status,
      chunkSize: totalSize,
      onProgress: onProgress,
      cancelToken: cancelToken,
      additionalParams: additionalParams,
      baseKey: baseKey,
      onCancel: onCancel,
      onError: onError,
    );

    _activeTasks[taskId] = task;

    try {
      final result = await _performSingleUpload(task);
      _activeTasks.remove(taskId);
      return result;
    } catch (e) {
      _activeTasks.remove(taskId);
      return UploadResult.error(
        message: e.toString(),
        status: task.status,
      );
    }
  }

// 执行单文件上传
  Future<UploadResult> _performSingleUpload(UploadTask task) async {
    final file = File(task.filePath);
    final totalSize = task.status.totalSize;

    try {
      // 创建表单数据，只包含文件
      final formData = FormData.fromMap({
        'files': [
          await MultipartFile.fromFile(
            task.filePath,
            filename: file.uri.pathSegments.last,
          )
        ],
        ...?task.additionalParams,
      });

      // 直接上传整个文件
      ResultBean result = await _httpManager.upload(
        task.url,
        formData: formData,
        cancelToken: task.cancelToken,
        onUploadProgress: (sent, total) {
          if (task.onProgress != null) {
            task.onProgress!(task.taskId, sent, total);
          }
        },
        baseKey: task.baseKey,
      );

      // 检查上传结果
      if (result.status != RETURN_SUCCESS_STATUS) {
        task.onError?.call(task.taskId, result.message ?? '上传失败');
        return UploadResult.error(
          message: result.message ?? '上传失败',
          status: task.status,
        );
      }

      // 更新状态为已完成
      task.status.uploadedBytes = totalSize;
      task.status.completed = true;
      await _saveUploadStatus(task.taskId, task.status);

      return UploadResult.success(
        message: '上传成功',
        status: task.status,
        uploadUrl: result.content
      );
    } catch (e) {
      return UploadResult.error(
        message: e.toString(),
        status: task.status,
      );
    }
  }

  /// 客户端直传 OSS：先拿预签名 PUT，再本地上传，返回 getUrl。
  Future<UploadResult> uploadSingleFileDirectOss({
    required String filePath,
    Function(String, int, int)? onProgress,
    CancelToken? cancelToken,
    Function(String)? onCancel,
    Function(String, String)? onError,
    String? taskId,
    Function(String)? onTaskId,
    required Future<Map<String, dynamic>?> Function({
      required String contentType,
      String? extension,
      String? fileName,
    }) signProvider,
  }) async {
    taskId = taskId ?? generateTaskId(filePath);
    onTaskId?.call(taskId);

    final File file = File(filePath);
    if (!await file.exists()) {
      return UploadResult.error(message: '文件不存在', status: null);
    }

    final int totalSize = file.lengthSync();
    final UploadStatus status = UploadStatus(
      taskId: taskId,
      filePath: filePath,
      totalSize: totalSize,
      uploadedBytes: 0,
      chunks: [],
      chunkSize: totalSize,
      completed: false,
    );

    try {
      if (cancelToken?.isCancelled == true) {
        onCancel?.call(taskId);
        return UploadResult.cancelled(message: '上传已取消', status: status);
      }

      final String fileName = file.uri.pathSegments.isNotEmpty
          ? file.uri.pathSegments.last
          : 'upload.bin';
      final String extension = fileName.contains('.')
          ? '.${fileName.split('.').last.toLowerCase()}'
          : '';
      final String contentType = _guessContentType(fileName, extension);

      final Map<String, dynamic>? sign = await signProvider(
        contentType: contentType,
        extension: extension,
        fileName: fileName,
      );
      if (sign == null) {
        const String msg = '获取OSS上传凭证失败';
        onError?.call(taskId, msg);
        return UploadResult.error(message: msg, status: status);
      }

      final String? putUrl = sign['putUrl']?.toString();
      final String? getUrl = sign['getUrl']?.toString();
      final dynamic headersRaw = sign['headers'];
      final Map<String, dynamic> headerMap = headersRaw is Map
          ? Map<String, dynamic>.from(headersRaw)
          : <String, dynamic>{'Content-Type': contentType};
      if (putUrl == null || putUrl.isEmpty || getUrl == null || getUrl.isEmpty) {
        const String msg = 'OSS上传凭证无效';
        onError?.call(taskId, msg);
        return UploadResult.error(message: msg, status: status);
      }

      final String putContentType =
          headerMap['Content-Type']?.toString() ?? contentType;
      final Dio dio = Dio();
      final Response response = await dio.put(
        putUrl,
        data: file.openRead(),
        options: Options(
          headers: <String, dynamic>{
            'Content-Type': putContentType,
            Headers.contentLengthHeader: totalSize,
          },
          contentType: putContentType,
          responseType: ResponseType.plain,
          validateStatus: (code) => code != null && code >= 200 && code < 300,
        ),
        cancelToken: cancelToken,
        onSendProgress: (sent, total) {
          onProgress?.call(taskId!, sent, total > 0 ? total : totalSize);
        },
      );

      if (response.statusCode == null ||
          response.statusCode! < 200 ||
          response.statusCode! >= 300) {
        final String msg = 'OSS直传失败: ${response.statusCode}';
        onError?.call(taskId, msg);
        return UploadResult.error(message: msg, status: status);
      }

      status.uploadedBytes = totalSize;
      status.completed = true;
      await _saveUploadStatus(taskId, status);
      LogUtil().logD(
        tag: TAG,
        msg: 'direct OSS upload success size=$totalSize url=$getUrl',
      );
      return UploadResult.success(
        message: '上传成功',
        status: status,
        uploadUrl: <dynamic>[getUrl],
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e) || cancelToken?.isCancelled == true) {
        onCancel?.call(taskId);
        return UploadResult.cancelled(message: '上传已取消', status: status);
      }
      final String msg = e.message ?? e.toString();
      onError?.call(taskId, msg);
      return UploadResult.error(message: msg, status: status);
    } catch (e) {
      final String msg = e.toString();
      onError?.call(taskId, msg);
      return UploadResult.error(message: msg, status: status);
    }
  }

  String _guessContentType(String fileName, String extension) {
    final String ext = extension.isNotEmpty
        ? extension.toLowerCase()
        : (fileName.contains('.')
            ? '.${fileName.split('.').last.toLowerCase()}'
            : '');
    switch (ext) {
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.png':
        return 'image/png';
      case '.webp':
        return 'image/webp';
      case '.gif':
        return 'image/gif';
      case '.bmp':
        return 'image/bmp';
      case '.heic':
        return 'image/heic';
      case '.heif':
        return 'image/heif';
      case '.pdf':
        return 'application/pdf';
      default:
        return 'application/octet-stream';
    }
  }
}

