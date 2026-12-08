import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/ai_history_dialogue_entity.g.dart';
import 'package:ecare_health_flutter/entity/device_video_entity.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/ai_history_dialogue_entity.g.dart';

@JsonSerializable()
class AiHistoryDialogueEntity {
  String? id;
  String? sessionId;
  String? role;
  String? content;
  String? chatType;
  String? createTime;
  List<Map<String, dynamic>> files = [];
  List<String>? suggestedQuestions;
  List<DeviceVideoEntity> deviceVideos = [];
  AgentStateEntity? agentState;
  Map<String, dynamic>? rawAgentState;

  AiHistoryDialogueEntity();

  factory AiHistoryDialogueEntity.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> root = Map<String, dynamic>.from(json);
    _liftReferencesAgentState(root);
    final entity = $AiHistoryDialogueEntityFromJson(root);
    entity.files = root['files'] == null
        ? []
        : (root['files'] as List).cast<Map<String, dynamic>>();
    if (root['agentState'] is Map) {
      final Map<String, dynamic> agentMap =
          Map<String, dynamic>.from(root['agentState'] as Map);
      entity.agentState = AgentStateEntity.fromJson(agentMap);
      entity.rawAgentState = agentMap;
    }
    if (root['suggestedQuestions'] == null) {
      entity.suggestedQuestions = [];
    } else {
      String validJson = (root['suggestedQuestions'] as String)
          .replaceAll('{', '[')
          .replaceAll('}', ']');
      entity.suggestedQuestions = List<String>.from(jsonDecode(validJson));
    }
    entity.deviceVideos = DeviceVideoEntity.listFromJson(root['deviceVideos']);
    return entity;
  }

  static void _liftReferencesAgentState(Map<String, dynamic> root) {
    if (root['agentState'] is Map) return;
    final dynamic refs = root['references'];
    if (refs is! Map) return;
    final dynamic nested = refs['agentState'];
    if (nested is Map) {
      root['agentState'] = Map<String, dynamic>.from(nested);
    }
  }

  Map<String, dynamic> toJson() => $AiHistoryDialogueEntityToJson(this);

  @override
  String toString() {
    return jsonEncode(this);
  }
}

@JsonSerializable()
class AgentStateEntity {
  //是否是模板消息
  bool? triggeredByAlert;

  /// 12 小时血糖概览：历史分析卡与 `pendingQuestion` 问卷均为 true（与告警 SOP 共用题卡/曲线字段；提交走 `/v1/glucose/overview/answer`）。
  /// 历史分析：`alertAt`、会话 `content`、`glucosePoints`、`stats` 等与告警 SOP 一致；实时曲线另见 GET `/v1/glucose/overview`。
  bool? triggeredByGlucoseOverview;
  //本次sop是否结束
  bool? sopCompleted;
  //sop类型
  String? sopType;
  //消息类型
  String? subType;
  //告警详细文案（展示在卡片顶部）
  String? detailMessage;
  //模板消息时间
  String? alertAt;
  //危险程度: MEDIUM, CRITICAL
  String? level;
  StateStatsEntity? stats;
  List<GlucosePointsEntity>? glucosePoints;

  /// 趋势图横轴范围（`/v1/chats` 的 `timeRange.startTime` / `endTime`）。
  GlucoseChartTimeRange? timeRange;
  String? analysis;

  /// 告警会话首题（GET /v1/chats 的 agentState 提供）；后续题目仅来自 [sopSessionAnswer] 的 `next_question`。
  QuestionEntity? firstQuestion;

  /// 客户端维护的已展开题目序列：首题来自 [firstQuestion]，之后每次提交答案追加 `next_question`。
  List<QuestionEntity>? questions;

  /// 为 true 时消息已落库但不展示（如 SOP 结束后触发健康建议的占位 user 消息）。
  bool? hidden;
  // SOP 进行中题目标记（来自 /v1/chats 最新记录）
  bool? sopQuestion;
  // SOP 进行状态：ongoing | done
  String? status;
  // done 原因：completed | off_topic
  String? doneReason;
  // ongoing 时的当前题目
  QuestionEntity? question;
  // 已采集答案
  Map<String, dynamic>? collected;
  // 已答题 ID 列表
  List<String>? answeredIds;

