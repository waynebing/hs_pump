import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/appconfig.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

class CustomLogInterceptor extends InterceptorsWrapper {
  static final String TAG = "NetRequest";

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    LogUtil().logD(tag: TAG, msg: 'url = ${options.uri.toString()}');
    if (options.data != null) {
      String dataStr;
      try {
        if (options.data is FormData) {
          dataStr = _formatFormData(options.data as FormData);
        } else {
          dataStr = jsonEncode(options.data);
        }
      } catch (e) {
        dataStr = options.data.toString();
      }
      if(options.path.contains(CommonNetUrl.uploadCgmData)
          || options.path.contains(CommonNetUrl.aiUploadGluData)
          || options.path.contains(CommonNetUrl.aiSavePumpExecution)
          || options.path.contains(CommonNetUrl.aiSavePumpPresetValue)
          || options.path.contains(CommonNetUrl.savePumpPresetValue)
          || options.path.contains(CommonNetUrl.savePumpExecution)) {
        print('$TAG, params = ${jsonEncode(options.data)}');
      } else {
        LogUtil().logD(tag: TAG, msg: 'request params:$dataStr');
      }
    }
    super.onRequest(options, handler);
  }

  String _formatFormData(FormData formData) {
    if (formData.fields.isEmpty && formData.files.isEmpty) {
      return '{}';
    }

    final Map<String, dynamic> result = {};

    // 处理普通字段
    for (var field in formData.fields) {
      result[field.key] = field.value;
    }

    // 处理文件字段
    for (var file in formData.files) {
      result[file.key] = '<File: ${file.value.filename}, Size: ${file.value.length} bytes>';
    }

    return jsonEncode(result);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (response.requestOptions.path.contains(CommonNetUrl.aiHistoryDialogue)) {
      super.onResponse(response, handler);
      return;
    }
    if (response.requestOptions.path.contains(CommonNetUrl.downloadCgmData)
        || response.requestOptions.path.contains(CommonNetUrl.cgmDatalist)
        || response.requestOptions.path.contains(CommonNetUrl.bloodGlucoseList)
        || response.requestOptions.path.contains(CommonNetUrl.aiSendMessage)
        || response.requestOptions.path.contains(CommonNetUrl.cgmDatalist)
        || response.requestOptions.path.contains(CommonNetUrl.getConfig)) {
      print('$TAG, response = ${response}\n');
    } else {
      if (AppConfig.env == Env.TEST || AppConfig.env == Env.DEV) {
        LogUtil().logD(tag: TAG, msg: 'response = ${response}\n');
      } else {
        print('$TAG, response = ${response}\n');
      }
    }
    super.onResponse(response, handler);
  }

  @override
  void onError(DioError e, ErrorInterceptorHandler handler) {
    LogUtil().logD(tag: TAG, msg: 'error response, type = ${e.type}, message = ${e.message}, error = ${e.error}, stackTrace = ${e.stackTrace}',);
    super.onError(e, handler);
  }
}
