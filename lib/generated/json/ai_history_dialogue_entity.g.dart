import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/ai_history_dialogue_entity.dart';

AiHistoryDialogueEntity $AiHistoryDialogueEntityFromJson(
    Map<String, dynamic> json) {
  final AiHistoryDialogueEntity aiHistoryDialogueEntity =
      AiHistoryDialogueEntity();
  final String? id = jsonConvert.convert<String>(json['id']);
  if (id != null) {
    aiHistoryDialogueEntity.id = id;
  }
  final String? sessionId = jsonConvert.convert<String>(json['sessionId']);
  if (sessionId != null) {
    aiHistoryDialogueEntity.sessionId = sessionId;
  }
  final String? role = jsonConvert.convert<String>(json['role']);
  if (role != null) {
    aiHistoryDialogueEntity.role = role;
  }
  final String? content = jsonConvert.convert<String>(json['content']);
  if (content != null) {
    aiHistoryDialogueEntity.content = content;
  }
  final String? chatType = jsonConvert.convert<String>(json['chatType']);
  if (chatType != null) {
    aiHistoryDialogueEntity.chatType = chatType;
  }
  final String? createTime = jsonConvert.convert<String>(json['createTime']);
  if (createTime != null) {
    aiHistoryDialogueEntity.createTime = createTime;
  }
  final AgentStateEntity? agentState =
      jsonConvert.convert<AgentStateEntity>(json['agentState']);
  if (agentState != null) {
    aiHistoryDialogueEntity.agentState = agentState;
  }
  return aiHistoryDialogueEntity;
}

Map<String, dynamic> $AiHistoryDialogueEntityToJson(
    AiHistoryDialogueEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['id'] = entity.id;
  data['sessionId'] = entity.sessionId;
  data['role'] = entity.role;
  data['content'] = entity.content;
  data['chatType'] = entity.chatType;
  data['createTime'] = entity.createTime;
  data['agentState'] = entity.agentState?.toJson();
  return data;
}

extension AiHistoryDialogueEntityExtension on AiHistoryDialogueEntity {
  AiHistoryDialogueEntity copyWith({
    String? id,
    String? sessionId,
    String? role,
    String? content,
    String? chatType,
    String? createTime,
    AgentStateEntity? agentState,
  }) {
    return AiHistoryDialogueEntity()
      ..id = id ?? this.id
      ..sessionId = sessionId ?? this.sessionId
      ..role = role ?? this.role
      ..content = content ?? this.content
      ..chatType = chatType ?? this.chatType
      ..createTime = createTime ?? this.createTime
      ..agentState = agentState ?? this.agentState;
  }
}

AgentStateEntity $AgentStateEntityFromJson(Map<String, dynamic> json) {
  final AgentStateEntity agentStateEntity = AgentStateEntity();
  final bool? triggeredByAlert =
      jsonConvert.convert<bool>(json['triggeredByAlert']);
  if (triggeredByAlert != null) {
    agentStateEntity.triggeredByAlert = triggeredByAlert;
  }
  final bool? triggeredByGlucoseOverview =
      jsonConvert.convert<bool>(json['triggeredByGlucoseOverview']);
  if (triggeredByGlucoseOverview != null) {
    agentStateEntity.triggeredByGlucoseOverview = triggeredByGlucoseOverview;
  }
  final bool? sopCompleted = jsonConvert.convert<bool>(json['sopCompleted']);
  if (sopCompleted != null) {
    agentStateEntity.sopCompleted = sopCompleted;
  }
  final String? sopType = jsonConvert.convert<String>(json['sopType']);
  if (sopType != null) {
    agentStateEntity.sopType = sopType;
  }
  final String? subType = jsonConvert.convert<String>(json['subType']);
  if (subType != null) {
    agentStateEntity.subType = subType;
  }
  final String? alertAt = jsonConvert.convert<String>(json['alertAt']);
  if (alertAt != null) {
    agentStateEntity.alertAt = alertAt;
  }
  final String? level = jsonConvert.convert<String>(json['level']);
  if (level != null) {
    agentStateEntity.level = level;
  }
  final StateStatsEntity? stats =
      jsonConvert.convert<StateStatsEntity>(json['stats']);
  if (stats != null) {
    agentStateEntity.stats = stats;
  }
  final List<GlucosePointsEntity>? glucosePoints = (json['glucosePoints']
          as List<dynamic>?)
      ?.map((e) =>
          jsonConvert.convert<GlucosePointsEntity>(e) as GlucosePointsEntity)
      .toList();
  if (glucosePoints != null) {
    agentStateEntity.glucosePoints = glucosePoints;
  }
  final String? analysis = jsonConvert.convert<String>(json['analysis']);
  if (analysis != null) {
    agentStateEntity.analysis = analysis;
  }
  final bool? hidden = jsonConvert.convert<bool>(json['hidden']);
  if (hidden != null) {
    agentStateEntity.hidden = hidden;
  }
  if (json['firstQuestion'] != null) {
    final QuestionEntity? firstQuestion =
        jsonConvert.convert<QuestionEntity>(json['firstQuestion']);
    if (firstQuestion != null) {
      agentStateEntity.firstQuestion = firstQuestion;
    }
  }
  final String? overviewRoundId =
      jsonConvert.convert<String>(json['overviewRoundId']);
  if (overviewRoundId != null) {
    agentStateEntity.overviewRoundId = overviewRoundId;
  }
  final String? overviewExpiresAt =
      jsonConvert.convert<String>(json['overviewExpiresAt']);
  if (overviewExpiresAt != null) {
    agentStateEntity.overviewExpiresAt = overviewExpiresAt;
  }
  return agentStateEntity;
}

