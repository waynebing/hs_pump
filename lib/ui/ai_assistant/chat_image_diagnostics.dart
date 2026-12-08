import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:ecare_health_flutter/appconfig.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/chat_image_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

typedef ChatImageLogWriter = void Function(String message);

bool get chatImageDiagnosticsEnabled => _diagnosticsEnabled;

void logChatImagePerformance(String message) {
  if (!chatImageDiagnosticsEnabled) return;
  LogUtil().logD(tag: 'ChatImagePerf', msg: message);
}

class ChatImageLogIdentity {
  const ChatImageLogIdentity({
    required this.imageId,
    required this.host,
    required this.fileName,
  });

  factory ChatImageLogIdentity.fromUrl(String url) {
    final Uri? uri = Uri.tryParse(url);
    final String host = _safeLogField(uri?.host ?? 'invalid');
    final String decodedPath = Uri.decodeComponent(uri?.path ?? '');
    final List<String> pathSegments = decodedPath
        .split('/')
        .where((String segment) => segment.isNotEmpty)
        .toList();
    final String fileName = _safeLogField(
      pathSegments.isEmpty ? 'unknown' : pathSegments.last,
    );
    final String cacheIdentity = uri == null
        ? url.split('?').first.split('#').first
        : '${uri.scheme}://${uri.host}${uri.path}';

    return ChatImageLogIdentity(
      imageId: _fnv1a32(cacheIdentity),
      host: host,
      fileName: fileName,
    );
  }

  final String imageId;
  final String host;
  final String fileName;

  String get fields => 'imageId=$imageId host=$host file=$fileName';
}

class ChatImageLoadTrace {
  ChatImageLoadTrace({
    required String url,
    required this.location,
    bool? enabled,
    ChatImageLogWriter? logger,
    ChatImageLogWriter? errorLogger,
  })  : identity = ChatImageLogIdentity.fromUrl(url),
        _url = url,
        _enabled = enabled ?? _diagnosticsEnabled,
        _logger = logger ?? _defaultDebugLogger,
        _errorLogger = errorLogger ?? _defaultErrorLogger {
    _stopwatch.start();
    _log('event=load_start');
  }

  factory ChatImageLoadTrace.forTest({
    required String url,
    required String location,
    required ChatImageLogWriter logger,
  }) {
    return ChatImageLoadTrace(
      url: url,
      location: location,
      enabled: true,
      logger: logger,
      errorLogger: logger,
    );
  }

  final String location;
  final ChatImageLogIdentity identity;
  final String _url;
  final bool _enabled;
  final ChatImageLogWriter _logger;
  final ChatImageLogWriter _errorLogger;
  final Stopwatch _stopwatch = Stopwatch();

  bool _downloadStarted = false;
  bool _downloadCompleted = false;
  bool _firstFrameRendered = false;
  bool _failed = false;
  bool _disposed = false;
  int _lastLoadedBytes = 0;
  int? _totalBytes;

  Future<void> inspectCache(ImageProvider<Object> provider) async {
    if (!_enabled || _disposed) return;
    try {
      final ImageCacheStatus? memoryStatus = await provider.obtainCacheStatus(
        configuration: ImageConfiguration.empty,
      );
      final FileInfo? diskInfo = await CachedNetworkImageProvider
          .defaultCacheManager
          .getFileFromCache(_url, ignoreMemCache: true);
      final int diskBytes =
          diskInfo == null ? -1 : await diskInfo.file.length();
      if (_disposed) return;
      _log(
        'event=cache_lookup memory=${_memoryCacheState(memoryStatus)} '
        'disk=${diskInfo == null ? 'miss' : 'hit'} '
        'valid=${diskInfo?.validTill.isAfter(DateTime.now()) ?? false} '
        'bytes=$diskBytes',
      );
    } catch (error) {
      if (_disposed) return;
      _log('event=cache_lookup_failed errorType=${error.runtimeType}');
    }
  }

  void onDownloadProgress({required int loaded, int? total}) {
    if (!_enabled || _failed) return;
    _lastLoadedBytes = loaded;
    _totalBytes = total;
    if (!_downloadStarted) {
      _downloadStarted = true;
      _log(
        'event=download_first_byte loaded=$loaded total=${total ?? -1}',
      );
    }
    if (!_downloadCompleted && total != null && loaded >= total) {
      _downloadCompleted = true;
      _log('event=download_bytes_complete bytes=$loaded');
    }
  }

