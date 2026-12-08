import 'dart:async';
import 'dart:convert';
import 'dart:core';
import 'dart:developer';
import 'dart:io'
    show GZipCodec, HttpClient, Platform, WebSocket, WebSocketStatus, CompressionOptions;
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:ecare_health_flutter/utils/permission_utils.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';

// 识别结果回调
typedef ASRResultCallback = void Function(String text);
typedef ASRErrorCallback = void Function(String errorMsg);
typedef ASRCompleteCallback = void Function();

// 协议常量（二进制转十进制，十六进制辅助）
class VolcASRProtocol {
  // 协议版本和头大小
  // 0b0001 → 0x01
  static const int PROTOCOL_VERSION = 1;
  // 0b0001 → 0x01
  static const int DEFAULT_HEADER_SIZE = 1;

  // Message Type
  // 0b0001 → 0x01
  static const int CLIENT_FULL_REQUEST = 1;
  // 0b0010 → 0x02
  static const int CLIENT_AUDIO_ONLY_REQUEST = 2;
  // 0b1001 → 0x09
  static const int SERVER_FULL_RESPONSE = 9;
  // 0b1111 → 0x0F
  static const int SERVER_ERROR_RESPONSE = 15;

  // Message Type Specific Flags
  // 0b0000 → 0x00
  static const int NO_SEQUENCE = 0;
  // 0b0001 → 0x01
  static const int POS_SEQUENCE = 1;
  // 0b0010 → 0x02
  static const int NEG_SEQUENCE = 2;
  // 0b0011 → 0x03
  static const int NEG_WITH_SEQUENCE = 3;

  // Serialization Type
  // 0b0000 → 0x00
  static const int NO_SERIALIZATION = 0;
  // 0b0001 → 0x01
  static const int JSON = 1;

  // Compression Type
  // 0b0001 → 0x01
  static const int GZIP = 1;

  // 音频处理常量
  static const int DEFAULT_SAMPLE_RATE = 16000;
  static const int DEFAULT_BITS = 16;
  static const int DEFAULT_CHANNELS = 1;
  static const int DEFAULT_SEGMENT_DURATION_MS = 200;

  // WebSocket连接配置
  static const Duration WS_PING_INTERVAL = Duration(seconds: 10);
  static const Duration WS_CONNECTION_TIMEOUT = Duration(seconds: 30);
  static const Duration WS_IDLE_TIMEOUT = Duration(seconds: 30);
}

// 响应信息
class AsrResponse {
  int code = 0;
  int event = 0;
  bool isLastPackage = false;
  int payloadSequence = 0;
  int payloadSize = 0;
  String payloadMsg = '';

  @override
  String toString() {
    return 'AsrResponse{code: $code, event: $event, isLastPackage: $isLastPackage, payloadSequence: $payloadSequence, payloadSize: $payloadSize, payloadMsg: $payloadMsg}';
  }
}

// 音频信息数据
class AudioInfo {
  final int sampleRate;
  final int channels;
  final int bitsPerSample;

  AudioInfo({
    required this.sampleRate,
    required this.channels,
    required this.bitsPerSample,
  });

  int calculateSegmentSize(int segmentDurationMs) {
    int sampWidth = bitsPerSample ~/ 8;
    int bytesPerSec = channels * sampWidth * sampleRate;
    int segmentSize = bytesPerSec * segmentDurationMs ~/ 1000;
    print(
        "计算分段大小: 声道数=$channels, 采样宽度=$sampWidth, 采样率=$sampleRate, 分段大小=$segmentSize 字节");
    return segmentSize;
  }
}

class VolcASRManager {
  bool isInited = false;
  WebSocket? ws;
  bool _isWSConnected = false;
  bool get isWSConnected => _isWSConnected;
  set isWSConnected(bool value) {
    _isWSConnected = value;
    print("WebSocket连接状态更新: $value");
  }

  final AudioRecorder audioRecorder = AudioRecorder();
  StreamSubscription<Uint8List>? audioSubscription;
  final Uuid uuid = const Uuid();
  String connectId = "";
  String? serverLogId;

  int _sequence = 0;

  final List<int> _audioBuffer = [];

  /// [stopASR] 每次调用递增，用于作废尚未完成的「先建连再开闸」异步流程。
  int _asrSessionGeneration = 0;