Map<String, dynamic> $AgentStateEntityToJson(AgentStateEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['triggeredByAlert'] = entity.triggeredByAlert;
  data['triggeredByGlucoseOverview'] = entity.triggeredByGlucoseOverview;
  data['sopCompleted'] = entity.sopCompleted;
  data['sopType'] = entity.sopType;
  data['subType'] = entity.subType;
  data['alertAt'] = entity.alertAt;
  data['level'] = entity.level;
  data['stats'] = entity.stats?.toJson();
  data['glucosePoints'] = entity.glucosePoints?.map((v) => v.toJson()).toList();
  data['analysis'] = entity.analysis;
  data['firstQuestion'] = entity.firstQuestion?.toJson();
  data['questions'] = entity.questions?.map((v) => v.toJson()).toList();
  data['overviewRoundId'] = entity.overviewRoundId;
  data['overviewExpiresAt'] = entity.overviewExpiresAt;
  return data;
}

extension AgentStateEntityExtension on AgentStateEntity {
  AgentStateEntity copyWith({
    bool? triggeredByAlert,
    bool? triggeredByGlucoseOverview,
    bool? sopCompleted,
    String? sopType,
    String? subType,
    String? alertAt,
    String? level,
    StateStatsEntity? stats,
    List<GlucosePointsEntity>? glucosePoints,
    String? analysis,
    QuestionEntity? firstQuestion,
    List<QuestionEntity>? questions,
    String? overviewRoundId,
    String? overviewExpiresAt,
  }) {
    return AgentStateEntity()
      ..triggeredByAlert = triggeredByAlert ?? this.triggeredByAlert
      ..triggeredByGlucoseOverview =
          triggeredByGlucoseOverview ?? this.triggeredByGlucoseOverview
      ..sopCompleted = sopCompleted ?? this.sopCompleted
      ..sopType = sopType ?? this.sopType
      ..subType = subType ?? this.subType
      ..alertAt = alertAt ?? this.alertAt
      ..level = level ?? this.level
      ..stats = stats ?? this.stats
      ..glucosePoints = glucosePoints ?? this.glucosePoints
      ..analysis = analysis ?? this.analysis
      ..firstQuestion = firstQuestion ?? this.firstQuestion
      ..questions = questions ?? this.questions
      ..overviewRoundId = overviewRoundId ?? this.overviewRoundId
      ..overviewExpiresAt = overviewExpiresAt ?? this.overviewExpiresAt;
  }
}

StateStatsEntity $StateStatsEntityFromJson(Map<String, dynamic> json) {
  final StateStatsEntity stateStatsEntity = StateStatsEntity();
  final double? avg = jsonConvert.convert<double>(json['avg']);
  if (avg != null) {
    stateStatsEntity.avg = avg;
  }
  final double? max = jsonConvert.convert<double>(json['max']);
  if (max != null) {
    stateStatsEntity.max = max;
  }
  final double? min = jsonConvert.convert<double>(json['min']);
  if (min != null) {
    stateStatsEntity.min = min;
  }
  final double? triggerValue =
      jsonConvert.convert<double>(json['triggerValue']);
  if (triggerValue != null) {
    stateStatsEntity.triggerValue = triggerValue;
  }
  final String? triggerTime = jsonConvert.convert<String>(json['triggerTime']);
  if (triggerTime != null) {
    stateStatsEntity.triggerTime = triggerTime;
  }
  final String? extraInfo = jsonConvert.convert<String>(json['extraInfo']);
  if (extraInfo != null) {
    stateStatsEntity.extraInfo = extraInfo;
  }
  return stateStatsEntity;
}

