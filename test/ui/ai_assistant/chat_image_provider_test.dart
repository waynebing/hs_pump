import 'package:cached_network_image/cached_network_image.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/chat_image_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const imageUrl = 'https://example.com/chat-image.png';

  test('聊天原图使用持久缓存 Provider', () {
    final ImageProvider<Object> provider = buildChatImageProvider(imageUrl);

    expect(provider, isA<CachedNetworkImageProvider>());
    expect((provider as CachedNetworkImageProvider).url, imageUrl);
  });

  test('聊天缩略图限制解码尺寸并复用底层缓存 Provider', () {
    final ImageProvider<Object> provider =
        buildChatThumbnailImageProvider(imageUrl);

    expect(provider, isA<ResizeImage>());
    final ResizeImage resized = provider as ResizeImage;
    expect(resized.width, chatThumbnailCacheDimension);
    expect(resized.height, chatThumbnailCacheDimension);
    expect(resized.policy, ResizeImagePolicy.fit);
    expect(resized.imageProvider, isA<CachedNetworkImageProvider>());
    expect(
      (resized.imageProvider as CachedNetworkImageProvider).url,
      imageUrl,
    );
  });
}
