enum DeviceKind {
  patchPump('patch_pump'),
  biochemicalAnalyzer('biochemical_analyzer'),
  utouchPump('utouch_pump'),
  libre2Cgm('libre2_cgm'),
  eaglenosCgm('eaglenos_cgm'),
  libreHCgm('libreh_cgm');

  const DeviceKind(this.id);
  final String id;

  static DeviceKind? fromId(String? value) {
    if (value == null || value.isEmpty) return null;
    for (final kind in DeviceKind.values) {
      if (kind.id == value) return kind;
    }
    return null;
  }
}