Map<String, dynamic> $StateStatsEntityToJson(StateStatsEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['avg'] = entity.avg;
  data['max'] = entity.max;
  data['min'] = entity.min;
  data['triggerValue'] = entity.triggerValue;
  data['triggerTime'] = entity.triggerTime;
  data['extraInfo'] = entity.extraInfo;
  return data;
}

extension StateStatsEntityExtension on StateStatsEntity {
  StateStatsEntity copyWith({
    double? avg,
    double? max,
    double? min,
    double? triggerValue,
    String? triggerTime,
    String? extraInfo,
  }) {
    return StateStatsEntity()
      ..avg = avg ?? this.avg
      ..max = max ?? this.max
      ..min = min ?? this.min
      ..triggerValue = triggerValue ?? this.triggerValue
      ..triggerTime = triggerTime ?? this.triggerTime
      ..extraInfo = extraInfo ?? this.extraInfo;
  }
}

GlucosePointsEntity $GlucosePointsEntityFromJson(Map<String, dynamic> json) {
  final GlucosePointsEntity glucosePointsEntity = GlucosePointsEntity();
  final double? value = jsonConvert.convert<double>(json['value']);
  if (value != null) {
    glucosePointsEntity.value = value;
  }
  final String? time = jsonConvert.convert<String>(json['time']);
  if (time != null) {
    glucosePointsEntity.time = time;
  }
  return glucosePointsEntity;
}

Map<String, dynamic> $GlucosePointsEntityToJson(GlucosePointsEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['value'] = entity.value;
  data['time'] = entity.time;
  return data;
}

extension GlucosePointsEntityExtension on GlucosePointsEntity {
  GlucosePointsEntity copyWith({
    double? value,
    String? time,
  }) {
    return GlucosePointsEntity()
      ..value = value ?? this.value
      ..time = time ?? this.time;
  }
}

QuestionEntity $QuestionEntityFromJson(Map<String, dynamic> json) {
  final QuestionEntity questionEntity = QuestionEntity();
  final String? id = jsonConvert.convert<String>(json['id']);
  if (id != null) {
    questionEntity.id = id;
  }
  final String? category = jsonConvert.convert<String>(json['category']);
  if (category != null) {
    questionEntity.category = category;
  }
  final String? question = jsonConvert.convert<String>(json['question']);
  if (question != null) {
    questionEntity.question = question;
  }
  final String? type = jsonConvert.convert<String>(json['type']);
  if (type != null) {
    questionEntity.type = type;
  }
  final bool? required = jsonConvert.convert<bool>(json['required']);
  if (required != null) {
    questionEntity.required = required;
  }
  final List<OptionsEntity>? options = (json['options'] as List<dynamic>?)
      ?.map((e) => jsonConvert.convert<OptionsEntity>(e) as OptionsEntity)
      .toList();
  if (options != null) {
    questionEntity.options = options;
  }
  final String? source_question_id =
      jsonConvert.convert<String>(json['source_question_id']);
  if (source_question_id != null) {
    questionEntity.source_question_id = source_question_id;
  }
  if (json['dose_options_map'] is Map) {
    final Map<String, List<OptionsEntity>> map =
        <String, List<OptionsEntity>>{};
    final Map<dynamic, dynamic> raw =
        json['dose_options_map'] as Map<dynamic, dynamic>;
    raw.forEach((dynamic key, dynamic value) {
      final String k = key?.toString() ?? '';
      if (k.isEmpty) return;
      if (value is List) {
        map[k] = value
            .map((e) => jsonConvert.convert<OptionsEntity>(e))
            .where((e) => e != null)
            .cast<OptionsEntity>()
            .toList();
      }
    });
    questionEntity.dose_options_map = map;
  }
  final String? upload_hint = jsonConvert.convert<String>(json['upload_hint']);
  if (upload_hint != null) {
    questionEntity.upload_hint = upload_hint;
  }
  final String? placeholder = jsonConvert.convert<String>(json['placeholder']);
  if (placeholder != null) {
    questionEntity.placeholder = placeholder;
  }
  final List<MultiInputsEntity>? multi_inputs = (json['multi_inputs']
          as List<dynamic>?)
      ?.map(
          (e) => jsonConvert.convert<MultiInputsEntity>(e) as MultiInputsEntity)
      .toList();
  if (multi_inputs != null) {
    questionEntity.multi_inputs = multi_inputs;
  }
  return questionEntity;
}

