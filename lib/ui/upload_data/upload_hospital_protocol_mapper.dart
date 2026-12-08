import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';

/// eCare 健康 App 数据通信协议 v1.3 字段映射（上传院内 BLE）。
abstract final class UploadHospitalProtocolMapper {
  static const int manufacturerAbbott = 0x01;
  static const int manufacturerMst = 0x02;
  static const int manufacturerRuiyu = 0x03;
  static const int manufacturerLianying = 0x04;
  static const int manufacturerEaglenos = 0x05;

  static const int modelLibreH = 0x01;
  static const int modelLibre2 = 0x02;
  static const int modelEaglenosCgm = 0x01;
  static const int modelUtouch550S = 0x01;

  /// 厂家 + 型号（2 字节）。
  static List<int> encodeDeviceType(BindDeviceData? device) {
    if (device == null) {
      return [0xFF, 0xFF];
    }
    if (device.categoryType == DeviceCategoryType.DEVICE_CGM) {
      switch (device.equipmentType) {
        case EquipmentType.EQUIPMENT_LIBREH:
          return [manufacturerAbbott, modelLibreH];
        case EquipmentType.EQUIPMENT_LIBRE2:
          return [manufacturerAbbott, modelLibre2];
        case EquipmentType.EQUIPMENT_EAGLENOS:
          return [manufacturerEaglenos, modelEaglenosCgm];
        default:
          return [0xFF, 0xFF];
      }
    }
    if (device.categoryType != DeviceCategoryType.DEVICE_PUMP) {
      return [0xFF, 0xFF];
    }
    switch (device.equipmentType) {
      // case EquipmentType.EQUIPMENT_MTI_PIII:
      //   return [manufacturerMst, 0x01];
      // case EquipmentType.EQUIPMENT_MTI_PIV:
      //   return [manufacturerMst, 0x02];
      // case EquipmentType.EQUIPMENT_MTI_PV:
      //   return [manufacturerMst, 0x03];
      // case EquipmentType.EQUIPMENT_PH310:
      //   return [manufacturerRuiyu, 0x01];
      // case EquipmentType.EQUIPMENT_PH820:
      //   return [manufacturerRuiyu, 0x02];
      case EquipmentType.EQUIPMENT_UTOUCH_550S:
        return [manufacturerLianying, modelUtouch550S];
      default:
        if (device.manufacturer.contains('联影')) {
          return [manufacturerLianying, modelUtouch550S];
        }
        return [0xFF, 0xFF];
    }
  }

  /// 服务端 [PumpState] → 协议 0x03 设备状态。
  static int mapPumpStatus(int pumpStatus) {
    switch (pumpStatus) {
      case PumpState.PAUSE:
        return 0x01;
      case PumpState.NORMAL:
        return 0x04;
      case PumpState.NO_MEDICINE:
        return 0x06;
      case PumpState.LOW_BATTERY:
      case PumpState.NO_BATTERY:
        return 0x07;
      case PumpState.BLOCK:
        return 0x0B;
      case PumpState.LOW_MEDICINE:
        return 0x04;
      case PumpState.CURE_END:
        return 0x01;
      default:
        return 0xFF;
    }
  }

  /// DB [bolusType] → 协议 0x05 大剂量类型。
  static int mapBolusType(int? bolusType) {
    switch (bolusType) {
      case 2:
        return 0x02;
      case 3:
        return 0x03;
      case 1:
      default:
        return 0x01;
    }
  }

  /// 方波/双波记录含结束时间与目标剂量（v1.3.5 起每条 17 字节，含 recordIndex）。
  static bool usesExtendedBolusRecord(int protocolBolusType) {
    return protocolBolusType == 0x02 || protocolBolusType == 0x03;
  }

  /// 泵内记录下标：4 字节大端；空 / `@live` / 非数字 → `FFFFFFFF`。
  static List<int> encodeRecordIndex(String? recordIndex) {
    final trimmed = (recordIndex ?? '').trim();
    if (trimmed.isEmpty || trimmed == '@live') {
      return [0xFF, 0xFF, 0xFF, 0xFF];
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed < 0 || parsed > 0xFFFFFFFE) {
      return [0xFF, 0xFF, 0xFF, 0xFF];
    }
    return [
      (parsed >> 24) & 0xFF,
      (parsed >> 16) & 0xFF,
      (parsed >> 8) & 0xFF,
      parsed & 0xFF,
    ];
  }

  /// 大剂量剂量编码：2 字节大端，÷1000 → U（3 位小数，对齐本地落库精度）。
  static List<int> encodeBolusDoseTimes1000(double? units) {
    final value = ((units ?? 0) * 1000).round() & 0xFFFF;
    return [(value >> 8) & 0xFF, value & 0xFF];
  }

  /// 目标剂量：无值时返回 FFFF。
  static List<int> encodeBolusTargetDoseTimes1000(
      double? units, double? fallback) {
    final resolved = units ?? fallback;
    if (resolved == null) {
      return [0xFF, 0xFF];
    }
    return encodeBolusDoseTimes1000(resolved);
  }

  /// 本地报警类型 → 协议 0x06 报警类型。
  ///
  /// 联影泵 DB 存协议码 1–8；4G 泵可能存 HTTP alertType。
  static int mapAlertType(int alertType) {
    switch (alertType) {
      case 1:
      case PumpState.NO_BATTERY:
        return 0x01;
      case 2:
        return 0x06;
      case 3:
      case PumpState.NO_MEDICINE:
        return 0x02;
      case 4:
      case PumpState.BLOCK:
        return 0x05;
      case 5:
        return 0x02;
      case 6:
        return 0x09;
      case 7:
      case PumpState.LOW_BATTERY:
        return 0x01;
      case 8:
      case PumpState.LOW_MEDICINE:
        return 0x03;
      case 12:
        return 0x02;
      case 13:
        return 0x09;
      default:
        if (alertType >= 0 && alertType <= 0x0B) {
          return alertType;
        }
        return 0x09;
    }
  }

  /// 总量：协议为整数 U（不 ×10）。
  static int encodeDosageUnits(double? units) {
    if (units == null) {
      return 0xFFFF;
    }
    final rounded = units.round();
    if (rounded < 0) {
      return 0;
    }
    if (rounded > 0xFFFF) {
      return 0xFFFF;
    }
    return rounded;
  }

  /// 剩余药量：大端整数 ÷10 → U（1 位小数，对齐本地落库）。
  static int encodeDosageTimes10(double? units) {
    if (units == null) {
      return 0xFFFF;
    }
    if (units < 0) {
      return 0;
    }
    final value = (units * 10).round();
    if (value > 0xFFFF) {
      return 0xFFFF;
    }
    return value;
  }

  /// 当前基础率：2 字节大端，÷1000 → U/h（3 位小数，对齐本地落库精度）。
  static List<int> encodeBasalRateTimes1000(double? unitsPerHour) {
    if (unitsPerHour == null || unitsPerHour < 0) {
      return [0xFF, 0xFF];
    }
    final value = (unitsPerHour * 1000).round() & 0xFFFF;
    return [(value >> 8) & 0xFF, value & 0xFF];
  }

  /// HTTP communicationMethod → 协议 0x03 通讯方式。
  static int mapCommunicationMethod(int? method) {
    if (method == null || method <= 0) {
      return 0xFF;
    }
    return method & 0xFF;
  }

  /// DB basalType → 协议 0x04 基础率类型。
  static int mapBasalType(int? basalType) {
    return basalType == 2 ? 0x02 : 0x01;
  }
}
