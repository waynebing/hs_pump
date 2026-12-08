/// 贴敷泵 SN 与广播名解析。
///
/// 广播名格式尚未定档，扫描/扫码暂不强制 `hs-ip` 等前缀；
/// 仅做宽松提取（忽略分隔符、大小写），定档后再收紧规则。
class PatchPumpSn {
  static const String broadcastPrefix = 'hs-ip';

  /// 非设备 SN 的干扰词（如产品型号 IP01）。
  static const Set<String> blockedTokens = {'IP01', 'HESI', 'HESIPOD'};

  static final RegExp _exact = RegExp(r'^[0-9A-Z]{1,24}$');
  static final RegExp _separators = RegExp(r'[-_\s]+');

  static bool isValid(String? value) => normalize(value) != null;

  /// 校验并规范化为大写 SN。兼容 `hs-ip` / `HSIP-` 等前缀与连字符。
  static String? normalize(String? value) {
    final compact = _fingerprint(value);
    if (compact.isEmpty) return null;
    if (blockedTokens.contains(compact)) return null;
    return _exact.hasMatch(compact) ? compact : null;
  }

  /// 从 BLE 广播名提取 SN。不要求固定前缀。
  static String? fromBroadcastName(String? name) {
    final trimmed = (name ?? '').trim();
    if (trimmed.isEmpty) return null;
    return normalize(trimmed);
  }

  /// 组装历史上的 BLE 广播名（协议定档前仅作兼容）。
  static String toBroadcastName(String sn) {
    final normalized = normalize(sn);
    if (normalized == null) return '';
    return '$broadcastPrefix$normalized'.toLowerCase();
  }

  /// 从扫码原文提取 SN。URL 查询参数、历史 `hs-ip` 前缀、连字符格式均可。
  static String? parse(String? raw) {
    final content = (raw ?? '').trim();
    if (content.isEmpty) return null;

    final fromBroadcast = fromBroadcastName(content);
    if (fromBroadcast != null) return fromBroadcast;

    final uri = Uri.tryParse(content);
    if (uri != null && uri.hasQuery) {
      for (final key in ['sn', 'SN', 'ble_code', 'code']) {
        final fromQuery = normalize(uri.queryParameters[key]);
        if (fromQuery != null) return fromQuery;
      }
    }

    return normalize(content);
  }

  /// 扫描发现时宽松匹配：忽略分隔符与大小写，一方包含另一方即视为同一设备。
  static bool matchesAdvertisement({
    required String target,
    String? advertisedSn,
    String? name,
  }) {
    final want = _fingerprint(target);
    if (want.isEmpty) return false;
    for (final candidate in [advertisedSn, name]) {
      final got = _fingerprint(candidate);
      if (got.isEmpty) continue;
      if (got == want || got.contains(want) || want.contains(got)) {
        return true;
      }
    }
    return false;
  }

  static String _fingerprint(String? value) {
    var compact = (value ?? '').trim();
    if (compact.isEmpty) return '';
    compact = _stripKnownPrefix(compact);
    compact = compact.replaceAll(_separators, '');
    return compact.toUpperCase();
  }

  static String _stripKnownPrefix(String value) {
    final lower = value.toLowerCase();
    if (lower.startsWith(broadcastPrefix)) {
      return value.substring(broadcastPrefix.length);
    }
    if (lower.startsWith('hsip-') || lower.startsWith('hsip')) {
      return value.substring(lower.startsWith('hsip-') ? 5 : 4);
    }
    return value;
  }
}
