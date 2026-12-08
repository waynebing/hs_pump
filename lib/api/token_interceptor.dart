import 'dart:async';

import 'package:dio/dio.dart';
import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/ai_login_coordinator.dart';

class TokenInterceptor extends InterceptorsWrapper {
  String? token;

  @override
  Future onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    await getAuthorization();

    if (token != null && token!.isNotEmpty) {
      options.headers['ecare-token'] = token.toString();
    }
    return super.onRequest(options, handler);
  }

  @override
  Future onResponse(
      Response response, ResponseInterceptorHandler handler) async {
    return super.onResponse(response, handler);
  }

  Future getAuthorization() async {
    // token = await LocalStorage.get(LocalStorageKey.TOKEN_KEY);
    //token写死
    token = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJkYXRhIjpbeyJ1c2VyIjoiZWNhcmUifV0sImlhdCI6MTc1OTA1OTAzMCwiZXhwIjoxOTE2NzU1MTk5LCJhdWQiOiIiLCJpc3MiOiJoZXNpY2FyZSIsInN1YiI6IiJ9.CqWMJhUkNbKUTLCssFz9HZbeVKUNw1tfMv7H2CqHlHE';
  }

}

class AITokenInterceptor extends InterceptorsWrapper {
  static const INVALID_CODE = 401;
  String? token;
  Completer<void>? _completer;

  @override
  Future onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if(_completer != null && !options.path.contains(CommonNetUrl.aiLogin)) {
      await _completer?.future;
    }
    await getAuthorization();
    if (token != null && token!.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer ${token.toString()}';
    }
    return super.onRequest(options, handler);
  }

  @override
  Future onResponse(Response response, ResponseInterceptorHandler handler) async {
    return super.onResponse(response, handler);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if(err.response?.statusCode == INVALID_CODE) {
      await LocalStorage.save(LocalStorageKey.AI_TOKEN_KEY,'');
      //token过期,重新获取
      if(_completer != null) {
        await _completer?.future;
      } else {
        _completer = Completer<void>();
        try {
          await tokenRefresh();
          await getAuthorization();
        } catch(e) {
          LogUtil().logD(tag: 'AITokenInterceptor', msg: 'tokenRefresh error = ${e.toString()}');
        } finally {
          _completer?.complete();
          _completer = null;
        }
        if (token != null && token!.isNotEmpty) {
          final options = err.requestOptions;
          options.headers['Authorization'] = 'Bearer ${token.toString()}';
          try {
            final cloneResp = await HttpManager().getDio(HttpManager.baseAIDioKey).fetch(options);
            return handler.resolve(cloneResp);
          } catch (e) {
            return handler.reject(e as DioException);
          }
        }
      }
    }
    return handler.next(err);
  }

  Future<String> tokenRefresh() async {
    final bool ok = await AiLoginCoordinator.instance
        .ensureAiLoggedIn(forceRefresh: true);
    if (ok) {
      return await LocalStorage.get(LocalStorageKey.AI_TOKEN_KEY) ?? '';
    }
    return '';
  }

  Future getAuthorization() async {
    token = await LocalStorage.get(LocalStorageKey.AI_TOKEN_KEY);
    // token = 'eyJhbGciOiJSUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIzZWIwZjZmMS1hZWMyLTQyNmItYjVhYi0zYTYzMmNiZjc5YmIiLCJuYW1lIjoiMTg1MTI4MjU4OTUiLCJleHAiOjE3NzE0Njk1ODEsInJvbGVzIjpbIm5vcm1hbF91c2VyIl0sImlhdCI6MTc2ODg3NzU4MX0.NR3kk-tVyakmuyxBRwfXLliOec8mCyhVTzmJts3Vwu6KLGrSmImJwzpmEUrWf6ShPimYQytEe1B5pp_FnnhsrRxXae4nU1qMiSBuJ2CTdNMg1TrtqJBBXt18qs1oOhOBjtNHSZai2NxFKHKqL7RjWwhnFJKUBDyhhk4o5po32mqpVhMHGiT8afA4qfT_Ublh2vXtr5tUSOFONNdDX6j3MCkpyJIGm4KjS7DowbYx9I2bLKQnkrdhacGhA6VQ8fv5biXqofLgg-uEO2MyvDO6GNAgByQGMwAOgb-F7bAym5-RmolJxBf1XbjgbyWJzF4dRkI1hD6_nkhltZu1SRUoQQ';
  }
}