  /// 进页/松手后已建连（仅 WS，尚未发 full client）；长按复用该连接再发 full client。
  /// 注意：不可在预热阶段发 full client——服务端约 8s 无音频会结束会话（45000081）。
  bool _wsPreWarmed = false;
  /// 预热就绪时间戳（仅建连）。
  int _wsPreWarmedAtMs = 0;
  /// 预热 TCP 最长复用时长（僵死连接回收）；不再受服务端 8s 音频超时约束。
  static const int _preWarmMaxAgeMs = 10 * 60 * 1000;
  /// 服务端「等待下一包音频超时」——会话已结束。
  static const int _serverErrWaitingNextPacket = 45000081;
  bool _warmUpInFlight = false;
  Future<bool>? _warmUpFuture;

  /// WebSocket 已发 full client，允许向服务端发送音频分片（此前 PCM 仅写入 [_audioBuffer]）。
  bool _wsPipelineReadyForAudio = false;
  bool _micStreamEnded = false;
  bool _audioEndingSent = false;
  bool _receivedFinalAsrPackage = false;
  bool _onCompleteDispatched = false;
  bool _stopAsrInFlight = false;
  Completer<void>? _finalResponseWaiter;
  static const Duration _finalAsrResponseTimeout = Duration(seconds: 2);
  late AudioInfo _audioInfo;
  late int _audioSegmentSize;

  // 重连相关
  int _retryCount = 0;
  static const int MAX_RETRY_COUNT = 2;

  ASRResultCallback? onResult;
  ASRErrorCallback? onError;
  ASRCompleteCallback? onComplete;

  final String appKey = "6817775055";
  final String accessToken = "P6oXEHVupXtRh30rU-aYmN2p20y3Igvi";
  final String resourceId = "volc.bigasr.sauc.duration";
  final String wsUrl =
      "wss://openspeech.bytedance.com/api/v3/sauc/bigmodel_async";
  final String modelName = "bigmodel";
  final String boostingTableId = "383b6577-b187-4484-a55e-706420035c19";

  VolcASRManager() {
    _audioInfo = AudioInfo(
      sampleRate: VolcASRProtocol.DEFAULT_SAMPLE_RATE,
      channels: VolcASRProtocol.DEFAULT_CHANNELS,
      bitsPerSample: VolcASRProtocol.DEFAULT_BITS,
    );
    _audioSegmentSize = _audioInfo
        .calculateSegmentSize(VolcASRProtocol.DEFAULT_SEGMENT_DURATION_MS);
  }

  /// 仅查询是否已授权（不弹系统权限框）。
  Future<bool> hasMicPermissionGranted() async {
    final status = await Permission.microphone.status;
    if (!status.isGranted) return false;
    try {
      return await audioRecorder.hasPermission();
    } catch (_) {
      return false;
    }
  }

  /// [requestIfDenied] 为 false 时只检查状态，不触发系统授权弹窗。
  Future<bool> checkMicPermission({bool requestIfDenied = true}) async {
    if (!requestIfDenied) {
      return hasMicPermissionGranted();
    }
    final PermissionRequestResult result =
        await PermissionUtils.requestPermissionsWithTip([Permission.microphone]);
    if (result != PermissionRequestResult.granted) {
      return false;
    }
    try {
      return await audioRecorder.hasPermission();
    } catch (_) {
      return false;
    }
  }

  /// 开录前校验麦克风；已授权则不再重复 request。
  Future<bool> ensureReadyForSession() async {
    try {
      if (!await hasMicPermissionGranted()) {
        if (!await checkMicPermission(requestIfDenied: true)) {
          isInited = false;
          return false;
        }
      }
      if (!await audioRecorder.hasPermission()) {
        isInited = false;
        return false;
      }
      isInited = true;
      return true;
    } catch (e, stack) {
      isInited = false;
      print("ensureReadyForSession失败: $e\n$stack");
      return false;
    }
  }

  /// 进页/语音模式：已授权则标记 [isInited] 并校验 [AudioRecorder]。
  Future<void> prepareMicSession() async {
    if (await hasMicPermissionGranted() && await audioRecorder.hasPermission()) {
      isInited = true;
    }
  }

  Future<bool> initASR() async {
    final bool ok = await ensureReadyForSession();
    if (ok) {
      print("初始化ASR成功");
    }
    return ok;
  }

  bool _isWsOpen() =>
      ws != null && isWSConnected && ws!.readyState == WebSocket.open;

  int _preWarmAgeMs() {
    if (!_wsPreWarmed || _wsPreWarmedAtMs <= 0) return -1;
    return DateTime.now().millisecondsSinceEpoch - _wsPreWarmedAtMs;
  }

