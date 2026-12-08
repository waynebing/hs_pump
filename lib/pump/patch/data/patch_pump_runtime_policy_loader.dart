import 'dart:convert';

import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_runtime_policy.dart';
import 'package:flutter/services.dart';

/// 从资产 JSON 读取贴敷泵运行时策略；失败时回落到 [PatchPumpRuntimePolicy.current]。
class PatchPumpRuntimePolicyLoader {
  const PatchPumpRuntimePolicyLoader();

  Future<PatchPumpRuntimePolicy> load({AssetBundle? bundle}) async {
    try {
      final raw = await (bundle ?? rootBundle).loadString(
        PatchPumpRuntimePolicy.assetPath,
      );
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return PatchPumpRuntimePolicy.current;
      }
      return PatchPumpRuntimePolicy.fromJson(
        Map<String, dynamic>.from(decoded),
      );
    } catch (_) {
      return PatchPumpRuntimePolicy.current;
    }
  }
}
