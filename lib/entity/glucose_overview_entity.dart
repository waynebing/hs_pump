import 'dart:convert';

import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/entity/ai_history_dialogue_entity.dart';

/// 血糖概览卡片（GET `/v1/glucose/overview` 展示用）
class GlucoseOverviewCardData {
  final String headerTimeText;
  final String summary;
  final List<GlucosePointsEntity> points;
  final double lowThreshold;
  final double highThreshold;
  final bool dataInsufficient;
  /// 是否已绑定 CGM 设备（overview 接口 `isDeviceBound`）。
  final bool isDeviceBound;
  final QuestionEntity? pendingQuestion;
  /// 本轮概览补问 ID（与 `pendingQuestion` 配套，用于 answer / advice）。
  final String? overviewRoundId;
  /// 概览题目过期时间，格式 `yyyy-MM-dd HH:mm:ss`（来自 data / agentState）。
  final String? overviewExpiresAt;
  /// `none` / `ongoing` / `done`
  final String? overviewStatus;
  /// 补问完成后是否需要生成 C1 建议。
  final bool needsOverviewAdvice;
  /// 趋势图横轴范围（`timeRange.startTime` / `endTime`）。
  final GlucoseChartTimeRange? timeRange;

  GlucoseOverviewCardData({
    required this.headerTimeText,
    required this.summary,
    required this.points,
    required this.lowThreshold,
    required this.highThreshold,
    required this.dataInsufficient,
    required this.isDeviceBound,
    this.pendingQuestion,
    this.overviewRoundId,
    this.overviewExpiresAt,
    this.overviewStatus,
    this.needsOverviewAdvice = false,
    this.timeRange,
  });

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

  static GlucoseOverviewCardData fromApiMap(Map<String, dynamic> data) {
    final String summary = (data['summary'] ?? '').toString();
    final bool dataInsufficient = data['dataInsufficient'] == true;
    final bool isDeviceBound = data['isDeviceBound'] == true;
    String headerTimeText = '';
    final String? alertAtIso = data['alertAt']?.toString().trim();
    if (alertAtIso != null && alertAtIso.isNotEmpty) {
      headerTimeText = MyDateUtil.formatMonthDayHm(alertAtIso);
    }

    double lowThreshold = 3.9;
    double highThreshold = 10.0;
    final dynamic statsRaw = data['stats'];
    if (statsRaw is Map) {
      final Map<String, dynamic> stats = Map<String, dynamic>.from(statsRaw);
      lowThreshold = (stats['lowThreshold'] as num?)?.toDouble() ?? lowThreshold;
      highThreshold = (stats['highThreshold'] as num?)?.toDouble() ?? highThreshold;
    }

    final List<GlucosePointsEntity> points = <GlucosePointsEntity>[];
    final dynamic cgm = data['cgmData'];
    if (cgm is List) {
      for (final dynamic row in cgm) {
        if (row is! Map) continue;
        final Map<String, dynamic> m = Map<String, dynamic>.from(row);
        final String? t = m['t']?.toString();
        final num? v = m['v'] as num?;
        if (t == null || t.isEmpty) continue;
        points.add(
          GlucosePointsEntity()
            ..time = t
            ..value = v?.toDouble(),
        );
      }
    }

    QuestionEntity? pendingQuestion;
    final dynamic pq = data['pendingQuestion'];
    if (pq is Map && pq.isNotEmpty) {
      pendingQuestion = QuestionEntity.fromJson(Map<String, dynamic>.from(pq));
    }

    String? overviewExpiresAt = data['overviewExpiresAt']?.toString().trim();
    final dynamic agentStateRaw = data['agentState'];
    if ((overviewExpiresAt == null || overviewExpiresAt.isEmpty) &&
        agentStateRaw is Map) {
      overviewExpiresAt =
          agentStateRaw['overviewExpiresAt']?.toString().trim();
    }
    if (overviewExpiresAt != null && overviewExpiresAt.isEmpty) {
      overviewExpiresAt = null;
    }

    return GlucoseOverviewCardData(
      headerTimeText: headerTimeText,
      summary: summary,
      points: points,
      lowThreshold: lowThreshold,
      highThreshold: highThreshold,
      dataInsufficient: dataInsufficient,
      isDeviceBound: isDeviceBound,
      pendingQuestion: pendingQuestion,
      overviewRoundId: data['overviewRoundId']?.toString(),
      overviewExpiresAt: overviewExpiresAt,
      overviewStatus: data['overviewStatus']?.toString(),
      needsOverviewAdvice: data['needsOverviewAdvice'] == true,
      timeRange: GlucoseChartTimeRange.tryFromApi(data['timeRange']),
    );
  }

  /// 判断是否像 `/v1/glucose/overview` 返回的 `data` 载荷（用于历史条目识别）。
  static bool mapLooksLikeGlucoseOverviewData(Map<String, dynamic> m) {
    if (m.containsKey('cgmData')) return true;
    if (m.containsKey('summary')) {
      return m.containsKey('stats') || m.containsKey('timeRange') || m.containsKey('alertAt');
    }
    return false;
  }