  /// 仅当预热连接仍打开且未过期时才可复用。
  bool _canReusePreWarmedWs() {
    if (!_wsPreWarmed || !_isWsOpen()) return false;
    final int age = _preWarmAgeMs();
    if (age < 0 || age > _preWarmMaxAgeMs) {
      _invalidatePreWarm();
      return false;
    }
    return true;
  }

  void _invalidatePreWarm() {
    _wsPreWarmed = false;
    _wsPreWarmedAtMs = 0;
  }

  void _markPreWarmReady() {
    _wsPreWarmed = true;
    _wsPreWarmedAtMs = DateTime.now().millisecondsSinceEpoch;
  }

  Future<void> _closeWebSocketSilently() async {
    if (ws == null) {
      isWSConnected = false;
      return;
    }
    try {
      if (ws!.readyState == WebSocket.open) {
        await ws!.close(WebSocketStatus.normalClosure, "正常关闭");
      }
    } catch (e) {
      print("关闭WebSocket异常: $e");
    }
    isWSConnected = false;
    ws = null;
    _sequence = 0;
    _audioBuffer.clear();
    _wsPipelineReadyForAudio = false;
    _invalidatePreWarm();
  }

  /// 仅停麦，不关 WebSocket（用于复用预热连接开录）。
  Future<void> _stopMicOnly() async {
    try {
      if (await audioRecorder.isRecording()) {
        await audioRecorder.stop();
      }
      if (audioSubscription != null) {
        await audioSubscription!.cancel();
        audioSubscription = null;
      }
    } catch (e) {
      print("停止麦克风采集异常: $e");
    }
    _micStreamEnded = false;
    _audioEndingSent = false;
    _audioBuffer.clear();
  }

  /// 进对话页/语音模式/上一轮识别结束后预热：只建 WS，不发 full client。
  /// full client 会启动服务端会话，约 8s 无音频即超时（45000081），导致复用空连接无结果。
  Future<bool> warmUpWebSocketPipeline() async {
    if (_warmUpInFlight && _warmUpFuture != null) {
      return _warmUpFuture!;
    }
    if (_canReusePreWarmedWs()) {
      return true;
    }
    if (_startAsrInFlight) {
      return false;
    }

    _warmUpInFlight = true;
    _warmUpFuture = _warmUpWebSocketPipelineImpl();
    try {
      return await _warmUpFuture!;
    } finally {
      _warmUpInFlight = false;
      _warmUpFuture = null;
    }
  }

  Future<bool> _warmUpWebSocketPipelineImpl() async {
    final int warmToken = _asrSessionGeneration;
    try {
      await _closeWebSocketSilently();
      if (warmToken != _asrSessionGeneration) return false;

      connectId = uuid.v4();
      _sequence = 1;
      serverLogId = null;
      _retryCount = 0;
      _wsPipelineReadyForAudio = false;

      await _connectWSWithRetry(retryCount: MAX_RETRY_COUNT);
      if (warmToken != _asrSessionGeneration || _startAsrInFlight) {
        return false;
      }
      if (!_isWsOpen()) {
        return false;
      }

      // 仅标记 TCP/WS 预热就绪；full client 等到真正开麦后再发。
      _markPreWarmReady();
      return true;
    } catch (e, stack) {
      print("预热ASR WebSocket失败: $e\n$stack");
      _invalidatePreWarm();
      await _closeWebSocketSilently();
      return false;
    }
  }

  bool _startAsrInFlight = false;
  bool _micStreamActive = false;

  bool get isCaptureInFlight => _startAsrInFlight;
  bool get isMicStreamActive => _micStreamActive;

