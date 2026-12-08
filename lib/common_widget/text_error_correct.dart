import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

/// 火山方舟 Responses API：对 ASR 识别文本做错别字纠错。
class TextErrorCorrect {
  static const String _logTag = 'TextErrorCorrect';
  /// 编译时注入：`--dart-define=VOLC_ARK_API_KEY=...`
  static const String _apiKey = String.fromEnvironment('VOLC_ARK_API_KEY');
  static const String modelId = 'doubao-seed-2-0-mini-260428';
  static const String baseUrl =
      'https://ark.cn-beijing.volces.com/api/v3/responses';

  static Dio _dio() {
    return Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
        sendTimeout: const Duration(seconds: 10),
        headers: <String, dynamic>{
          if (_apiKey.isNotEmpty) 'Authorization': 'Bearer $_apiKey',
          'Content-Type': 'application/json',
        },
      ),
    );
  }

  /// 修正 [sourceText] 中的错别字；失败时返回原文。
  static Future<String> correctText(String sourceText) async {
    final String trimmed = sourceText.trim();
    if (trimmed.isEmpty) return sourceText;
    if (_apiKey.isEmpty) {
      LogUtil().logD(
        tag: _logTag,
        msg: 'VOLC_ARK_API_KEY 未配置，跳过文本纠错',
      );
      return sourceText;
    }

    final String prompt = '''
请修正文本中的错别字、同音字、用词错误，严格保留原文语义、语序，不要增删内容、不要总结、不要改写语句：
$trimmed
''';

    try {
      final Response<dynamic> response = await _dio().post<dynamic>(
        baseUrl,
        data: <String, dynamic>{
          'model': modelId,
          'thinking': <String, String>{'type': 'disabled'},
          'input': <Map<String, dynamic>>[
            <String, dynamic>{
              'role': 'user',
              'content': <Map<String, String>>[
                <String, String>{
                  'type': 'input_text',
                  'text': prompt,
                },
              ],
            },
          ],
        },
      );

      if (response.statusCode == 200 && response.data != null) {
        final Map<String, dynamic> res = response.data is Map<String, dynamic>
            ? response.data as Map<String, dynamic>
            : Map<String, dynamic>.from(
                jsonDecode(response.data.toString()) as Map,
              );
        final String? corrected = _extractOutputText(res);
        if (corrected != null && corrected.trim().isNotEmpty) {
          final String result = corrected.trim();
          print('TextErrorCorrect 纠错后文字: $result');
          LogUtil().logD(
            tag: _logTag,
            msg:
                'correctText ok rawLen=${trimmed.length} correctedLen=${result.length}',
          );
          return result;
        }
        LogUtil().logD(tag: _logTag, msg: 'correctText empty output, fallback');
        return sourceText;
      }

      LogUtil().logE(
        tag: _logTag,
        msg: 'correctText http ${response.statusCode}: ${response.data}',
      );
      return sourceText;
    } catch (e, stack) {
      LogUtil().logE(tag: _logTag, msg: 'correctText error: $e\n$stack');
      return sourceText;
    }
  }

  static String? _extractOutputText(Map<String, dynamic> res) {
    final dynamic output = res['output'];
    if (output is! List) return null;

    for (final dynamic item in output.reversed) {
      if (item is! Map) continue;
      if (item['type']?.toString() != 'message') continue;
      final dynamic content = item['content'];
      if (content is! List) continue;
      for (final dynamic part in content) {
        if (part is! Map) continue;
        if (part['type']?.toString() != 'output_text') continue;
        final String? text = part['text']?.toString();
        if (text != null && text.isNotEmpty) return text;
      }
    }
    return null;
  }
}
