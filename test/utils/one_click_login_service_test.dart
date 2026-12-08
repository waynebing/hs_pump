import 'dart:async';
import 'dart:convert';

import 'package:ecare_health_flutter/utils/one_click_login_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late StreamController<void> pages;
  late Completer<String> token;
  late OneClickLoginService service;
  late int requests;
  late int closes;

  setUp(() {
    pages = StreamController<void>.broadcast(sync: true);
    token = Completer<String>();
    requests = 0;
    closes = 0;
    service = OneClickLoginService(
      requestToken: () {
        requests++;
        return token.future;
      },
      authPageShown: pages.stream,
      closeAuthPage: () async {
        closes++;
      },
      timeout: const Duration(milliseconds: 50),
    );
  });

  tearDown(() => pages.close());

  test('授权页打开后不再超时，重复点击只取号一次', () async {
    var shown = 0;
    final first = service.authenticate(onAuthPageShown: () {
      shown++;
    });
    final second = service.authenticate();
    expect(identical(first, second), isTrue);
    await Future<void>.delayed(Duration.zero);
    pages.add(null);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(shown, 1);
    expect(closes, 0);
    token.complete(jsonEncode({
      'code': '600000',
      'data': jsonEncode({'token': 'test-token'}),
    }));
    await Future<void>.delayed(Duration.zero);
    final result = await first;
    expect(result.status, OneClickLoginStatus.success);
    expect(result.token, 'test-token');
    expect(requests, 1);
  });

  for (final code in ['700000', '700010', '700011']) {
    test('取消 $code 不进入验证码登录', () async {
      final pending = service.authenticate();
      await Future<void>.delayed(Duration.zero);
      token.complete(jsonEncode({'code': code}));
      await Future<void>.delayed(Duration.zero);
      expect((await pending).status, OneClickLoginStatus.cancelled);
    });
  }

  for (final response in [
    'invalid json',
    'null',
    '{"code":"600000","data":{"token":""}}',
    '{"code":"600000","data":"invalid json"}',
    '{"code":"700001"}',
    '{"code":"600007"}',
  ]) {
    test('失败或非法响应安全回退：$response', () async {
      final pending = service.authenticate();
      await Future<void>.delayed(Duration.zero);
      token.complete(response);
      await Future<void>.delayed(Duration.zero);
      expect((await pending).status, OneClickLoginStatus.fallback);
    });
  }

  test('通道异常回退，下一次点击可以重试', () async {
    final pending = service.authenticate();
    await Future<void>.delayed(Duration.zero);
    token.completeError(StateError('channel unavailable'));
    await Future<void>.delayed(Duration.zero);
    expect((await pending).status, OneClickLoginStatus.fallback);
    token = Completer<String>();
    final retry = service.authenticate();
    await Future<void>.delayed(Duration.zero);
    token.complete('{"code":"600000","data":{"token":"retry"}}');
    await Future<void>.delayed(Duration.zero);
    expect((await retry).token, 'retry');
    expect(requests, 2);
  });

  test('授权页拉起超时则关闭认证，忽略迟到结果', () async {
    final pending = service.authenticate();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect((await pending).status, OneClickLoginStatus.fallback);
    expect(closes, 1);
    token.complete('{"code":"600000","data":{"token":"late"}}');
    await Future<void>.delayed(Duration.zero);
    expect((await pending).status, OneClickLoginStatus.fallback);
  });
}
