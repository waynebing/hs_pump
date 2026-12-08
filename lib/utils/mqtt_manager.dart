import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:typed_data/typed_data.dart' as typed;

// ======================== 枚举 & 配置 ========================

enum MqttManagerState {
  disconnected,
  connecting,
  connected,
}

class MqttWillConfig {
  final String topic;
  final String message;
  final MqttQos qos;
  final bool retain;

  const MqttWillConfig({
    required this.topic,
    required this.message,
    this.qos = MqttQos.atLeastOnce,
    this.retain = false,
  });
}

class MqttConfig {
  /// MQTT Broker 的 IP 地址或域名，对应 so_pre_dev 里的 "192.168.110.253"
  final String server;

  /// MQTT Broker 的端口号，默认 1883（非加密），对应 so_pre_dev 里的 "1883"
  final int port;

  /// MQTT 连接的客户端标识，仅用于 Broker 区分不同的连接，业务上不感知
  /// 与服务端响应路由无关——服务端是根据请求消息体中的 translatorSN 字段决定往哪个 topic 回消息
  final String clientId;

  /// MQTT 登录用户名（Broker 开启了认证时必填）
  /// 对应 so_pre_dev 里的 mMQSecurityConfig.getMqUserName()
  final String? username;

  /// MQTT 登录密码（Broker 开启了认证时必填）
  /// 对应 so_pre_dev 里的 mMQSecurityConfig.getMqPassWord()
  final String? password;

  /// 心跳包发送间隔（秒），客户端定期告诉 Broker "我还活着"
  /// 超过此时间没有通信，Broker 会认为客户端掉线
  /// so_pre_dev 设置的是 230 秒，默认值 60 秒适合大多数场景
  final int keepAlivePeriod;

  /// 连接超时时间（秒），超过这个时间还没连上就算失败
  /// so_pre_dev 设置的是 10 秒
  final int connectTimeoutSeconds;

  /// 断线后是否自动重连，默认开启
  final bool autoReconnect;

  /// 最大重连尝试次数，0 表示无限重试直到连上
  final int maxReconnectAttempts;

  /// 重连的基础延迟时间，实际延迟会指数递增（3s → 6s → 12s → ...）
  final Duration reconnectDelay;

  /// 默认消息质量等级：
  /// - QoS 0：最多一次，可能丢
  /// - QoS 1：至少一次，可能重复（默认，推荐）
  /// - QoS 2：恰好一次，最慢
  final MqttQos defaultQos;

  /// 是否使用 SSL/TLS 加密连接，默认 false（明文 tcp://）
  /// 设为 true 时端口一般改为 8883
  final bool useSsl;

  /// 自定义 SSL 上下文，用于自签名证书等高级场景
  /// useSsl = true 时才有意义
  final SecurityContext? securityContext;

  /// 遗嘱消息（Last Will and Testament）：客户端异常掉线时，Broker 自动发送的消息
  /// 对应 so_pre_dev 里的 mOptions.setWill("iothub_will", ...)
  /// 不需要可留空
  final MqttWillConfig? willConfig;

  /// 离线消息队列容量：MQTT 断开时发送的消息暂存在队列里，重连后自动补发
  /// 超过此数量的旧消息会被丢弃
  final int offlineQueueCapacity;

  /// 是否监听手机网络状态变化（WiFi/移动网络切换），自动触发 MQTT 重连
  final bool networkAwareReconnect;

  /// 是否感知 APP 前后台生命周期：
  /// - 进入后台一段时间后自动断开 MQTT（省电省流量）
  /// - 回到前台自动重连
  final bool lifecycleAware;

  /// 进入后台后延迟多久再断连（秒）
  /// 避免用户短暂切出（比如看一条微信）又切回时造成无意义的断连重连
  final Duration backgroundDisconnectDelay;

  const MqttConfig({
    required this.server,
    this.port = 1883,
    required this.clientId,
    this.username,
    this.password,
    this.keepAlivePeriod = 60,
    this.connectTimeoutSeconds = 10,
    this.autoReconnect = true,
    this.maxReconnectAttempts = 0,
    this.reconnectDelay = const Duration(seconds: 3),
    this.defaultQos = MqttQos.atLeastOnce,
    this.useSsl = false,
    this.securityContext,
    this.willConfig,
    this.offlineQueueCapacity = 100,
    this.networkAwareReconnect = true,
    this.lifecycleAware = true,
    this.backgroundDisconnectDelay = const Duration(seconds: 10),
  });
}

