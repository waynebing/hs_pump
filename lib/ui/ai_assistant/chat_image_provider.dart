import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

const int chatThumbnailCacheDimension = 384;

ImageProvider<Object> buildChatImageProvider(String url) {
  return CachedNetworkImageProvider(url);
}

ImageProvider<Object> buildChatThumbnailImageProvider(String url) {
  return ResizeImage(
    buildChatImageProvider(url),
    width: chatThumbnailCacheDimension,
    height: chatThumbnailCacheDimension,
    policy: ResizeImagePolicy.fit,
  );
}
