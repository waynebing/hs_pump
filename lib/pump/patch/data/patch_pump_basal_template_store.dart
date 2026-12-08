import 'dart:convert';

import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_basal_mode_calculator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PatchPumpBasalTemplate {
  PatchPumpBasalTemplate({
    required this.name,
    required this.segmentCount,
    required this.profile,
    this.locked = false,
  });

  String name;
  int segmentCount;
  PatchPumpBasalProfile profile;
  bool locked;

  Map<String, dynamic> toJson() => {
        'name': name,
        'segmentCount': segmentCount,
        'profile': profile.toJson(),
        'locked': locked,
      };

  factory PatchPumpBasalTemplate.fromJson(Map<String, dynamic> json) {
    final profileRaw = json['profile'];
    final name = (json['name'] as String? ?? '').trim();
    return PatchPumpBasalTemplate(
      name: name,
      segmentCount: json['segmentCount'] as int? ?? 1,
      profile: profileRaw is Map
          ? PatchPumpBasalProfile.fromJson(Map<String, dynamic>.from(profileRaw))
          : PatchPumpBasalTemplateStore.profileForMode(1),
      locked: json['locked'] as bool? ??
          patchPumpIsDefaultBasalTemplate(name: name),
    );
  }
}

bool patchPumpIsDefaultBasalTemplate({
  required String name,
  bool locked = false,
}) =>
    locked || name == '模式1' || name == '模式2' || name == '模式3';

String patchPumpNextBasalTemplateName(Iterable<String> usedNames) {
  final used = usedNames.toSet();
  var n = 1;
  while (used.contains('模式$n')) {
    n++;
  }
  return '模式$n';
}

class PatchPumpBasalTemplateBundle {
  const PatchPumpBasalTemplateBundle({
    required this.templates,
    required this.activeIndex,
    this.infusingIndex,
  });

  final List<PatchPumpBasalTemplate> templates;
  final int activeIndex;
  final int? infusingIndex;
}

abstract final class PatchPumpBasalTemplateStore {
  static const String _key = 'patch_pump.basal_templates.v1';
  static const int maxCount = 5;

  static PatchPumpBasalProfile profileForMode(int segmentCount) {
    final snapshot = PumpBasalModeCalculator.buildSnapshot(
      segmentCount,
      PumpBasalModeCalculator.referenceDailyUnits,
    );
    const dayMinutes = 24 * 60;
    final segments = <PatchPumpBasalSegment>[];
    var start = 0;
    for (var i = 0; i < snapshot.logicalRates.length; i++) {
      final end = i == snapshot.logicalRates.length - 1
          ? dayMinutes
          : snapshot.logicalEndMinutes[i];
      segments.add(
        PatchPumpBasalSegment(
          sequence: i + 1,
          startSecond: start * 60,
          endSecond: end >= dayMinutes ? 86400 : end * 60,
          rateX100: (snapshot.logicalRates[i] * 100).round(),
        ),
      );
      start = end;
    }
    return PatchPumpBasalProfile(segments);
  }

  static List<PatchPumpBasalTemplate> defaults() => [
        PatchPumpBasalTemplate(
          name: '模式1',
          segmentCount: 1,
          profile: profileForMode(1),
          locked: true,
        ),
        PatchPumpBasalTemplate(
          name: '模式2',
          segmentCount: 3,
          profile: profileForMode(3),
          locked: true,
        ),
        PatchPumpBasalTemplate(
          name: '模式3',
          segmentCount: 6,
          profile: profileForMode(6),
          locked: true,
        ),
      ];

  static Future<PatchPumpBasalTemplateBundle> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return PatchPumpBasalTemplateBundle(templates: defaults(), activeIndex: 0);
    }
    try {
      final json = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final list = json['templates'];
      final templates = <PatchPumpBasalTemplate>[];
      if (list is List) {
        for (final item in list) {
          if (item is! Map) continue;
          final template = PatchPumpBasalTemplate.fromJson(
            Map<String, dynamic>.from(item),
          );
          if (template.name.isEmpty) continue;
          templates.add(template);
        }
      }
      if (templates.isEmpty) {
        return PatchPumpBasalTemplateBundle(
          templates: defaults(),
          activeIndex: 0,
        );
      }
      final active = json['activeIndex'] as int? ?? 0;
      final infusingRaw = json['infusingIndex'];
      final infusingIndex = infusingRaw is int ? infusingRaw : null;
      return PatchPumpBasalTemplateBundle(
        templates: templates,
        activeIndex: active.clamp(0, templates.length - 1),
        infusingIndex: infusingIndex == null
            ? null
            : infusingIndex.clamp(0, templates.length - 1),
      );
    } on Object {
      return PatchPumpBasalTemplateBundle(templates: defaults(), activeIndex: 0);
    }
  }

  static Future<void> save(PatchPumpBasalTemplateBundle bundle) async {
    if (bundle.templates.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        'activeIndex': bundle.activeIndex.clamp(0, bundle.templates.length - 1),
        if (bundle.infusingIndex != null) 'infusingIndex': bundle.infusingIndex,
        'templates': bundle.templates.map((item) => item.toJson()).toList(),
      }),
    );
  }
}