Map<String, dynamic> $QuestionEntityToJson(QuestionEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['id'] = entity.id;
  data['category'] = entity.category;
  data['question'] = entity.question;
  data['type'] = entity.type;
  data['required'] = entity.required;
  data['options'] = entity.options?.map((v) => v.toJson()).toList();
  data['source_question_id'] = entity.source_question_id;
  data['dose_options_map'] = entity.dose_options_map
      ?.map((k, v) => MapEntry(k, v.map((e) => e.toJson()).toList()));
  data['upload_hint'] = entity.upload_hint;
  data['placeholder'] = entity.placeholder;
  data['multi_inputs'] = entity.multi_inputs?.map((v) => v.toJson()).toList();
  return data;
}

extension QuestionEntityExtension on QuestionEntity {
  QuestionEntity copyWith({
    String? id,
    String? category,
    String? question,
    String? type,
    bool? required,
    List<OptionsEntity>? options,
    String? source_question_id,
    Map<String, List<OptionsEntity>>? dose_options_map,
    String? upload_hint,
    String? placeholder,
    List<MultiInputsEntity>? multi_inputs,
  }) {
    return QuestionEntity()
      ..id = id ?? this.id
      ..category = category ?? this.category
      ..question = question ?? this.question
      ..type = type ?? this.type
      ..required = required ?? this.required
      ..options = options ?? this.options
      ..source_question_id = source_question_id ?? this.source_question_id
      ..dose_options_map = dose_options_map ?? this.dose_options_map
      ..upload_hint = upload_hint ?? this.upload_hint
      ..placeholder = placeholder ?? this.placeholder
      ..multi_inputs = multi_inputs ?? this.multi_inputs;
  }
}

OptionsEntity $OptionsEntityFromJson(Map<String, dynamic> json) {
  final OptionsEntity optionsEntity = OptionsEntity();
  final String? value = jsonConvert.convert<String>(json['value']);
  if (value != null) {
    optionsEntity.value = value;
  }
  final String? label = jsonConvert.convert<String>(json['label']);
  if (label != null) {
    optionsEntity.label = label;
  }
  return optionsEntity;
}

Map<String, dynamic> $OptionsEntityToJson(OptionsEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['value'] = entity.value;
  data['label'] = entity.label;
  return data;
}

extension OptionsEntityExtension on OptionsEntity {
  OptionsEntity copyWith({
    String? value,
    String? label,
  }) {
    return OptionsEntity()
      ..value = value ?? this.value
      ..label = label ?? this.label;
  }
}

MultiInputsEntity $MultiInputsEntityFromJson(Map<String, dynamic> json) {
  final MultiInputsEntity multiInputsEntity = MultiInputsEntity();
  final String? key = jsonConvert.convert<String>(json['key']);
  if (key != null) {
    multiInputsEntity.key = key;
  }
  final String? label = jsonConvert.convert<String>(json['label']);
  if (label != null) {
    multiInputsEntity.label = label;
  }
  final String? unit = jsonConvert.convert<String>(json['unit']);
  if (unit != null) {
    multiInputsEntity.unit = unit;
  }
  final String? placeholder = jsonConvert.convert<String>(json['placeholder']);
  if (placeholder != null) {
    multiInputsEntity.placeholder = placeholder;
  }
  return multiInputsEntity;
}

Map<String, dynamic> $MultiInputsEntityToJson(MultiInputsEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['key'] = entity.key;
  data['label'] = entity.label;
  data['unit'] = entity.unit;
  data['placeholder'] = entity.placeholder;
  return data;
}

extension MultiInputsEntityExtension on MultiInputsEntity {
  MultiInputsEntity copyWith({
    String? key,
    String? label,
    String? unit,
    String? placeholder,
  }) {
    return MultiInputsEntity()
      ..key = key ?? this.key
      ..label = label ?? this.label
      ..unit = unit ?? this.unit
      ..placeholder = placeholder ?? this.placeholder;
  }
}
