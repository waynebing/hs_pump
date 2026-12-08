import 'package:ecare_health_flutter/entity/device_video_entity.dart';

/// AI 聊天 SSE 单帧（`/v1/chat`、`/v1/sop/advice` 等流式接口）
class AiChatStreamChunk {
  final String type;
  final String answer;

  /// 结束帧完整正文（概览 C1 / 部分 SOP 接口使用 `full_answer`）。
  final String fullAnswer;
  final bool done;
  final List<String> suggestedQuestions;
  final List<DeviceVideoEntity> deviceVideos;
  final dynamic error;

  const AiChatStreamChunk({
    this.type = '',
    this.answer = '',
    this.fullAnswer = '',
    this.done = false,
    this.suggestedQuestions = const <String>[],
    this.deviceVideos = const <DeviceVideoEntity>[],
    this.error,
  });

  /// 兼容 OpenAI `choices.delta.content`、顶层 `chunk`、以及业务 `type`+`answer` 格式。
  static AiChatStreamChunk fromSseMap(Map<String, dynamic> raw) {
    String answer = raw['answer']?.toString() ?? '';
    if (answer.isEmpty) {
      final dynamic choices = raw['choices'];
      if (choices is List && choices.isNotEmpty) {
        final dynamic c0 = choices.first;
        if (c0 is Map) {
          final dynamic delta = c0['delta'];
          if (delta is Map && delta['content'] != null) {
            answer = delta['content'].toString();
          }
        }
      }
    }
    if (answer.isEmpty) {
      final dynamic delta = raw['delta'];
      if (delta is Map && delta['content'] != null) {
        answer = delta['content'].toString();
      } else if (delta is String && delta.trim().isNotEmpty) {
        answer = delta.trim();
      }
    }
    if (answer.isEmpty) {
      final dynamic c = raw['content'];
      if (c is String && c.trim().isNotEmpty) {
        answer = c.trim();
      }
    }

    String type = (raw['type']?.toString() ?? '').toLowerCase();
    if (raw.containsKey('chunk')) {
      answer = raw['chunk']?.toString() ?? answer;
      type = 'text';
    } else if (answer.isNotEmpty &&
        type.isEmpty &&
        !raw.containsKey('choices')) {
      type = 'text';
    }

    final List<String> suggested = <String>[];
    final dynamic sq = raw['suggested_questions'];
    if (sq is List) {
      for (final dynamic item in sq) {
        final String s = item?.toString() ?? '';
        if (s.isNotEmpty) {
          suggested.add(s);
        }
      }
    }

    final String fullAnswer = raw['full_answer']?.toString() ?? '';

    return AiChatStreamChunk(
      type: type,
      answer: answer,
      fullAnswer: fullAnswer,
      done: raw['done'] == true,
      suggestedQuestions: suggested,
      deviceVideos: DeviceVideoEntity.listFromJson(raw['deviceVideos']),
      error: raw['error'],
    );
  }
}
