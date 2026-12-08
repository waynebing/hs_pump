import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

class InHospitalTokenInterceptor extends InterceptorsWrapper {
  static const String _tag = 'InHospitalTokenInterceptor';

  static const String _token = 'app89dept7sK2pR5zG1x';
  static const String _secretKey = 'P7xQ2mK9vL4sT8zN6aY3dF5gH1jW0cRb';
  static final AesGcm _aesGcm = AesGcm.with256bits();
  static final Random _random = Random.secure();

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    options.headers.addAll(await _buildHeaders());
    final requestLog = 'request ${options.method} ${options.uri}\n'
        'headers: ${options.headers}\n'
        'queryParameters: ${options.queryParameters}\n'
        'data: ${options.data}';
    // LogUtil 仅在 TEST/DEV 打印控制台，这里用 print 保证 FORMAL 调试时也能在 logcat 看到
    print('$_tag, $requestLog');
    LogUtil().logD(tag: _tag, msg: requestLog);
    handler.next(options);
  }

  static Future<Map<String, String>> _buildHeaders() async {
    final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
    final plainText = '$_token|$timestamp';
    final nonce = List<int>.generate(12, (_) => _random.nextInt(256));
    final secretBox = await _aesGcm.encrypt(
      utf8.encode(plainText),
      secretKey: SecretKey(utf8.encode(_secretKey)),
      nonce: nonce,
    );

    final encryptedData = base64Encode([
      ...secretBox.nonce,
      ...secretBox.cipherText,
      ...secretBox.mac.bytes,
    ]);

    return {
      'x-auth-token': encryptedData,
      'X-Timestamp': timestamp,
    };
  }
}