// ======================== 回调类型 ========================

typedef MqttMessageCallback = void Function(String topic, String payload);
typedef MqttRawMessageCallback = void Function(String topic, Uint8List payload);
typedef MqttLogHandler = void Function(String message);

// ======================== 离线消息 ========================

class _PendingMessage {
  final String topic;
  final Uint8List payload;
  final MqttQos qos;
  final bool retain;

  _PendingMessage(this.topic, this.payload, this.qos, this.retain);
}

// ======================== MqttManager ========================

class MqttManager with WidgetsBindingObserver {
  static final MqttManager _instance = MqttManager._internal();
  factory MqttManager() => _instance;
  MqttManager._internal();

  MqttServerClient? _client;
  MqttConfig? _config;
  MqttManagerState _state = MqttManagerState.disconnected;

  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;
  bool _manualDisconnect = false;
  Completer<bool>? _connectCompleter;
  StreamSubscription? _messageSubscription;
  StreamSubscription<List<ConnectivityResult>>? _networkSubscription;
  Timer? _backgroundDisconnectTimer;

  final Map<String, Set<MqttMessageCallback>> _topicCallbacks = {};
  final Map<String, Set<MqttRawMessageCallback>> _topicRawCallbacks = {};
  final Map<String, MqttQos> _topicQos = {};

  final Queue<_PendingMessage> _offlineQueue = Queue();

  /// 响应式状态流，可直接用于 StreamBuilder / Obx
  final StreamController<MqttManagerState> _stateController =
      StreamController<MqttManagerState>.broadcast();
  Stream<MqttManagerState> get stateStream => _stateController.stream;

  /// 可替换的日志处理器，默认 print
  MqttLogHandler _logHandler = (msg) => print('[MqttManager] $msg');

  MqttManagerState get state => _state;
  bool get isConnected => _state == MqttManagerState.connected;
  MqttConfig? get currentConfig => _config;

  // ======================== 公开 API ========================

  /// 设置自定义日志处理器（传 null 则静默）
  void setLogHandler(MqttLogHandler? handler) {
    _logHandler = handler ?? (_) {};
  }

  /// 初始化 MQTT 客户端
  void init(MqttConfig config) {
    _config = config;
    _client = MqttServerClient.withPort(
      config.server,
      config.clientId,
      config.port,
    );
    _client!
      ..logging(on: false)
      ..keepAlivePeriod = config.keepAlivePeriod
      ..connectTimeoutPeriod = config.connectTimeoutSeconds * 1000
      ..autoReconnect = false
      ..onDisconnected = _onDisconnected
      ..onConnected = _onConnected
      ..onSubscribed = _onSubscribed;

    if (config.useSsl) {
      _client!.secure = true;
      if (config.securityContext != null) {
        _client!.securityContext = config.securityContext!;
      }
    }

    if (config.networkAwareReconnect) {
      _startNetworkMonitor();
    }

    if (config.lifecycleAware) {
      WidgetsBinding.instance.addObserver(this);
    }

    _log('初始化完成 -> ${config.server}:${config.port} (SSL: ${config.useSsl})');
  }

  /// 连接到 MQTT 服务器（并发安全，多次调用只会执行一次连接）
  Future<bool> connect() async {
    if (_client == null || _config == null) {
      _log('请先调用 init() 初始化');
      return false;
    }
    if (_state == MqttManagerState.connected) return true;

    if (_connectCompleter != null && !_connectCompleter!.isCompleted) {
      _log('连接进行中，等待结果...');
      return _connectCompleter!.future;
    }

    _connectCompleter = Completer<bool>();
    _manualDisconnect = false;
    _updateState(MqttManagerState.connecting);

    final connMsg = MqttConnectMessage()
        .withClientIdentifier(_config!.clientId)
        .startClean()
        .withWillQos(MqttQos.atLeastOnce);

    if (_config!.username != null && _config!.password != null) {
      connMsg.authenticateAs(_config!.username!, _config!.password!);
    }

    if (_config!.willConfig != null) {
      final will = _config!.willConfig!;
      connMsg.withWillTopic(will.topic)
          .withWillMessage(will.message)
          .withWillQos(will.qos)
          .withWillRetain();
    }

    _client!.connectionMessage = connMsg;

    try {
      await _client!.connect();
    } on NoConnectionException catch (e) {
      _log('连接失败 (NoConnection): $e');
      _safeDisconnectClient();
      _updateState(MqttManagerState.disconnected);
      _completeConnect(false);
      return false;
    } on SocketException catch (e) {
      _log('连接失败 (Socket): $e');
      _safeDisconnectClient();
      _updateState(MqttManagerState.disconnected);
      _completeConnect(false);
      return false;
    } catch (e) {
      _log('连接失败: $e');
      _safeDisconnectClient();
      _updateState(MqttManagerState.disconnected);
      _completeConnect(false);
      return false;
    }

    if (_client!.connectionStatus?.state == MqttConnectionState.connected) {
      _log('连接成功');
      _reconnectAttempts = 0;
      _listenMessages();
      _completeConnect(true);
      return true;
    } else {
      _log('连接失败，状态: ${_client!.connectionStatus}');
      _updateState(MqttManagerState.disconnected);
      _completeConnect(false);
      return false;
    }
  }

