import 'dart:async';
import 'dart:convert';

import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/mqtt_manager.dart';

/// Libre2 MQTT 服务
///
/// 消息协议对齐 so_pre_dev 服务端 MqttCenter：
/// - 发送 topic: nfc_server
/// - 接收 topic: cgmSn（CGM 传感器 SN 号，服务端根据请求中的 translatorSN 路由响应）
/// - 消息体: MQMessageBean<NfcDataBean> 格式
/// - 通过 methodName 区分不同操作
///
/// 支持的 methodName（对应 MqttCenter 常量）：
///   genInit / decodeAndParse / getinfogen / abbottinit / v1v2addCommand / v2v1streaming / V1 / V2 / nfcdata
class Libre2MqttService {
  static const String _tag = 'Libre2MqttService';

  static const String _topicNfcServer = 'nfc_server';
  static const String _typeRequest = 'nfcRequest';
  static const String _typeResponse = 'nfcResponse';

  static final Libre2MqttService _instance = Libre2MqttService._internal();
  factory Libre2MqttService() => _instance;
  Libre2MqttService._internal();

  /// 通用 NFC MQTT 方法调用
  ///
  /// 发送指定 [methodName] + [data] 到服务端，等待同 methodName 的响应。
  /// 返回服务端响应中 NfcDataBean.data 数组（List<String>）。
  /// 超时或失败返回 null。
  Future<List<String>?> sendNfcMethod({
    required String cgmSn,
    required String methodName,
    required List<String> data,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final content = await _sendNfcRequest(
      cgmSn: cgmSn,
      methodName: methodName,
      data: data,
      timeout: timeout,
      logTag: methodName,
    );
    if (content == null) return null;
    final dataArr = content['data'] as List?;
    return dataArr?.map((e) => e.toString()).toList();
  }

  /// 通知服务端结束 Gen2 会话（errorP1）
  ///
  /// 认证/读取失败时必须调用，释放服务端 .so 会话资源
  void v1EndSession({required String cgmSn, required int sessionId}) {
    _log('发送 V1 EndSession, sessionId=$sessionId');
    sendNfcMethod(
      cgmSn: cgmSn,
      methodName: 'V1',
      data: ['errorP1', '37400', '$sessionId'],
      timeout: const Duration(seconds: 5),
    );
  }

  /// getinfogen + abbottinit 合并为一次 MQTT（省 1 次 RTT）
  ///
  /// 返回 [genStr, initOkStr]；gen!=2 时 initOkStr 为 "false"
  Future<List<String>?> genInit({
    required String cgmSn,
    required String patchInfo,
    Duration timeout = const Duration(seconds: 10),
  }) {
    return sendNfcMethod(
      cgmSn: cgmSn,
      methodName: 'genInit',
      data: [patchInfo],
      timeout: timeout,
    );
  }

  /// Abbott 激活时间基准（对齐 LibreParser.BASE_TIME）
  static const int abbottBaseTimeSec = 1356883200;

  /// V2 解密 NFC 流（对齐 Gen2.lastV2 / Natives.V2(6520, ...)）
  ///
  /// 在 decodeAndParse 之前调用，用于 WARMINGUP 等状态从明文解析运行时间。
  /// 返回 344 字节解密明文 hex；失败返回 null。
  Future<String?> decryptNfcV2({
    required String cgmSn,
    required int sessionId,
    required int startInBlocks,
    required int blocks,
    required String bufHex,
    required int startBlock,
    required int totLen,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final p3Hex = _bytesToHex([startInBlocks & 0xFF, blocks & 0xFF]);
    final result = await sendNfcMethod(
      cgmSn: cgmSn,
      methodName: 'V2',
      data: [
        'decrypt_nfc',
        '6520',
        '$sessionId',
        p3Hex,
        bufHex,
        '$startBlock',
        '$totLen',
      ],
      timeout: timeout,
    );
    return extractDecryptedHexFromV2Response(result);
  }

  /// 解析 V2 响应：服务端返回 `[decrypt_nfc, plainHex]` 或 `[plainHex]`
  static String? extractDecryptedHexFromV2Response(List<String>? result) {
    if (result == null || result.isEmpty) return null;
    final String candidate;
    if (result.length >= 2 && result[0].trim().toLowerCase() == 'decrypt_nfc') {
      candidate = result[1];
    } else {
      candidate = result[0];
    }
    final hex = candidate.trim();
    if (hex.length < 152) return null;
    return hex.toUpperCase();
  }

  /// Libre2 tagData 已运行分钟数（对齐 cgm_dev byte[316-317]）
  static int? decodeRunTimeLibre2FromHex(String decryptedHex) {
    final normalized = decryptedHex.trim();
    if (normalized.length < 636) return null;
    final b316 = int.tryParse(normalized.substring(632, 634), radix: 16);
    final b317 = int.tryParse(normalized.substring(634, 636), radix: 16);
    if (b316 == null || b317 == null) return null;
    return b316 + (b317 << 8);
  }

  /// 传感器已运行分钟数（**仅 LibreH 176 字节 commData**；Libre2 请用 [decodeRunTimeLibre2FromHex]）
  static int? decodeSensorRunTimeFromHex(String decryptedHex) {
    final normalized = decryptedHex.trim();
    if (normalized.length < 152) return null;
    final b74 = int.tryParse(normalized.substring(148, 150), radix: 16);
    final b75 = int.tryParse(normalized.substring(150, 152), radix: 16);
    if (b74 == null || b75 == null) return null;
    return b74 + (b75 << 8);
  }

  /// 激活时间戳秒（**仅 LibreH commData**；Libre2 不可用此偏移）
  static int? decodeActiveTimeFromHex(String decryptedHex) {
    final normalized = decryptedHex.trim();
    if (normalized.length < 80) return null;
    final b37 = int.tryParse(normalized.substring(74, 76), radix: 16);
    final b38 = int.tryParse(normalized.substring(76, 78), radix: 16);
    final b39 = int.tryParse(normalized.substring(78, 80), radix: 16);
    if (b37 == null || b38 == null || b39 == null) return null;
    return 60 * (b37 + (b38 << 8) + (b39 << 16)) + abbottBaseTimeSec;
  }

  /// V2 解密 + decodeCgmState + nfcdata(WORKING) + endSession 合并为一次 MQTT
  ///
  /// 返回 [stateStr, nfcRet, historyJson, nowJson]；服务端已 endSession，无需再发 v1EndSession
  Future<Libre2DecodeAndParseResult?> decodeAndParse({
    required String cgmSn,
    required int sessionId,
    required int startInBlocks,
    required int blocks,
    required int startBlock,
    required int totLen,
    required String bufHex,
    required String uid,
    required String patchInfo,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final p3Hex = _bytesToHex([startInBlocks & 0xFF, blocks & 0xFF]);
    final result = await sendNfcMethod(
      cgmSn: cgmSn,
      methodName: 'decodeAndParse',
      data: [
        'decrypt_nfc',
        '6520',
        '$sessionId',
        p3Hex,
        bufHex,
        '$startBlock',
        '$totLen',
        uid,
        patchInfo,
      ],
      timeout: timeout,
    );
    if (result == null || result.length < 4) return null;
    final state = int.tryParse(result[0]) ?? -1;
    return Libre2DecodeAndParseResult(
      state: state,
      nfcRet: result[1],
      historyJson: result[2],
      nowJson: result[3],
    );
  }

  /// 本地 decodeCgmState：对齐 LibreParser.decodeCgmState，读取解密明文 byte[4]
  static int? decodeCgmStateFromHex(String decryptedHex) {
    if (decryptedHex.length < 10) return null;
    return int.tryParse(decryptedHex.substring(8, 10), radix: 16);
  }

  static String _bytesToHex(List<int> bytes) {
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join();
  }

  /// 解码 CGM 传感器状态码
  ///
  /// 将已解密的 NFC 数据发送给 so_pre_dev，由 LibreParser.decodeCgmState 读取 byte[4]
  /// 返回真实状态码（0=UNKNOWN, 1=UNACTIVATED, 2=WARMINGUP, 3=WORKING, 4=EXPIRED, 5=SHUTDOWN, 6=FAILURE）
  Future<int?> decodeCgmState({
    required String cgmSn,
    required String decryptedData,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final result = await sendNfcMethod(
      cgmSn: cgmSn,
      methodName: 'decodeCgmState',
      data: [decryptedData],
      timeout: timeout,
    );
    if (result == null || result.isEmpty) return null;
    return int.tryParse(result[0]);
  }

  /// 发送原始 NFC 数据给服务端解析（最终步骤，对应 Natives.nfcdata）
  Future<Map<String, dynamic>?> parseNfcData({
    required String cgmSn,
    required String uid,
    required String patchInfo,
    required String decryptedData,
    Duration timeout = const Duration(seconds: 10),
  }) {
    return _sendNfcRequest(
      cgmSn: cgmSn,
      methodName: 'nfcdata',
      data: [uid, patchInfo, decryptedData],
      timeout: timeout,
      logTag: 'nfcdata',
    );
  }

  /// 通用 NFC MQTT 请求-响应
  Future<Map<String, dynamic>?> _sendNfcRequest({
    required String cgmSn,
    required String methodName,
    required List<String> data,
    required Duration timeout,
    required String logTag,
  }) async {
    final mqtt = MqttManager();
    if (!mqtt.isConnected) {
      _log('MQTT 未连接，尝试连接...');
      final connected = await mqtt.connect();
      if (!connected) {
        _log('MQTT 连接失败');
        return null;
      }
    }

    final messageId = '${DateTime.now().millisecondsSinceEpoch}';
    final completer = Completer<Map<String, dynamic>?>();

    late final MqttMessageCallback callback;
    callback = (topic, msg) {
      _onNfcResponse(msg, messageId, methodName, completer, logTag);
    };
    mqtt.subscribe(cgmSn, callback);

    final payload = {
      'messageId': messageId,
      'type': _typeRequest,
      'sendTime': DateTime.now().toIso8601String(),
      'messageFrom': 'translator',
      'translatorType': 'APP',
      'content': {
        'translatorSN': cgmSn,
        'deviceType': 'Libre2',
        'methodName': methodName,
        'data': data,
      },
    };

    _log('发送 $logTag 请求, topic=$_topicNfcServer, messageId=$messageId, cgmSn=$cgmSn, method=$methodName, data=$data');
    mqtt.publish(_topicNfcServer, jsonEncode(payload));

    try {
      return await completer.future.timeout(timeout, onTimeout: () {
        _log('等待 $logTag 响应超时 (${timeout.inSeconds}s), messageId=$messageId, cgmSn=$cgmSn, method=$methodName');
        return null;
      });
    } finally {
      // 仅移除本次回调，保留 broker 订阅，避免连续请求（getinfogen -> abbottinit）间隙丢包
      mqtt.unsubscribe(cgmSn, callback: callback, keepBrokerSubscription: true);
    }
  }

  void _onNfcResponse(
    String payload,
    String messageId,
    String expectedMethod,
    Completer<Map<String, dynamic>?> completer,
    String logTag,
  ) {
    try {
      final msg = jsonDecode(payload) as Map<String, dynamic>;
      final type = msg['type']?.toString();
      if (type != _typeResponse) return;

      final responseMessageId = msg['messageId']?.toString();
      final bool messageIdMatched = responseMessageId == messageId;

      final content = msg['content'] as Map<String, dynamic>?;
      if (content == null) return;

      final method = content['methodName']?.toString();
      if (method != expectedMethod) {
        _log('忽略 $logTag 响应: method 不匹配, expected=$expectedMethod, actual=$method, messageId=$messageId');
        return;
      }

      if (!completer.isCompleted) {
        if (!messageIdMatched) {
          // 兼容 so_pre_dev: nfcResponse 的 messageId 不是请求 messageId（服务端重新生成）
          _log('警告: $logTag 响应 messageId 不匹配，回退按 method 匹配, expected=$messageId, actual=$responseMessageId');
        }
        _log('收到 $logTag 响应, method=$method, messageId=$messageId, content=$content');
        completer.complete(content);
      }
    } catch (e) {
      _log('解析 $logTag 响应失败: $e, payload=$payload');
    }
  }

  void _log(String msg) {
    LogUtil().logI(tag: _tag, msg: msg);
  }
}

/// decodeAndParse 服务端响应
class Libre2DecodeAndParseResult {
  const Libre2DecodeAndParseResult({
    required this.state,
    required this.nfcRet,
    required this.historyJson,
    required this.nowJson,
  });

  final int state;
  final String nfcRet;
  final String historyJson;
  final String nowJson;

  bool get hasGlucose => state == 3 && nfcRet == '0';
}
