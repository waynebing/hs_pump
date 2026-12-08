import 'package:ecare_health_flutter/ui/ai_assistant/chat_image_diagnostics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('OSS 图片日志不包含签名参数和用户目录', () {
    final ChatImageLogIdentity identity = ChatImageLogIdentity.fromUrl(
      'https://bucket.oss-cn-beijing.aliyuncs.com/'
      'prod/users/user-1/image.png?OSSAccessKeyId=id&Signature=secret',
    );

    expect(
      identity.fields,
      contains('host=bucket.oss-cn-beijing.aliyuncs.com'),
    );
    expect(identity.fields, contains('file=image.png'));
    expect(identity.fields, isNot(contains('OSSAccessKeyId')));
    expect(identity.fields, isNot(contains('Signature')));
    expect(identity.fields, isNot(contains('user-1')));
  });

  test('下载和首帧事件只记录一次', () {
    final List<String> messages = <String>[];
    final ChatImageLoadTrace trace = ChatImageLoadTrace.forTest(
      url: 'https://example.com/image.png',
      location: 'history_thumbnail',
      logger: messages.add,
    );

    trace.onDownloadProgress(loaded: 10, total: 100);
    trace.onDownloadProgress(loaded: 20, total: 100);
    trace.onFirstFrame(synchronouslyLoaded: false);
    trace.onFirstFrame(synchronouslyLoaded: false);

    expect(
      messages.where((String item) => item.contains('download_first_byte')),
      hasLength(1),
    );
    expect(
      messages.where((String item) => item.contains('first_frame')),
      hasLength(1),
    );
  });
}
