/// Drift 落库字段映射（联影泵 + 贴敷泵共用）。
abstract final class PumpRecordFieldMapper {
  static int mapBasalType(String? recordType) {
    if (recordType == 'temp') {
      return 2;
    }
    return 1;
  }

  static int mapBolusType(int recordType) {
    switch (recordType) {
      case 1:
        return 2;
      case 2:
        return 3;
      default:
        return 1;
    }
  }
}
