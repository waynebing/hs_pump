import 'dart:convert';

import 'package:ecare_health_flutter/pump/common/model/pump_bolus_meal_setting.dart';

/// 临时大剂量参数快照（下发成功时保存，用于置灰判定）。
class PumpTempBolusSnapshot {
  PumpTempBolusSnapshot({
    required this.type,
    required this.totalUnits,
    required this.squareUnits,
    required this.durationHours,
  });

  final PumpBolusPresetType type;
  final double totalUnits;
  final double squareUnits;
  final double durationHours;

  Map<String, dynamic> toJson() => {
        'type': type.protocolValue,
        'totalUnits': totalUnits,
        'squareUnits': squareUnits,
        'durationHours': durationHours,
      };

  factory PumpTempBolusSnapshot.fromJson(Map<String, dynamic> json) {
    return PumpTempBolusSnapshot(
      type: PumpBolusPresetType.fromProtocol(
        json['type'] is int ? json['type'] as int : 0,
      ),
      totalUnits: (json['totalUnits'] as num?)?.toDouble() ?? 0,
      squareUnits: (json['squareUnits'] as num?)?.toDouble() ?? 0,
      durationHours: (json['durationHours'] as num?)?.toDouble() ?? 0,
    );
  }

  bool matches(PumpTempBolusItem item) {
    return item.type == type &&
        _doseEquals(item.totalUnits, totalUnits) &&
        _doseEquals(item.squareUnits, squareUnits) &&
        _durationEquals(item.durationHours, durationHours);
  }

  static bool _doseEquals(double a, double b) {
    return (a * 1000).round() == (b * 1000).round();
  }

  static bool _durationEquals(double a, double b) {
    return (a * 2).round() == (b * 2).round();
  }
}

/// 临时大剂量（当天已下发记录 + 当前会话未下发草稿）。
class PumpTempBolusItem {
  PumpTempBolusItem({
    required this.id,
    required this.type,
    required this.totalUnits,
    required this.squareUnits,
    required this.durationHours,
    this.dispatched = false,
    this.fromPump = false,
    this.dispatchTime,
    this.snapshot,
  });

  final String id;
  PumpBolusPresetType type;
  double totalUnits;
  double squareUnits;
  double durationHours;
  bool dispatched;

  /// 泵内「临时」槽当前值（无本地下发记录时展示）。
  bool fromPump;
  String? dispatchTime;
  PumpTempBolusSnapshot? snapshot;

  double get chartUnits => totalUnits;

  /// 已下发记录始终展示；未下发草稿 dose=0 视为删除。
  bool get visibleOnChart => dispatched || totalUnits > 0;

  /// 仅本地下发成功后的记录不可编辑。
  bool get isReadOnly => dispatched;

  PumpBolusMealSetting toMealSetting({required String label}) {
    return PumpBolusMealSetting(
      name: label,
      type: type,
      totalUnits: totalUnits,
      squareUnits: squareUnits,
      durationHours: durationHours,
    );
  }

  PumpTempBolusItem copy() {
    return PumpTempBolusItem(
      id: id,
      type: type,
      totalUnits: totalUnits,
      squareUnits: squareUnits,
      durationHours: durationHours,
      dispatched: dispatched,
      fromPump: fromPump,
      dispatchTime: dispatchTime,
      snapshot: snapshot == null
          ? null
          : PumpTempBolusSnapshot(
              type: snapshot!.type,
              totalUnits: snapshot!.totalUnits,
              squareUnits: snapshot!.squareUnits,
              durationHours: snapshot!.durationHours,
            ),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.protocolValue,
        'totalUnits': totalUnits,
        'squareUnits': squareUnits,
        'durationHours': durationHours,
        'dispatchTime': dispatchTime,
        'snapshot': snapshot?.toJson(),
      };

  factory PumpTempBolusItem.fromJson(Map<String, dynamic> json) {
    final snapRaw = json['snapshot'];
    return PumpTempBolusItem(
      id: '${json['id'] ?? ''}',
      type: PumpBolusPresetType.fromProtocol(
        json['type'] is int ? json['type'] as int : 0,
      ),
      totalUnits: (json['totalUnits'] as num?)?.toDouble() ?? 0,
      squareUnits: (json['squareUnits'] as num?)?.toDouble() ?? 0,
      durationHours: (json['durationHours'] as num?)?.toDouble() ?? 0,
      dispatched: true,
      dispatchTime: json['dispatchTime']?.toString(),
      snapshot: snapRaw is Map<String, dynamic>
          ? PumpTempBolusSnapshot.fromJson(snapRaw)
          : null,
    );
  }

  static String encodeList(List<PumpTempBolusItem> items) {
    return jsonEncode(items.map((e) => e.toJson()).toList());
  }

  static List<PumpTempBolusItem> decodeList(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return [];
      }
      return decoded
          .whereType<Map>()
          .map((e) => PumpTempBolusItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }
}