  /// 主动断开连接（不会触发自动重连）
  void disconnect() {
    _manualDisconnect = true;
    _cancelReconnect();
    _backgroundDisconnectTimer?.cancel();
    _backgroundDisconnectTimer = null;
    _messageSubscription?.cancel();
    _messageSubscription = null;
    _safeDisconnectClient();
    _updateState(MqttManagerState.disconnected);
    _log('已主动断开连接');
  }

  /// 释放所有资源（退出 APP 时调用）
  void dispose() {
    disconnect();
    _networkSubscription?.cancel();
    _networkSubscription = null;
    if (_config?.lifecycleAware ?? false) {
      WidgetsBinding.instance.removeObserver(this);
    }
    _topicCallbacks.clear();
    _topicRawCallbacks.clear();
    _topicQos.clear();
    _offlineQueue.clear();
    _stateController.close();
    _client = null;
    _config = null;
    _log('资源已释放');
  }

  /// 订阅主题并设置文本消息回调
  void subscribe(String topic, MqttMessageCallback callback, {MqttQos? qos}) {
    final q = qos ?? _config?.defaultQos ?? MqttQos.atLeastOnce;
    _topicCallbacks.putIfAbsent(topic, () => {});
    _topicCallbacks[topic]!.add(callback);
    _topicQos[topic] = q;

    if (isConnected) {
      _client!.subscribe(topic, q);
      _log('已订阅: $topic');
    }
  }

  /// 订阅主题并设置原始字节回调
  void subscribeRaw(String topic, MqttRawMessageCallback callback, {MqttQos? qos}) {
    final q = qos ?? _config?.defaultQos ?? MqttQos.atLeastOnce;
    _topicRawCallbacks.putIfAbsent(topic, () => {});
    _topicRawCallbacks[topic]!.add(callback);
    _topicQos[topic] = q;

    if (isConnected) {
      _client!.subscribe(topic, q);
      _log('已订阅(Raw): $topic');
    }
  }

  /// 取消订阅
  void unsubscribe(
    String topic, {
    MqttMessageCallback? callback,
    MqttRawMessageCallback? rawCallback,
    bool keepBrokerSubscription = false,
  }) {
    if (callback != null) {
      _topicCallbacks[topic]?.remove(callback);
    }
    if (rawCallback != null) {
      _topicRawCallbacks[topic]?.remove(rawCallback);
    }
    if (callback == null && rawCallback == null) {
      _topicCallbacks.remove(topic);
      _topicRawCallbacks.remove(topic);
    }

    final hasTextCb = _topicCallbacks[topic]?.isNotEmpty ?? false;
    final hasRawCb = _topicRawCallbacks[topic]?.isNotEmpty ?? false;
    if (!hasTextCb && !hasRawCb) {
      _topicCallbacks.remove(topic);
      _topicRawCallbacks.remove(topic);
      _topicQos.remove(topic);
      if (isConnected && !keepBrokerSubscription) _client!.unsubscribe(topic);
    }
    _log('已取消订阅: $topic');
  }

