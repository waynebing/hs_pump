import 'package:dio/dio.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/exception_utils.dart';
import 'interceptors/log_interceptor.dart';
import 'net_return_code.dart';
import 'result_bean.dart';

enum Method {
  GET,
  POST,
  PUT,
  DELETE,
  UPLOAD,
  DOWNLOAD,
  PATCH,
}

class HttpManager {
  final int TIMEOUT = 15;
  final int AI_TIMEOUT = 60;
  var baseUrl;
  var baseAIUrl;
  var baseInHospitalUrl;
  static const  String baseDioKey = 'hesi_base_dio';
  static const String baseAIDioKey = 'ai_base_dio';
  static const String baseInHospitalDioKey = 'in_hospital_base_dio';
  static final Map<String, Dio> _dioMap = {};

  static final HttpManager _singleton = HttpManager._init();

  static HttpManager _getInstance() {
    return _singleton;
  }

  factory HttpManager() {
    return _getInstance();
  }

  HttpManager._init();

  ///初始化一次
  void setInterceptors(Interceptor interceptor, {String baseKey = baseDioKey}){
    if (_dioMap.isNotEmpty) {
      var _dio = getDio(baseKey);
      _dio.interceptors.add(interceptor);
    }
  }

  void setBaseUrl(String baseUrl, {String baseKey = baseDioKey}) {
    int seconds = TIMEOUT;
    if(baseKey == baseDioKey) {
      this.baseUrl = baseUrl;
    } else if(baseKey == baseAIDioKey) {
      baseAIUrl = baseUrl;
      seconds = AI_TIMEOUT;
    } else if (baseKey == baseInHospitalDioKey) {
      baseInHospitalUrl = baseUrl;
    }
    var dio = Dio(BaseOptions(
      connectTimeout: Duration(seconds: seconds),
      sendTimeout: Duration(seconds: seconds),
      receiveTimeout: Duration(seconds: seconds),
      headers: {
        'content-Type': 'application/json',
      },
    ));
    // if (Config.isDebug()) {
    dio.interceptors.add(CustomLogInterceptor());
    // }
    _dioMap[baseKey] = dio;
  }

  Dio getDio(String baseKey) {
    if (_dioMap.containsKey(baseKey)) {
      return _dioMap[baseKey]!;
    } else {
      int seconds = TIMEOUT;
      if(baseKey == baseDioKey) {
        seconds = TIMEOUT;
      } else if(baseKey == baseAIDioKey) {
        seconds = AI_TIMEOUT;
      }
      final dio = Dio(BaseOptions(
        connectTimeout: Duration(seconds: seconds),
        sendTimeout: Duration(seconds: seconds),
        receiveTimeout: Duration(seconds: seconds),
        headers: {
          'content-Type': 'application/json',
        },
      ));
      dio.interceptors.add(CustomLogInterceptor());
      _dioMap[baseKey] = dio;
      return dio;
    }
  }

  Future get(url, {params,cancelToken,String baseKey = baseDioKey}) async {
    return await _request(url, params, Method.GET,cancelToken: cancelToken,baseKey: baseKey);
  }

  Future post(url, {params,cancelToken,String baseKey = baseDioKey,option}) async {
    return await _request(url, params, Method.POST, cancelToken: cancelToken,baseKey: baseKey, option: option);
  }

  Future put(url, {params,cancelToken,String baseKey = baseDioKey}) async {
    return await _request(url, params, Method.PUT,cancelToken: cancelToken,baseKey: baseKey);
  }

  Future delete(url, {params,cancelToken,String baseKey = baseDioKey}) async {
    return await _request(url, params, Method.DELETE,cancelToken: cancelToken,baseKey: baseKey);
  }

  Future download(url, { required fullUrl,params, option, downLoadPath,onReceiveProgress,cancelToken,String baseKey = baseDioKey}) async {
    return await _request(url, params, Method.DOWNLOAD,option: option,
        downLoadPath: downLoadPath, fullUrl: fullUrl,onReceiveProgress: onReceiveProgress,cancelToken: cancelToken,baseKey: baseKey);
  }

  Future upload(url, {params, formData,cancelToken,ProgressCallback? onUploadProgress,String baseKey = baseDioKey}) async {
    return await _request(url, params, Method.UPLOAD, formData: formData,
        cancelToken: cancelToken,baseKey: baseKey,onUploadProgress: onUploadProgress,
        option: Options(contentType: 'multipart/form-data'));
  }