  /// 返回 true 表示麦克风采集流已拉起。
  /// [onMicCapturing] 在 [startStream] 成功或首包 PCM 时调用一次（用于录音 UI，避免未开麦就显示录音态）。
  Future<bool> startASR({
    required ASRResultCallback onResult,
    required ASRErrorCallback onError,
    ASRCompleteCallback? onComplete,
    ValueChanged<double>? onVolumeUpdate,
    VoidCallback? onMicCapturing,
  }) async {
    print('开始语音识别');
    this.onResult = onResult;
    this.onError = onError;
    this.onComplete = onComplete;

    if (_startAsrInFlight) {
      await stopASR(force: true);
    }
    _startAsrInFlight = true;

    bool _micCapturingNotified = false;
    void notifyMicCapturing(String source) {
      if (_micCapturingNotified) return;
      _micCapturingNotified = true;
      onMicCapturing?.call();
    }

    try {
      if (_warmUpInFlight && _warmUpFuture != null) {
        await _warmUpFuture;
      }
      _retryCount = 0;
      await _stopMicOnly();

      final bool reusePreWarmedWs = _canReusePreWarmedWs();
      int sessionToken = _asrSessionGeneration;
      if (!reusePreWarmedWs) {
        _asrSessionGeneration++;
        sessionToken = _asrSessionGeneration;
        _invalidatePreWarm();
        await _closeWebSocketSilently();
        connectId = uuid.v4();
        _sequence = 1;
        serverLogId = null;
        _wsPipelineReadyForAudio = false;
      } else {
        // 预热仅建连：必须等 full client 后才能送音频，否则服务端无会话。
        _invalidatePreWarm();
        _wsPipelineReadyForAudio = false;
      }

      _receivedFinalAsrPackage = false;
      _onCompleteDispatched = false;
      _finalResponseWaiter = null;
      _micStreamEnded = false;
      _audioEndingSent = false;
      _audioBuffer.clear();

      final audioConfig = RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: _audioInfo.sampleRate,
        numChannels: _audioInfo.channels,
        bitRate: 256000,
      );
      // 开始录音
      final audioStream = await audioRecorder.startStream(audioConfig);
      _micStreamActive = true;
      notifyMicCapturing('startStream');

      audioSubscription = audioStream.listen(
        (Uint8List audioData) {
          print("接收到音频数据：长度=${audioData.length}字节");
          notifyMicCapturing('firstPcm');
          final volume = _calculateVolume(audioData);
          onVolumeUpdate?.call(volume);

          _audioBuffer.addAll(audioData);
          _pumpBufferedAudioSegments();
        },
        onError: (Object e) {
          final errorMsg = "音频采集错误: $e";
          print(errorMsg);
          onError.call(errorMsg);
        },
        onDone: () async {
          print("音频采集结束，处理剩余数据");
          _micStreamEnded = true;
          if (_wsPipelineReadyForAudio) {
            await _finalizeMicStreamEnding(sessionToken);
          }
        },
      );

      if (reusePreWarmedWs) {
        // 复用已建连的 WS：补发 full client，PCM 先缓冲再泵送。
        unawaited(
          _completeWsPipelineAfterMicStarted(
            sessionToken,
            onError,
            reuseExistingWs: true,
          ),
        );
      } else {
        unawaited(_completeWsPipelineAfterMicStarted(sessionToken, onError));
      }
      return true;
    } catch (e, stack) {
      _startAsrInFlight = false;
      _micStreamActive = false;
      final errorMsg = "语音识别失败: $e";
      print("$errorMsg\n$stack");
      onError.call(errorMsg);
      return false;
    }
  }

  void _pumpBufferedAudioSegments() {
    if (!_wsPipelineReadyForAudio) return;
    if (_audioEndingSent) return;
    while (_audioBuffer.length >= _audioSegmentSize) {
      final sendData =
          Uint8List.fromList(_audioBuffer.take(_audioSegmentSize).toList());
      _audioBuffer.removeRange(0, _audioSegmentSize);
      unawaited(_sendAudioSegment(sendData, isLast: false));
    }
  }

  Future<void> _finalizeMicStreamEnding(int sessionToken) async {
    if (sessionToken != _asrSessionGeneration) return;
    if (!_wsPipelineReadyForAudio) return;
    if (_audioEndingSent) return;
    _audioEndingSent = true;

    while (_audioBuffer.length >= _audioSegmentSize) {
      final sendData =
          Uint8List.fromList(_audioBuffer.take(_audioSegmentSize).toList());
      _audioBuffer.removeRange(0, _audioSegmentSize);
      await _sendAudioSegment(sendData, isLast: false);
    }
    if (_audioBuffer.isNotEmpty) {
      await _sendAudioSegment(Uint8List.fromList(_audioBuffer), isLast: true);
      _audioBuffer.clear();
    } else {
      print("无剩余音频数据，发送最小有效包标记结束");
      await _sendAudioSegment(Uint8List.fromList([0, 0]), isLast: true);
    }
  }

  Future<void> _completeWsPipelineAfterMicStarted(
    int sessionToken,
    ASRErrorCallback onErrorCb, {
    bool reuseExistingWs = false,
  }) async {
    try {
      if (reuseExistingWs) {
        if (!_isWsOpen()) {
          throw Exception("预热WebSocket已断开，无法发送初始化请求");
        }
      } else {
        await _connectWSWithRetry(retryCount: MAX_RETRY_COUNT);
        if (sessionToken != _asrSessionGeneration) return;

        if (!isWSConnected) {
          throw Exception("WebSocket连接失败，无法发送初始化请求");
        }
      }

      await _sendFullClientRequest();
      if (sessionToken != _asrSessionGeneration) return;

      _wsPipelineReadyForAudio = true;
      _invalidatePreWarm();

      _pumpBufferedAudioSegments();
      if (_micStreamEnded) {
        await _finalizeMicStreamEnding(sessionToken);
      }
    } catch (e, stack) {
      if (sessionToken != _asrSessionGeneration) return;
      final errorMsg = "语音识别失败: $e";
      print("$errorMsg\n$stack");
      onErrorCb.call(errorMsg);
      await stopASR(force: true);
    }
  }

  double _calculateVolume(Uint8List audioData) {
    if (audioData.isEmpty) return 0.0;

    // 将字节数据转换为有符号整数（16位 PCM）
    final samples = <int>[];
    for (int i = 0; i < audioData.length; i += 2) {
      final sample = (audioData[i + 1] << 8) | audioData[i];
      samples.add(sample > 32767 ? sample - 65536 : sample); // 转换为有符号值
    }

    // 计算 RMS（均方根）
    double sum = 0.0;
    for (final sample in samples) {
      sum += sample * sample;
    }
    final rms = sqrt(sum / samples.length);

    // 映射到 0~1 范围（最大值为 32767）
    return (rms / 32767).clamp(0.0, 1.0);
  }

  Future<void> stopASR({bool force = false}) async {
    if (_stopAsrInFlight) {
      return;
    }
    _stopAsrInFlight = true;
    print("开始停止语音识别，force=$force");
    _startAsrInFlight = false;
    _micStreamActive = false;
    final int sessionToken = _asrSessionGeneration;
    if (force) {
      _asrSessionGeneration++;
      _wsPipelineReadyForAudio = false;
      _micStreamEnded = false;
      _audioEndingSent = false;
      _invalidatePreWarm();
      if (_finalResponseWaiter != null &&
          !_finalResponseWaiter!.isCompleted) {
        _finalResponseWaiter!.complete();
      }
    }
    try {
      bool wasRecording = await audioRecorder.isRecording();
      if (wasRecording) {
        await audioRecorder.stop();
        print("录音已停止");
      }
      if (audioSubscription != null) {
        await audioSubscription!.cancel();
        audioSubscription = null;
        print("音频订阅已取消");
      }
      if (!force) {
        await _finalizeMicStreamEnding(sessionToken);
        await _waitForFinalAsrResponse(sessionToken);
      }
      await _closeWebSocketSilently();
      if (!force) {
        _asrSessionGeneration++;
      }
    } catch (e, stack) {
      final errorMsg = "停止识别失败: $e";
      print("$errorMsg\n$stack");
      onError?.call(errorMsg);
    } finally {
      _stopAsrInFlight = false;
    }
  }

  // 建立WebSocket连接
  Future<void> _connectWSWithRetry({int retryCount = 3}) async {
    int currentRetry = 0;
    while (currentRetry < retryCount) {
      try {
        await _connectWS();
        return;
      } catch (e) {
        currentRetry++;
        _retryCount = currentRetry;
        print("WS连接失败（第$currentRetry次重试）: $e");
        if (currentRetry >= retryCount) {
          throw Exception("WS连接重试$retryCount次均失败，最后一次错误: $e");
        }
        final delay = Duration(milliseconds: 500 * currentRetry);
        print("${delay.inMilliseconds}ms后重试...");
        await Future.delayed(delay);
      }
    }
  }

  // 执行WebSocket连接
  Future<void> _connectWS() async {
    print("开始建立WebSocket连接: $wsUrl");
    if (ws != null) {
      try {
        await ws!.close(WebSocketStatus.normalClosure, "重新连接");
      } catch (e) {
        print("关闭旧WebSocket异常: $e");
      }
      ws = null;
    }
    final client = HttpClient();
    client.connectionTimeout = VolcASRProtocol.WS_CONNECTION_TIMEOUT;
    client.idleTimeout = VolcASRProtocol.WS_IDLE_TIMEOUT;
    client.autoUncompress = false;
    final headers = {
      "X-Api-App-Key": appKey,
      "X-Api-Access-Key": accessToken,
      "X-Api-Resource-Id": resourceId,
      "X-Api-Connect-Id": connectId,
      "Upgrade": "websocket",
      "Connection": "Upgrade",
      "Sec-WebSocket-Extensions": "permessage-deflate; client_max_window_bits",
    };
    final uri = Uri.parse(wsUrl);
    ws = await WebSocket.connect(
      uri.toString(),
      headers: headers,
      compression: CompressionOptions(enabled: false),
    );
    ws!.pingInterval = VolcASRProtocol.WS_PING_INTERVAL;
    isWSConnected = true;
    print("WebSocket连接成功，ping间隔: ${ws!.pingInterval?.inSeconds}秒");
    ws!.listen(
      (data) => _handleWSMessageJavaStyle(data),
      onError: (e, stack) {
        final errorMsg = "WebSocket错误: $e, 栈追踪: $stack";
        print(errorMsg);
        onError?.call(errorMsg);
        // 自动重连（仅在识别过程中）
        if (_retryCount < MAX_RETRY_COUNT) {
          print("尝试自动重连WebSocket...");
          unawaited(
              _connectWSWithRetry(retryCount: MAX_RETRY_COUNT - _retryCount));
        } else {
          isWSConnected = false;
          unawaited(stopASR());
        }
      },
      onDone: () {
        print("WebSocket连接已关闭(onDone)");
        isWSConnected = false;
        ws = null;
        _invalidatePreWarm();
        _wsPipelineReadyForAudio = false;
      },
      cancelOnError: false,
    );
  }

  Uint8List _getHeader(
    int messageType,
    int messageTypeSpecificFlags,
    int serialMethod,
    int compressionType,
    int reservedData,
  ) {
    final header = Uint8List(4);
    header[0] = (VolcASRProtocol.PROTOCOL_VERSION << 4) |
        VolcASRProtocol.DEFAULT_HEADER_SIZE;
    header[1] = (messageType << 4) | messageTypeSpecificFlags;
    header[2] = (serialMethod << 4) | compressionType;
    header[3] = reservedData;
    return header;
  }

  Uint8List _intToBytes(int a) {
    final byte1 = ((a >> 24) & 0xFF) & 0xFF;
    final byte2 = ((a >> 16) & 0xFF) & 0xFF;
    final byte3 = ((a >> 8) & 0xFF) & 0xFF;
    final byte4 = (a & 0xFF) & 0xFF;
    return Uint8List.fromList([byte1, byte2, byte3, byte4]);
  }

  int _bytesToInt(Uint8List src) {
    if (src.length != 4) {
      throw ArgumentError("无效的字节数组长度（需要4字节），实际: ${src.length}");
    }
    final value = ((src[0] & 0xFF) << 24) |
        ((src[1] & 0xFF) << 16) |
        ((src[2] & 0xFF) << 8) |
        (src[3] & 0xFF);
    return value;
  }

  Uint8List _gzipCompress(Uint8List src) {
    if (src.isEmpty) return Uint8List(0);
    try {
      final compressed = GZipCodec().encode(src);
      return Uint8List.fromList(compressed);
    } catch (e) {
      print("GZIP压缩失败: $e");
      return Uint8List(0);
    }
  }

  Uint8List? _gzipDecompress(Uint8List src) {
    if (src.isEmpty) return null;
    try {
      final decompressed = GZipCodec().decode(src);
      return Uint8List.fromList(decompressed);
    } catch (e) {
      print("GZIP解压失败: $e");
      return null;
    }
  }

  Uint8List _concatBytes(List<Uint8List> lists) {
    final totalLength = lists.fold(0, (sum, list) => sum + list.length);
    final result = Uint8List(totalLength);
    int offset = 0;
    for (final list in lists) {
      result.setRange(offset, offset + list.length, list);
      offset += list.length;
    }
    return result;
  }

  // 发送 full client request
  Future<void> _sendFullClientRequest() async {
    if (!isWSConnected || ws == null) {
      onError?.call("WebSocket未连接，无法发送初始化请求");
      return;
    }
    try {
      final payload = {
        "audio": {
          "format": "pcm",
          "codec": "raw",
          "rate": _audioInfo.sampleRate,
          "bits": _audioInfo.bitsPerSample,
          "channel": _audioInfo.channels,
        },
        "request": {
          "model_name": modelName,
          "boosting_table_id": boostingTableId,
          "enable_itn": true,
          "enable_punc": true,
          "enable_ddc": true,
          "show_utterances": true,
          "enable_nonstream": false,
        },
      };
      final payloadStr = jsonEncode(payload);
      final payloadBytes = Uint8List.fromList(utf8.encode(payloadStr));
      final compressedPayload = _gzipCompress(payloadBytes);
      final header = _getHeader(
        VolcASRProtocol.CLIENT_FULL_REQUEST,
        VolcASRProtocol.POS_SEQUENCE,
        VolcASRProtocol.JSON,
        VolcASRProtocol.GZIP,
        0,
      );
      final seqBytes = _intToBytes(_sequence);
      final payloadSizeBytes = _intToBytes(compressedPayload.length);
      final fullRequest = _concatBytes([
        header,
        seqBytes,
        payloadSizeBytes,
        compressedPayload,
      ]);

      ws!.add(fullRequest);
      print("初始化请求发送完成，数据长度: ${fullRequest.length}字节");
    } catch (e, stack) {
      final errorMsg = "发送初始化请求失败: $e";
      print("$errorMsg\n$stack");
      onError?.call(errorMsg);
    }
  }

  Future<void> _sendAudioSegment(Uint8List buffer,
      {bool isLast = false}) async {
    // 三重校验连接状态
    if (!isWSConnected || ws == null) {
      print("发送音频分片跳过：连接状态=$isWSConnected, ws=null=${ws == null}");
      return;
    }
    if (ws!.readyState != WebSocket.open) {
      print("发送音频分片失败：WebSocket状态=${ws!.readyState}");
      return;
    }
    _sequence++;
    try {
      final messageTypeSpecificFlags = isLast
          ? VolcASRProtocol.NEG_WITH_SEQUENCE
          : VolcASRProtocol.POS_SEQUENCE;
      final finalSeq = isLast ? -_sequence : _sequence;
      final header = _getHeader(
        VolcASRProtocol.CLIENT_AUDIO_ONLY_REQUEST,
        messageTypeSpecificFlags,
        VolcASRProtocol.JSON,
        VolcASRProtocol.GZIP,
        0,
      );
      final compressedBuffer = _gzipCompress(buffer);
      final sequenceBytes = _intToBytes(finalSeq);
      final payloadSize = _intToBytes(compressedBuffer.length);
      final audioRequest = _concatBytes([
        header,
        sequenceBytes,
        payloadSize,
        compressedBuffer,
      ]);
      // 再次校验状态
      if (isWSConnected && ws!.readyState == WebSocket.open) {
        ws!.add(audioRequest);
        print(
            "${isLast ? '最后一包' : '音频分片'}发送完成: 序列=$finalSeq, 原始长度=${buffer.length}, 压缩后=${compressedBuffer.length}, 总长度=${audioRequest.length}");
      } else {
        print("发送音频分片失败：状态已变更");
      }
    } catch (e, stack) {
      final errorMsg = "发送音频分片失败: $e";
      print("$errorMsg\n$stack");
      // 非最后一包且未停止，尝试重连
      if (!isLast && _retryCount < MAX_RETRY_COUNT) {
        print("尝试重连后重新发送...");
        await _connectWSWithRetry(retryCount: 1);
        await _sendAudioSegment(buffer, isLast: isLast);
      } else {
        onError?.call(errorMsg);
      }
    }
  }

  Future<void> _waitForFinalAsrResponse(int sessionToken) async {
    if (sessionToken != _asrSessionGeneration || _receivedFinalAsrPackage) {
      return;
    }
    _finalResponseWaiter = Completer<void>();
    try {
      await _finalResponseWaiter!.future.timeout(_finalAsrResponseTimeout);
    } catch (_) {}
    if (sessionToken != _asrSessionGeneration) return;
    if (!_receivedFinalAsrPackage) {
      _dispatchOnCompleteOnce('wait_timeout');
    }
    _finalResponseWaiter = null;
  }

  void _dispatchOnCompleteOnce(String source) {
    if (_onCompleteDispatched) return;
    _onCompleteDispatched = true;
    onComplete?.call();
  }

  String _extractRecognizedText(Map<String, dynamic>? resultMap) {
    if (resultMap == null) return '';
    final dynamic result = resultMap['result'];
    if (result is! Map) return '';
    final String direct = result['text']?.toString() ?? '';
    if (direct.isNotEmpty) return direct;
    final dynamic utterances = result['utterances'];
    if (utterances is! List) return '';
    final parts = <String>[];
    for (final item in utterances) {
      if (item is Map) {
        final String text = item['text']?.toString() ?? '';
        if (text.isNotEmpty) parts.add(text);
      }
    }
    return parts.join();
  }

  /// 服务端 full client 后约 8s 无音频会回 45000081 并结束会话。
  /// 预热空闲超时：作废连接；录音中撞上：立即失败，避免空等出无气泡。
  void _handleServerWaitingPacketTimeout(AsrResponse asrResponse) {
    final bool activeCapture = _micStreamActive || _startAsrInFlight;
    _invalidatePreWarm();
    _wsPipelineReadyForAudio = false;

    if (activeCapture) {
      onError?.call('语音识别会话已超时，请重试');
      unawaited(stopASR(force: true));
    } else {
      unawaited(_closeWebSocketSilently());
    }
  }

  void _handleWSMessageJavaStyle(dynamic data) {
    try {
      if (data is! Uint8List) {
        print("非二进制响应，类型: ${data.runtimeType}");
        return;
      }
      if (data.length < 4) {
        print("响应数据过短，无法解析: ${data.length} 字节");
        return;
      }
      final asrResponse = _parseResponse(data);
      print("收到服务端响应数据: $asrResponse");
      if (asrResponse.code == _serverErrWaitingNextPacket) {
        _handleServerWaitingPacketTimeout(asrResponse);
        return;
      }
      if (asrResponse.payloadMsg.isNotEmpty) {
        try {
          final resultMap =
              jsonDecode(asrResponse.payloadMsg) as Map<String, dynamic>?;
          final String logId =
              resultMap?['result']?['additions']?['log_id']?.toString() ?? '';
          final String result = _extractRecognizedText(resultMap);
          if (logId.isNotEmpty) {
            print('log_id：$logId');
          }
          if (result.isNotEmpty) {
            onResult?.call(result);
            print('收到识别后的数据：$result');
          }
        } catch (e) {
          print('解析响应数据失败：$e');
          onResult?.call(asrResponse.payloadMsg);
        }
      }
      if (asrResponse.isLastPackage) {
        print("收到最后一包响应，序列: ${asrResponse.payloadSequence}");
        _receivedFinalAsrPackage = true;
        if (_finalResponseWaiter != null &&
            !_finalResponseWaiter!.isCompleted) {
          _finalResponseWaiter!.complete();
        }
        _dispatchOnCompleteOnce('last_package');
      }
    } catch (e, stack) {
      final errorMsg = "解析服务端响应失败: $e";
      print("$errorMsg\n$stack");
      onError?.call(errorMsg);
    }
  }

  AsrResponse _parseResponse(Uint8List res) {
    final result = AsrResponse();
    if (res.isEmpty) return result;
    final protocolVersion = (res[0] >> 4) & 0x0f;
    final headerSize = res[0] & 0x0f;
    final messageType = (res[1] >> 4) & 0x0f;
    final messageTypeSpecificFlags = res[1] & 0x0f;
    final serializationMethod = (res[2] >> 4) & 0x0f;
    final messageCompression = res[2] & 0x0f;
    print("=== 解析服务端响应 ===");
    print(
        "协议头解析: 版本=$protocolVersion, 头大小=${headerSize * 4}字节, 消息类型=$messageType");
    if (res.length < headerSize * 4) {
      print("数据长度不足，无法提取payload");
      return result;
    }
    var payload = res.sublist(headerSize * 4);
    if ((messageTypeSpecificFlags & 0x01) != 0 && payload.length >= 4) {
      result.payloadSequence = _bytesToInt(payload.sublist(0, 4));
      payload = payload.sublist(4);
    }
    if ((messageTypeSpecificFlags & 0x02) != 0) {
      result.isLastPackage = true;
    }
    if ((messageTypeSpecificFlags & 0x04) != 0 && payload.length >= 4) {
      result.event = _bytesToInt(payload.sublist(0, 4));
      payload = payload.sublist(4);
    }
    switch (messageType) {
      case VolcASRProtocol.SERVER_FULL_RESPONSE:
        if (payload.length >= 4) {
          result.payloadSize = _bytesToInt(payload.sublist(0, 4));
          payload = payload.sublist(4);
        }
        break;
      case VolcASRProtocol.SERVER_ERROR_RESPONSE:
        if (payload.length >= 8) {
          result.code = _bytesToInt(payload.sublist(0, 4));
          result.payloadSize = _bytesToInt(payload.sublist(4, 8));
          payload = payload.sublist(8);
        }
        break;
    }
    if (messageCompression == VolcASRProtocol.GZIP) {
      final decompressed = _gzipDecompress(payload);
      if (decompressed != null) payload = decompressed;
    }
    if (serializationMethod == VolcASRProtocol.JSON && payload.isNotEmpty) {
      result.payloadMsg = utf8.decode(payload, allowMalformed: true);
    }
    return result;
  }

  void destroyASR() {
    print("释放ASR所有资源");
    stopASR(force: true).then((_) {
      audioRecorder.dispose();
      isInited = false;
      _sequence = 0;
      _audioBuffer.clear();
      _retryCount = 0;
      print("ASR资源已完全释放");
    }).catchError((e) {
      print("释放资源失败: $e");
    });
  }
}