  /// 本轮概览补问 ID（`/v1/chats` 与 POST overview/answer 带回）。
  String? overviewRoundId;

  /// 概览题目过期时间，格式 `yyyy-MM-dd HH:mm:ss`；有值且当前时间 >= 该时间时不展示概览题目。
  String? overviewExpiresAt;

  /// `/v1/chats` 概览基础信息补问（与 [triggeredByGlucoseOverview] 展示卡分离下发）。
  bool? basicInfoQuestion;

  /// 概览 C1 建议消息（`/v1/glucose/overview/advice` 落库）。
  bool? overviewAdvice;

  /// 概览建议类型，如 `overview_c1`。
  String? adviceType;

  AgentStateEntity();

  /// [overviewExpiresAt] 非空且当前时间 >= 过期时间时为 true。
  bool get isOverviewExpired {
    final String raw = (overviewExpiresAt ?? '').trim();
    if (raw.isEmpty) return false;
    try {
      final String normalized =
          raw.contains('T') ? raw : raw.replaceFirst(' ', 'T');
      final DateTime expire = DateTime.parse(normalized);
      return !DateTime.now().isBefore(expire);
    } catch (_) {
      return false;
    }
  }

  factory AgentStateEntity.fromJson(Map<String, dynamic> json) {
    final AgentStateEntity e = $AgentStateEntityFromJson(json);
    e.triggeredByGlucoseOverview = json['triggeredByGlucoseOverview'] == true ||
        json['triggered_by_glucose_overview'] == true;
    e.basicInfoQuestion = json['basicInfoQuestion'] == true ||
        json['basic_info_question'] == true;
    e.sopQuestion = json['sopQuestion'] == true;
    e.status = json['status']?.toString();
    e.doneReason =
        json['done_reason']?.toString() ?? json['doneReason']?.toString();
    if (json['question'] is Map) {
      e.question = QuestionEntity.fromJson(
          Map<String, dynamic>.from(json['question'] as Map));
    }
    if (json['collected'] is Map) {
      e.collected = Map<String, dynamic>.from(json['collected'] as Map);
    }
    if (json['answered_ids'] is List) {
      e.answeredIds = (json['answered_ids'] as List)
          .map((v) => v?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
    } else if (json['answeredIds'] is List) {
      e.answeredIds = (json['answeredIds'] as List)
          .map((v) => v?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
    }
    e.timeRange = GlucoseChartTimeRange.tryFromApi(json['timeRange']);
    if (json['questions'] is List && (json['questions'] as List).isNotEmpty) {
      final List<QuestionEntity> parsed = <QuestionEntity>[];
      for (final dynamic item in json['questions'] as List) {
        if (item is! Map) continue;
        try {
          parsed.add(QuestionEntity.fromJson(Map<String, dynamic>.from(item)));
        } catch (_) {}
      }
      if (parsed.isNotEmpty) {
        e.questions = parsed;
        e.firstQuestion ??= parsed.first;
      }
    } else if (e.firstQuestion != null &&
        (e.questions == null || e.questions!.isEmpty)) {
      e.questions = <QuestionEntity>[e.firstQuestion!];
    } else if (e.question != null &&
        (e.questions == null || e.questions!.isEmpty)) {
      e.questions = <QuestionEntity>[e.question!];
      e.firstQuestion ??= e.question;
    }
    final String? roundId = json['overviewRoundId']?.toString().trim();
    if (roundId != null && roundId.isNotEmpty) {
      e.overviewRoundId = roundId;
    }
    final String? expiresAt = json['overviewExpiresAt']?.toString().trim() ??
        json['overview_expires_at']?.toString().trim();
    if (expiresAt != null && expiresAt.isNotEmpty) {
      e.overviewExpiresAt = expiresAt;
    }
    e.overviewAdvice = json['overviewAdvice'] == true;
    final String? adviceType = json['adviceType']?.toString().trim();
    if (adviceType != null && adviceType.isNotEmpty) {
      e.adviceType = adviceType;
    }
    return e;
  }

  Map<String, dynamic> toJson() => $AgentStateEntityToJson(this);

  @override
  String toString() {
    return jsonEncode(this);
  }
}

@JsonSerializable()
class StateStatsEntity {
  double? avg;
  double? max;
  double? min;
  double? triggerValue;
  String? triggerTime;
  String? extraInfo;

  StateStatsEntity();

  factory StateStatsEntity.fromJson(Map<String, dynamic> json) =>
      $StateStatsEntityFromJson(json);

  Map<String, dynamic> toJson() => $StateStatsEntityToJson(this);

  @override
  String toString() {
    return jsonEncode(this);
  }
}

/// 趋势图横轴时间范围（概览 / SOP 对话接口 `timeRange`）。
class GlucoseChartTimeRange {
  const GlucoseChartTimeRange({this.startTime, this.endTime});

  final String? startTime;
  final String? endTime;

  bool get isComplete =>
      startTime != null &&
      startTime!.isNotEmpty &&
      endTime != null &&
      endTime!.isNotEmpty;

  static GlucoseChartTimeRange? tryFromApi(dynamic raw) {
    if (raw is! Map) return null;
    final Map<String, dynamic> m = Map<String, dynamic>.from(raw);
    final String? start = m['startTime']?.toString().trim();
    final String? end = m['endTime']?.toString().trim();
    if ((start == null || start.isEmpty) && (end == null || end.isEmpty)) {
      return null;
    }
    return GlucoseChartTimeRange(startTime: start, endTime: end);
  }
}

@JsonSerializable()
class GlucosePointsEntity {
  double? value;
  String? time;

  GlucosePointsEntity();

  factory GlucosePointsEntity.fromJson(Map<String, dynamic> json) =>
      $GlucosePointsEntityFromJson(json);

  Map<String, dynamic> toJson() => $GlucosePointsEntityToJson(this);

  @override
  String toString() {
    return jsonEncode(this);
  }
}

@JsonSerializable()
class QuestionEntity {
  String? id;
  String? category;
  String? question;
  String? type;
  bool? required;
  List<OptionsEntity>? options;
  String? source_question_id;
  Map<String, List<OptionsEntity>>? dose_options_map;
  String? upload_hint;
  String? placeholder;
  List<MultiInputsEntity>? multi_inputs;

  QuestionEntity();

  factory QuestionEntity.fromJson(Map<String, dynamic> json) =>
      $QuestionEntityFromJson(json);

  /// SOP `/v1/sop/answer` 的 `next_question` 字段解析（补齐题干别名）。
  factory QuestionEntity.fromSopApiMap(Map<String, dynamic> raw) {
    final QuestionEntity q = QuestionEntity.fromJson(raw);
    if ((q.question ?? '').trim().isNotEmpty) {
      return q;
    }
    for (final String k in <String>[
      'questionText',
      'question_text',
      'title',
      'stem',
      'text',
      'content',
      'label',
    ]) {
      final dynamic v = raw[k];
      if (v != null && v.toString().trim().isNotEmpty) {
        q.question = v.toString().trim();
        break;
      }
    }
    return q;
  }

  Map<String, dynamic> toJson() => $QuestionEntityToJson(this);

  @override
  String toString() {
    return jsonEncode(this);
  }
}

@JsonSerializable()
class OptionsEntity {
  String? value;
  String? label;

  OptionsEntity();

  factory OptionsEntity.fromJson(Map<String, dynamic> json) =>
      $OptionsEntityFromJson(json);

  Map<String, dynamic> toJson() => $OptionsEntityToJson(this);

  @override
  String toString() {
    return jsonEncode(this);
  }
}

@JsonSerializable()
class MultiInputsEntity {
  String? key;
  String? label;
  String? unit;
  String? placeholder;

  MultiInputsEntity();

  factory MultiInputsEntity.fromJson(Map<String, dynamic> json) =>
      $MultiInputsEntityFromJson(json);

  Map<String, dynamic> toJson() => $MultiInputsEntityToJson(this);

  @override
  String toString() {
    return jsonEncode(this);
  }
}