  Future patch(url, {params,cancelToken,String baseKey = baseDioKey}) async {
    return await _request(url, params, Method.PATCH,cancelToken: cancelToken,baseKey: baseKey);
  }

  Future _request(url, params, Method method,
      {Map<String, String>? headers,
      Options? option,
      FormData? formData,
      ProgressCallback? onReceiveProgress,
      ProgressCallback? onUploadProgress,
      String? downLoadPath,
      CancelToken? cancelToken,
      bool fullUrl = false, String baseKey = baseDioKey}) async {
    try {
      var _dio = getDio(baseKey);

      if (!fullUrl) {
        if(baseKey == baseAIDioKey) {
          url = baseAIUrl + url;
        } else if (baseKey == baseInHospitalDioKey) {
          url = baseInHospitalUrl + url;
        } else {
          url = baseUrl + url;
        }
      }

      late Response response;

      switch (method) {
        case Method.GET:
          {
            if (params != null) {
              response = await _dio.get(url, queryParameters: params,cancelToken: cancelToken);
            } else {
              response = await _dio.get(url,cancelToken: cancelToken);
            }
          }
          break;
        case Method.POST:
          if (formData == null) {
            response = await _dio.post(url, data: params,cancelToken: cancelToken);
          } else {
            response = await _dio.post(url, data: formData,cancelToken: cancelToken);
          }
          break;
        case Method.PUT:
          if (formData == null) {
            response = await _dio.put(url, data: params,cancelToken: cancelToken);
          } else {
            response = await _dio.put(url, data: formData,cancelToken: cancelToken);
          }
          break;
        case Method.DELETE:
          if (formData == null) {
            response = await _dio.delete(url, data: params,cancelToken: cancelToken);
          } else {
            response = await _dio.delete(url, data: formData,cancelToken: cancelToken);
          }
          break;
        case Method.UPLOAD:
          response = await _dio.post(url, data: formData,onSendProgress: onUploadProgress,cancelToken: cancelToken, options: option);
          break;
        case Method.DOWNLOAD:
          response = await _dio.download(url, downLoadPath,data: params,options: option,onReceiveProgress:onReceiveProgress,cancelToken: cancelToken);
          break;
        case Method.PATCH:
          if (formData == null) {
            response = await _dio.patch(url, data: params,cancelToken: cancelToken);
          } else {
            response = await _dio.patch(url, data: formData,cancelToken: cancelToken);
          }
          break;
      }
      if(baseKey == baseAIDioKey) {
        return await handlerAIResponseData(response, method);
      } else {
        return await handlerResponseData(response, method);
      }
    } catch (e) {
      return ResultBean(RETURN_FAILED_STATUS,'-1001',ExceptionUtils.dioError(e));
    }
  }

  Future<ResultBean> handlerResponseData(
      Response response, Method method) async {
    String? status;
    String? code;
    String? message;
    var content;

    if (response.statusCode == 200) {
      if (method == Method.DOWNLOAD) {
        status = RETURN_SUCCESS_STATUS;
        message = '下载成功';
      } else {
        status = response.data['status'];
        code = response.data['code'];
        message = response.data['message'];

        if (response.data['status'] == RETURN_SUCCESS_STATUS) {
          content = response.data['content'];
        }
      }
    } else {
      code = '${response.statusCode}';
      if (method == Method.DOWNLOAD) {
        message = '下载失败';
      } else {
        message = '服务器异常----------->状态码为: ${response.statusCode}';
      }
    }
    return ResultBean(status,code,message,content: content);
  }

  Future<ResultBean> handlerAIResponseData(
      Response response, Method method) async {
    String? status;
    String? code;
    String? message;
    var content;

    if (response.statusCode == 200) {
      if (method == Method.DOWNLOAD) {
        status = RETURN_SUCCESS_STATUS;
        message = '下载成功';
      } else {
        status = RETURN_SUCCESS_STATUS;
        code = '${response.statusCode}';
        message = '请求成功';
        content = response.data;
      }
    } else {
      code = '${response.statusCode}';
      status = '${response.statusCode}';
      if (method == Method.DOWNLOAD) {
        message = '下载失败';
      } else {
        message = '服务器异常----------->状态码为: ${response.statusCode}';
      }
    }
    return ResultBean(status,code,message,content: content);
  }
}