  /// 从 `/v1/chats` 解析嵌入式 overview JSON（旧格式兜底）；历史 12 小时概览已改由 `agentState.triggeredByGlucoseOverview` + SOP 字段渲染。
  static GlucoseOverviewCardData? tryParseHistoryDialogue(AiHistoryDialogueEntity item) {
    Map<String, dynamic>? m = _glucoseOverviewPayloadFromHistoryItem(item);
    if (m == null || !mapLooksLikeGlucoseOverviewData(m)) return null;
    try {
      return fromApiMap(m);
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic>? _glucoseOverviewPayloadFromHistoryItem(AiHistoryDialogueEntity item) {
    Map<String, dynamic>? fromJson(String? raw) {
      if (raw == null || raw.trim().isEmpty) return null;
      final String t = raw.trim();
      if (!t.startsWith('{')) return null;
      try {
        final decoded = jsonDecode(t);
        if (decoded is Map<String, dynamic>) return Map<String, dynamic>.from(decoded);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
      return null;
    }

    final String ct = (item.chatType ?? '').trim();
    final String lc = ct.toLowerCase();

    Map<String, dynamic>? m = fromJson(item.content);

    final Map<String, dynamic>? rawAs = item.rawAgentState;

    Map<String, dynamic>? tryNestUnderRaw(String key) {
      if (rawAs == null) return null;
      final dynamic v = rawAs[key];
      if (v is Map<String, dynamic>) return Map<String, dynamic>.from(v);
      if (v is Map) return Map<String, dynamic>.from(v);
      return null;
    }

    if (m == null) {
      m = tryNestUnderRaw('glucoseOverviewData') ??
          tryNestUnderRaw('glucoseOverview') ??
          tryNestUnderRaw('overview');
      if (m != null && !mapLooksLikeGlucoseOverviewData(m)) m = null;
    }

    if (m == null) {
      final Map<String, dynamic>? dataNest = tryNestUnderRaw('data');
      if (dataNest != null && mapLooksLikeGlucoseOverviewData(dataNest)) m = dataNest;
    }

    final bool hintedByChatType = ct.isNotEmpty &&
        (lc == 'glucose_overview' ||
            lc.endsWith('glucose_overview') ||
            (lc.contains('glucose') && lc.contains('overview')));

    if (m != null) {
      if (hintedByChatType || mapLooksLikeGlucoseOverviewData(m)) return m;
    }
    if (hintedByChatType) {
      for (final String key in ['glucoseOverviewData', 'data', 'overview', 'payload']) {
        final Map<String, dynamic>? cand = tryNestUnderRaw(key);
        if (cand != null && mapLooksLikeGlucoseOverviewData(cand)) return cand;
      }
    }
    return null;
  }
}

/// POST `/v1/glucose/overview/answer` 解析结果
class GlucoseOverviewAnswerResult {
  final int businessCode;
  final bool done;
  final bool adviceRequired;
  final String? status;
  final String? doneReason;
  final String? overviewRoundId;
  final String? adviceType;
  final QuestionEntity? nextQuestion;
  final Map<String, dynamic>? collected;

  GlucoseOverviewAnswerResult({
    this.businessCode = 0,
    required this.done,
    this.adviceRequired = false,
    this.status,
    this.doneReason,
    this.overviewRoundId,
    this.adviceType,
    this.nextQuestion,
    this.collected,
  });

  factory GlucoseOverviewAnswerResult.fromApiRoot(Map<String, dynamic> root) {
    final int biz = _readBizCode(root);
    final dynamic data = root['data'];
    if (data is! Map) {
      return GlucoseOverviewAnswerResult(businessCode: biz, done: true);
    }
    final Map<String, dynamic> d = Map<String, dynamic>.from(data);
    QuestionEntity? nextQuestion;
    final dynamic nq = d['nextQuestion'];
    if (nq is Map && nq.isNotEmpty) {
      nextQuestion = QuestionEntity.fromJson(Map<String, dynamic>.from(nq));
    }
    Map<String, dynamic>? collected;
    final dynamic col = d['collected'];
    if (col is Map) {
      collected = Map<String, dynamic>.from(col);
    }
    return GlucoseOverviewAnswerResult(
      businessCode: biz,
      done: d['done'] == true,
      adviceRequired: d['adviceRequired'] == true,
      status: d['status']?.toString(),
      doneReason: d['doneReason']?.toString(),
      overviewRoundId: d['overviewRoundId']?.toString(),
      adviceType: d['adviceType']?.toString(),
      nextQuestion: nextQuestion,
      collected: collected,
    );
  }

  static int _readBizCode(Map<String, dynamic> root) {
    final dynamic c = root['code'];
    if (c is num) return c.toInt();
    return int.tryParse(c?.toString() ?? '') ?? 0;
  }
}
