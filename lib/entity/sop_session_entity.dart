import 'package:ecare_health_flutter/entity/ai_history_dialogue_entity.dart';

/// POST `/v1/sop/answer` 解析结果
class SopSessionAnswerResult {
  final String status;
  final QuestionEntity? nextQuestion;
  final Map<String, dynamic> collected;
  final String doneReason;

  const SopSessionAnswerResult({
    required this.status,
    this.nextQuestion,
    this.collected = const <String, dynamic>{},
    this.doneReason = 'completed',
  });

  bool get isOngoing => status == 'ongoing';
  bool get isDone => status == 'done';

  static SopSessionAnswerResult? fromApiData(Map<String, dynamic> data) {
    final String status = data['status']?.toString() ?? '';
    if (status == 'ongoing') {
      QuestionEntity? nextQuestion;
      final dynamic nq = data['next_question'];
      if (nq is Map) {
        nextQuestion = QuestionEntity.fromSopApiMap(
          Map<String, dynamic>.from(nq),
        );
      }
      return SopSessionAnswerResult(
        status: status,
        nextQuestion: nextQuestion,
      );
    }
    if (status == 'done') {
      Map<String, dynamic> collected = <String, dynamic>{};
      final dynamic coll = data['collected'];
      if (coll is Map) {
        collected = Map<String, dynamic>.from(coll);
      }
      return SopSessionAnswerResult(
        status: status,
        collected: collected,
        doneReason: data['done_reason']?.toString() ?? 'completed',
      );
    }
    return null;
  }
}

/// SOP `/v1/sop/complete` 返回的感谢语（用于追加助手消息）
class SopThanksMessage {
  final String role;
  final String content;
  final AgentStateEntity? agentState;
  final bool hidden;

  const SopThanksMessage({
    this.role = 'assistant',
    required this.content,
    this.agentState,
    this.hidden = false,
  });

  static SopThanksMessage? tryParseFromCompleteRoot(Map<String, dynamic> root) {
    final dynamic thanksRaw = root['thanksMessage'] ??
        root['thanks_message'] ??
        (root['data'] is Map
            ? (root['data'] as Map)['thanksMessage']
            : null) ??
        (root['data'] is Map
            ? (root['data'] as Map)['thanks_message']
            : null);
    if (thanksRaw is! Map) {
      return null;
    }
    final Map<String, dynamic> thanks =
        Map<String, dynamic>.from(thanksRaw);
    final dynamic agentRaw = thanks['agentState'];
    AgentStateEntity? agentState;
    if (agentRaw is Map) {
      agentState = AgentStateEntity.fromJson(
        Map<String, dynamic>.from(agentRaw),
      );
    }
    final bool hidden =
        agentRaw is Map && agentRaw['hidden'] == true;
    return SopThanksMessage(
      role: thanks['role']?.toString() ?? 'assistant',
      content: thanks['content']?.toString() ?? '',
      agentState: agentState,
      hidden: hidden,
    );
  }
}

/// POST `/v1/sop/complete` 解析结果
class SopCompleteResult {
  final SopThanksMessage? thanksMessage;

  const SopCompleteResult({this.thanksMessage});

  static SopCompleteResult fromApiRoot(Map<String, dynamic> root) {
    return SopCompleteResult(
      thanksMessage: SopThanksMessage.tryParseFromCompleteRoot(root),
    );
  }
}