  /// 发布字符串消息（离线时自动进入队列，上线后补发）
  bool publish(String topic, String message, {MqttQos? qos, bool retain = false}) {
    final q = qos ?? _config?.defaultQos ?? MqttQos.atLeastOnce;
    final builder = MqttClientPayloadBuilder();
    builder.addUTF8String(message);
    final payload = builder.payload!;

    if (!isConnected) {
      _enqueueOffline(topic, Uint8List.fromList(payload), q, retain);
      return false;
    }
    _client!.publishMessage(topic, q, payload, retain: retain);
    _log('已发布 -> $topic: ${message.length > 100 ? '${message.substring(0, 100)}...' : message}');
    return true;
  }

  /// 发布字节数据（离线时自动进入队列，上线后补发）
  bool publishBytes(String topic, Uint8List data, {MqttQos? qos, bool retain = false}) {
    final q = qos ?? _config?.defaultQos ?? MqttQos.atLeastOnce;
    final builder = MqttClientPayloadBuilder();
    final buffer = typed.Uint8Buffer()..addAll(data);
    builder.addBuffer(buffer);
    final payload = builder.payload!;

    if (!isConnected) {
      _enqueueOffline(topic, Uint8List.fromList(payload), q, retain);
      return false;
    }
    _client!.publishMessage(topic, q, payload, retain: retain);
    _log('已发布字节数据 -> $topic: ${data.length} bytes');
    return true;
  }

