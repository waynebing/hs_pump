/// NFC 扫描触发概览的 1 小时冷却规则（按 CGM SN）。
bool isNfcScanOverviewCooledDown({
  required String currentSn,
  required String? storedSn,
  required int? lastFetchMs,
  required DateTime now,
  Duration interval = const Duration(hours: 1),
}) {
  final String sn = currentSn.trim();
  if (sn.isEmpty) return false;
  final String prev = (storedSn ?? '').trim();
  // 无历史 SN（旧缓存）或探头已更换：不沿用冷却。
  if (prev.isEmpty || prev != sn) return false;
  if (lastFetchMs == null) return false;
  return now.difference(DateTime.fromMillisecondsSinceEpoch(lastFetchMs)) <
      interval;
}