  void onFirstFrame({required bool synchronouslyLoaded}) {
    if (!_enabled || _failed || _firstFrameRendered) return;
    _firstFrameRendered = true;
    _log(
      'event=first_frame synchronous=$synchronouslyLoaded '
      'networkProgress=$_downloadStarted loaded=$_lastLoadedBytes '
      'total=${_totalBytes ?? -1}',
    );
  }

  void onError(Object error) {
    if (!_enabled || _failed) return;
    _failed = true;
    _errorLogger(
      '${_eventPrefix('image_error')} errorType=${error.runtimeType}',
    );
  }

  void dispose() {
    if (_disposed) return;
    if (_enabled && !_failed && !_firstFrameRendered) {
      _log('event=disposed_before_first_frame');
    }
    _disposed = true;
  }

  void _log(String eventFields) {
    if (!_enabled) return;
    _logger(
        '${_baseFields()} $eventFields elapsedMs=${_stopwatch.elapsedMilliseconds}');
  }

  String _eventPrefix(String event) =>
      '${_baseFields()} event=$event elapsedMs=${_stopwatch.elapsedMilliseconds}';

  String _baseFields() => '${identity.fields} location=$location';
}

class ChatImageThumbnail extends StatefulWidget {
  const ChatImageThumbnail({
    super.key,
    required this.url,
    required this.width,
    required this.height,
    required this.borderRadius,
    this.location = 'history_thumbnail',
    this.fit = BoxFit.cover,
  });

  final String url;
  final double width;
  final double height;
  final BorderRadius borderRadius;
  final String location;
  final BoxFit fit;

  @override
  State<ChatImageThumbnail> createState() => _ChatImageThumbnailState();
}

class _ChatImageThumbnailState extends State<ChatImageThumbnail> {
  late ImageProvider<Object> _provider;
  late ChatImageLoadTrace _trace;

  @override
  void initState() {
    super.initState();
    _initializeLoad();
  }

  @override
  void didUpdateWidget(ChatImageThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url || oldWidget.location != widget.location) {
      _trace.dispose();
      _initializeLoad();
    }
  }

  void _initializeLoad() {
    _provider = buildChatThumbnailImageProvider(widget.url);
    _trace = ChatImageLoadTrace(
      url: widget.url,
      location: widget.location,
    );
    unawaited(_trace.inspectCache(_provider));
  }

  @override
  void dispose() {
    _trace.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: Image(
        image: _provider,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        gaplessPlayback: true,
        frameBuilder: (
          BuildContext context,
          Widget child,
          int? frame,
          bool wasSynchronouslyLoaded,
        ) {
          if (frame != null) {
            _trace.onFirstFrame(
              synchronouslyLoaded: wasSynchronouslyLoaded,
            );
          }
          return child;
        },
        loadingBuilder: (
          BuildContext context,
          Widget child,
          ImageChunkEvent? loadingProgress,
        ) {
          if (loadingProgress != null) {
            _trace.onDownloadProgress(
              loaded: loadingProgress.cumulativeBytesLoaded,
              total: loadingProgress.expectedTotalBytes,
            );
          }
          return child;
        },
        errorBuilder: (
          BuildContext context,
          Object error,
          StackTrace? stackTrace,
        ) {
          _trace.onError(error);
          return SizedBox(width: widget.width, height: widget.height);
        },
      ),
    );
  }
}

bool get _diagnosticsEnabled =>
    AppConfig.env == Env.DEV || AppConfig.env == Env.TEST;

void _defaultDebugLogger(String message) {
  logChatImagePerformance(message);
}

void _defaultErrorLogger(String message) {
  LogUtil().logE(tag: 'ChatImagePerf', msg: message);
}

String _safeLogField(String value) {
  final String normalized = value.trim().replaceAll(RegExp(r'[\s=]+'), '_');
  if (normalized.isEmpty) return 'unknown';
  return normalized.length <= 96 ? normalized : normalized.substring(0, 96);
}

String _fnv1a32(String value) {
  int hash = 0x811c9dc5;
  for (final int byte in value.codeUnits) {
    hash ^= byte;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

String _memoryCacheState(ImageCacheStatus? status) {
  if (status == null || status.untracked) return 'miss';
  if (status.pending) return 'pending';
  if (status.keepAlive) return 'keepAlive';
  if (status.live) return 'live';
  return 'unknown';
}
