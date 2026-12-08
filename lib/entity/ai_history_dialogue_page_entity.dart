import 'package:ecare_health_flutter/entity/ai_history_dialogue_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';

/// GET `/v1/chats` 分页结果（`items` + `total`）
class AiHistoryDialoguePageEntity {
  final List<AiHistoryDialogueEntity> items;
  final int total;

  const AiHistoryDialoguePageEntity({
    required this.items,
    required this.total,
  });

  static AiHistoryDialoguePageEntity? fromApiContent(dynamic content) {
    if (content == null) {
      return const AiHistoryDialoguePageEntity(
          items: <AiHistoryDialogueEntity>[], total: 0);
    }
    if (content is List) {
      final List<AiHistoryDialogueEntity>? items =
          JsonConvert.fromJsonAsT<List<AiHistoryDialogueEntity>>(content);
      return AiHistoryDialoguePageEntity(
        items: items ?? <AiHistoryDialogueEntity>[],
        total: items?.length ?? 0,
      );
    }
    if (content is! Map) {
      return null;
    }
    final Map<String, dynamic> root = Map<String, dynamic>.from(content);
    dynamic rawList = root['items'];
    if (rawList == null && root['data'] is Map) {
      final Map<String, dynamic> data =
          Map<String, dynamic>.from(root['data'] as Map);
      rawList = data['items'];
      final int total = _parseTotal(data['total'] ?? root['total']);
      final List<AiHistoryDialogueEntity> items = _parseItems(rawList);
      return AiHistoryDialoguePageEntity(items: items, total: total);
    }
    final int total = _parseTotal(root['total']);
    final List<AiHistoryDialogueEntity> items = _parseItems(rawList);
    return AiHistoryDialoguePageEntity(items: items, total: total);
  }

  static List<AiHistoryDialogueEntity> _parseItems(dynamic rawList) {
    if (rawList is! List) {
      return <AiHistoryDialogueEntity>[];
    }
    return JsonConvert.fromJsonAsT<List<AiHistoryDialogueEntity>>(rawList) ??
        <AiHistoryDialogueEntity>[];
  }

  static int _parseTotal(dynamic raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse(raw?.toString() ?? '') ?? 0;
  }
}
