import 'dart:ui';

import 'package:dio/dio.dart';

// 上传任务类
class UploadTask {
  final String taskId;
  final String url;
  final String filePath;
  final UploadStatus status;
  final int chunkSize;
  final Function(String,int,int)? onProgress;
  final CancelToken? cancelToken;
  final Map<String, dynamic>? additionalParams;
  final String baseKey;
  final Function(String)? onCancel; // 取消回调
  final Function(String, String)? onError; // 错误回调

  UploadTask({
    required this.taskId,
    required this.url,
    required this.filePath,
    required this.status,
    required this.chunkSize,
    this.onProgress,
    this.cancelToken,
    this.additionalParams,
    required this.baseKey,
    this.onCancel,
    this.onError,
  });
}

// 上传状态类
class UploadStatus {
  final String taskId;
  final String filePath;
  final int totalSize;
  int uploadedBytes;
  final List<UploadChunkInfo> chunks;
  final int chunkSize;
  bool completed;

  UploadStatus({
    required this.taskId,
    required this.filePath,
    required this.totalSize,
    required this.uploadedBytes,
    required this.chunks,
    required this.chunkSize,
    required this.completed,
  });

  Map<String, dynamic> toJson() => {
    'taskId': taskId,
    'filePath': filePath,
    'totalSize': totalSize,
    'uploadedBytes': uploadedBytes,
    'chunks': chunks.map((c) => c.toJson()).toList(),
    'chunkSize': chunkSize,
    'completed': completed,
  };

  factory UploadStatus.fromJson(Map<String, dynamic> json) => UploadStatus(
    taskId: json['taskId'],
    filePath: json['filePath'],
    totalSize: json['totalSize'],
    uploadedBytes: json['uploadedBytes'] ?? 0,
    chunks: (json['chunks'] as List).map((c) => UploadChunkInfo.fromJson(c)).toList(),
    chunkSize: json['chunkSize'],
    completed: json['completed'] ?? false,
  );

  double get progress => totalSize > 0 ? uploadedBytes / totalSize : 0.0;
}

// 上传块信息
class UploadChunkInfo {
  final int offset;
  final int size;
  final bool uploaded;

  UploadChunkInfo({
    required this.offset,
    required this.size,
    required this.uploaded,
  });

  Map<String, dynamic> toJson() => {
    'offset': offset,
    'size': size,
    'uploaded': uploaded,
  };

  factory UploadChunkInfo.fromJson(Map<String, dynamic> json) => UploadChunkInfo(
    offset: json['offset'],
    size: json['size'],
    uploaded: json['uploaded'] ?? false,
  );
}

// 上传结果类
class UploadResult {
  final String type;
  final String message;
  final UploadStatus? status;
  final List<dynamic>? uploadUrl;

  UploadResult._({
    required this.type,
    required this.message,
    this.status,
    this.uploadUrl,
  });

  factory UploadResult.success({required String message, UploadStatus? status, List<dynamic>? uploadUrl}) {
    return UploadResult._(type: 'success', message: message, status: status, uploadUrl: uploadUrl);
  }

  factory UploadResult.error({required String message, UploadStatus? status}) {
    return UploadResult._(type: 'error', message: message, status: status);
  }

  factory UploadResult.cancelled({required String message, UploadStatus? status}) {
    return UploadResult._(type: 'cancelled', message: message, status: status);
  }

  bool get isSuccess => type == 'success';
  bool get isError => type == 'error';
  bool get isCancelled => type == 'cancelled';
}