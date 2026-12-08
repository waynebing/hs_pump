import 'package:dio/dio.dart';

class UploadFileEntity {
  String? filePath;
  String? url;
  String? type;
  String? name;
  String? taskId;
  //上传状态 1:上传中 2:上传成功 3:上传失败
  int? status;
  CancelToken? cancelToken;
}