  // ======================== 生命周期感知 ========================

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!(_config?.lifecycleAware ?? false)) return;
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        // paused = 真正进入后台（Home键/切APP），下拉状态栏只会触发 inactive 不会到这里
        if (isConnected) {
          final delay = _config!.backgroundDisconnectDelay;
          _log('APP 进入后台，${delay.inSeconds}s 后断开 MQTT（期间回来则取消）');
          _backgroundDisconnectTimer?.cancel();
          _backgroundDisconnectTimer = Timer(delay, () {
            if (_state == MqttManagerState.connected) {
              _log('后台延迟到期，执行断连');
              _manualDisconnect = true;
              _cancelReconnect();
              _messageSubscription?.cancel();
              _messageSubscription = null;
              _safeDisconnectClient();
              _updateState(MqttManagerState.disconnected);
            }
          });
        }
        break;
      case AppLifecycleState.resumed:
        // 回到前台：如果延迟断连还没执行，直接取消，保持连接不中断
        if (_backgroundDisconnectTimer?.isActive ?? false) {
          _backgroundDisconnectTimer!.cancel();
          _backgroundDisconnectTimer = null;
          _log('APP 快速回到前台，取消断连');
        } else if (_state == MqttManagerState.disconnected && _config != null) {
          _log('APP 回到前台，尝试重新连接');
          _manualDisconnect = false;
          connect();
        }
        break;
      default:
        break;
    }
  }

  // ======================== 内部方法 ========================

  void _safeDisconnectClient() {
    try {
      _client?.disconnect();
    } catch (_) {}
  }

  void _completeConnect(bool result) {
    if (_connectCompleter != null && !_connectCompleter!.isCompleted) {
      _connectCompleter!.complete(result);
    }
    _connectCompleter = null;
  }

  void _listenMessages() {
    _messageSubscription?.cancel();
    _messageSubscription = _client!.updates?.listen(
      (List<MqttReceivedMessage<MqttMessage>> messages) {
        for (final msg in messages) {
          final topic = msg.topic;
          final pubMsg = msg.payload as MqttPublishMessage;
          final rawBytes = Uint8List.fromList(pubMsg.payload.message);
          final text = MqttPublishPayload.bytesToStringAsString(pubMsg.payload.message);

          _dispatchMessage(topic, text, rawBytes);
        }
      },
    );
  }

  void _dispatchMessage(String topic, String text, Uint8List rawBytes) {
    final allTopicPatterns = <String>{
      ..._topicCallbacks.keys,
      ..._topicRawCallbacks.keys,
    };

    for (final pattern in allTopicPatterns) {
      if (pattern == topic || _matchTopic(pattern, topic)) {
        final textCbs = _topicCallbacks[pattern];
        if (textCbs != null) {
          for (final cb in textCbs) {
            cb(topic, text);
          }
        }
        final rawCbs = _topicRawCallbacks[pattern];
        if (rawCbs != null) {
          for (final cb in rawCbs) {
            cb(topic, rawBytes);
          }
        }
      }
    }
  }

  bool _matchTopic(String pattern, String topic) {
    final patternParts = pattern.split('/');
    final topicParts = topic.split('/');

    for (int i = 0; i < patternParts.length; i++) {
      if (patternParts[i] == '#') return true;
      if (i >= topicParts.length) return false;
      if (patternParts[i] != '+' && patternParts[i] != topicParts[i]) {
        return false;
      }
    }
    return patternParts.length == topicParts.length;
  }

  void _onConnected() {
    _log('回调: onConnected');
    _reconnectAttempts = 0;
    _updateState(MqttManagerState.connected);

    _resubscribeAll();
    _flushOfflineQueue();
  }

  void _resubscribeAll() {
    final allTopics = <String>{
      ..._topicCallbacks.keys,
      ..._topicRawCallbacks.keys,
    };
    for (final topic in allTopics) {
      final q = _topicQos[topic] ?? _config?.defaultQos ?? MqttQos.atLeastOnce;
      _client!.subscribe(topic, q);
      _log('重新订阅: $topic');
    }
  }

  void _onDisconnected() {
    _log('回调: onDisconnected');
    _updateState(MqttManagerState.disconnected);

    if (!_manualDisconnect && (_config?.autoReconnect ?? false)) {
      _scheduleReconnect();
    }
  }

  void _onSubscribed(String topic) {
    _log('回调: onSubscribed -> $topic');
  }

  // ======================== 离线队列 ========================

  void _enqueueOffline(String topic, Uint8List payload, MqttQos qos, bool retain) {
    final capacity = _config?.offlineQueueCapacity ?? 100;
    if (_offlineQueue.length >= capacity) {
      _offlineQueue.removeFirst();
      _log('离线队列已满，丢弃最早的消息');
    }
    _offlineQueue.add(_PendingMessage(topic, payload, qos, retain));
    _log('消息已加入离线队列 ($topic)，当前队列: ${_offlineQueue.length}');
  }

  void _flushOfflineQueue() {
    if (_offlineQueue.isEmpty) return;
    _log('开始发送离线队列，共 ${_offlineQueue.length} 条');
    while (_offlineQueue.isNotEmpty) {
      final msg = _offlineQueue.removeFirst();
      try {
        final builder = MqttClientPayloadBuilder();
        final buffer = typed.Uint8Buffer()..addAll(msg.payload);
        builder.addBuffer(buffer);
        _client!.publishMessage(msg.topic, msg.qos, builder.payload!, retain: msg.retain);
      } catch (e) {
        _log('离线消息发送失败: $e');
        break;
      }
    }
  }

  // ======================== 网络感知 ========================

  void _startNetworkMonitor() {
    _networkSubscription?.cancel();
    _networkSubscription = Connectivity().onConnectivityChanged.listen((results) {
      final hasNetwork = results.any(
        (r) => r == ConnectivityResult.mobile || r == ConnectivityResult.wifi,
      );

      if (hasNetwork &&
          _state == MqttManagerState.disconnected &&
          !_manualDisconnect &&
          _config != null) {
        _log('检测到网络恢复，触发重连');
        _reconnectAttempts = 0;
        connect();
      }
    });
  }

  // ======================== 重连 ========================

  void _scheduleReconnect() {
    final maxAttempts = _config?.maxReconnectAttempts ?? 0;
    if (maxAttempts > 0 && _reconnectAttempts >= maxAttempts) {
      _log('已达最大重连次数: $maxAttempts');
      return;
    }

    _cancelReconnect();
    final delay = _config?.reconnectDelay ?? const Duration(seconds: 3);
    final backoff = Duration(
      milliseconds: (delay.inMilliseconds * (1 << (_reconnectAttempts.clamp(0, 5)))),
    );
    final actualDelay = backoff > const Duration(seconds: 60)
        ? const Duration(seconds: 60)
        : backoff;

    _reconnectAttempts++;
    _log('将在 ${actualDelay.inSeconds}s 后进行第 $_reconnectAttempts 次重连');

    _reconnectTimer = Timer(actualDelay, () async {
      if (_manualDisconnect) return;
      _log('开始第 $_reconnectAttempts 次重连...');
      await connect();
    });
  }

  void _cancelReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  void _updateState(MqttManagerState newState) {
    if (_state == newState) return;
    _state = newState;
    if (!_stateController.isClosed) {
      _stateController.add(newState);
    }
  }

  void _log(String message) {
    _logHandler(message);
  }
}
