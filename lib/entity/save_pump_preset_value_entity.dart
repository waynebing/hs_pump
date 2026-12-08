import 'dart:convert';

/// 2.4.9 保存胰岛素泵预设值请求体。
class SavePumpPresetValueEntity {
  SavePumpPresetValueEntity({
    required this.pumpSn,
    required this.totalDose,
    this.patientId,
    this.pumpBasal,
    this.pumpBolus,
  });

  final String pumpSn;
  final String? patientId;
  final double totalDose;
  final List<SavePumpPresetBasalItem>? pumpBasal;
  final List<SavePumpPresetBolusItem>? pumpBolus;

  Map<String, dynamic> toJson() {
    return {
      'pumpSn': pumpSn,
      if (patientId != null && patientId!.isNotEmpty) 'patientId': patientId,
      'totalDose': _round3(totalDose),
      if (pumpBasal != null && pumpBasal!.isNotEmpty)
        'pumpBasal': pumpBasal!.map((e) => e.toJson()).toList(),
      if (pumpBolus != null && pumpBolus!.isNotEmpty)
        'pumpBolus': pumpBolus!.map((e) => e.toJson()).toList(),
    };
  }

  static double _round3(double v) => (v * 1000).round() / 1000.0;

  @override
  String toString() => jsonEncode(toJson());
}

class SavePumpPresetBasalItem {
  SavePumpPresetBasalItem({
    required this.startTime,
    required this.endTime,
    required this.baseRate,
    this.basalType = 1,
  });

  final String startTime;
  final String endTime;
  final double baseRate;
  final int basalType;

  Map<String, dynamic> toJson() {
    return {
      'startTime': startTime,
      'endTime': endTime,
      'baseRate': SavePumpPresetValueEntity._round3(baseRate),
      'basalType': basalType,
    };
  }
}

class SavePumpPresetBolusItem {
  SavePumpPresetBolusItem({
    required this.bolusType,
    required this.dose,
    this.duration,
    this.squareDosage,
  });

  /// 1 常规，2 方波，3 双波。
  final int bolusType;
  final double dose;
  final double? duration;
  final double? squareDosage;

  Map<String, dynamic> toJson() {
    return {
      'bolusType': bolusType,
      'dose': SavePumpPresetValueEntity._round3(dose),
      if (duration != null)
        'duration': SavePumpPresetValueEntity._round3(duration!),
      if (squareDosage != null)
        'squareDosage': SavePumpPresetValueEntity._round3(squareDosage!),
    };
  }
}
