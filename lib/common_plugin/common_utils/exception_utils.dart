import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'package:dio/dio.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:flutter/foundation.dart';

class ExceptionUtils {
  ///异常上报
  static void postException<T>(
      {required T Function() callback,
      Function(Object error, StackTrace stack)? errorCallback}) {
    FlutterError.onError = (details) {
      Zone.current.handleUncaughtError(details.exception, details.stack!);
    };

    Isolate.current.addErrorListener(RawReceivePort((dynamic pair) {
      var isolateError = pair as List<dynamic>;
      var _error = isolateError.first;
      var _stackTrace = isolateError.last;
      Zone.current.handleUncaughtError(_error, _stackTrace);
    }).sendPort);

    runZonedGuarded(
      () {
        callback.call();
      },
      (error, stack) {
        print("=====$error");
        errorCallback?.call(error, stack);
      },
    );
  }

  /// 将 Dio/底层网络异常映射为对用户可读的提示，避免笼统的「未知错误」。
  static String dioError(e) {
    if (e is! DioException) {
      return ConstantString.KNOWN_ERROR;
    }

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return ConstantString.NET_CONNECT_FAIL;
      case DioExceptionType.badResponse:
        return ConstantString.PAGE_ERROR;
      case DioExceptionType.cancel:
        // 主动取消不提示用户
        return '';
      case DioExceptionType.connectionError:
        // DNS 失败、断网、连接被拒等（Dio 5+）
        return _messageFromInnerError(e.error) ??
            ConstantString.NET_CONNECT_EXCEPTION;
      case DioExceptionType.badCertificate:
        return ConstantString.PAGE_ERROR;
      case DioExceptionType.unknown:
        return _messageFromInnerError(e.error) ??
            ConstantString.NET_CONNECT_EXCEPTION;
    }
  }

  /// 从 SocketException / HandshakeException 等推断文案；无法识别时返回 null。
  static String? _messageFromInnerError(Object? error) {
    if (error == null) return null;

    if (error is SocketException) {
      final String detail =
          '${error.message} ${error.osError?.message ?? ''}'.toLowerCase();
      // DNS / 无网 / 不可达 → 引导检查本地网络
      if (detail.contains('failed host lookup') ||
          detail.contains('network is unreachable') ||
          detail.contains('no address associated') ||
          detail.contains('network unreachable') ||
          detail.contains('no route to host')) {
        return ConstantString.NET_CONNECT_EXCEPTION;
      }
      // 对端拒绝、复位、中断 → 服务器侧或链路不稳
      return ConstantString.PAGE_ERROR;
    }

    if (error is HandshakeException || error is HttpException) {
      return ConstantString.PAGE_ERROR;
    }

    final String text = error.toString().toLowerCase();
    if (text.contains('failed host lookup') ||
        text.contains('network is unreachable') ||
        text.contains('socketexception') ||
        text.contains('connection errored') ||
        text.contains('connection abort') ||
        text.contains('connection reset')) {
      return ConstantString.NET_CONNECT_EXCEPTION;
    }

    return null;
  }
}
