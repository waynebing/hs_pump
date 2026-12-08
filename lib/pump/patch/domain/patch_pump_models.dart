enum PatchPumpConnectionState {
  disconnected,
  connecting,
  connected,
  ready,
}

enum PatchPumpLifecycleStage {
  disconnected,
  initializing,
  awaitingFill,
  filled,
  priming,
  primed,
  inserting,
  inserted,
  infusing,
  paused,
  stopped,
  reconciliationRequired;

  /// 蓝牙断连后是否自动重连。泵运行状态与 GATT 连接独立：充盈/排气/植入/输注中途掉线仍应重连以收回状态帧；
  /// 未绑定或已停止（撤泵）不再重连，避免干扰换泵。
  bool get shouldAutoReconnectBle => switch (this) {
        PatchPumpLifecycleStage.disconnected ||
        PatchPumpLifecycleStage.stopped =>
          false,
        PatchPumpLifecycleStage.initializing ||
        PatchPumpLifecycleStage.awaitingFill ||
        PatchPumpLifecycleStage.filled ||
        PatchPumpLifecycleStage.priming ||
        PatchPumpLifecycleStage.primed ||
        PatchPumpLifecycleStage.inserting ||
        PatchPumpLifecycleStage.inserted ||
        PatchPumpLifecycleStage.infusing ||
        PatchPumpLifecycleStage.paused ||
        PatchPumpLifecycleStage.reconciliationRequired =>
          true,
      };

  /// 首页展示佩戴时长：已植入及之后（含对账）。实际文案还需已有 [PatchPumpSnapshot.insertedAt]。
  bool get showsWearDuration => switch (this) {
        PatchPumpLifecycleStage.inserted ||
        PatchPumpLifecycleStage.infusing ||
        PatchPumpLifecycleStage.paused ||
        PatchPumpLifecycleStage.stopped ||
        PatchPumpLifecycleStage.reconciliationRequired =>
          true,
        _ => false,
      };

  /// 首次观察到植入成功（或已在输注/暂停）时记下植入时刻。
  bool get capturesInsertedAt => switch (this) {
        PatchPumpLifecycleStage.inserted ||
        PatchPumpLifecycleStage.infusing ||
        PatchPumpLifecycleStage.paused =>
          true,
        _ => false,
      };
}

enum PatchPumpBolusMode {
  regular(0x00),
  square(0x01),
  dual(0x02);

  const PatchPumpBolusMode(this.protocolValue);

  final int protocolValue;
}

enum PatchPumpAlarmSeverity {
  info,
  advisory,
  critical;

  /// 普通告警与紧急告警需要实时弹窗；info（如灌药完成）走既有流程。
  bool get showsLivePopup =>
      this == PatchPumpAlarmSeverity.advisory ||
      this == PatchPumpAlarmSeverity.critical;
}

enum PatchPumpOperationCode {
  success,
  notConnected,
  invalidState,
  invalidInput,
  confirmationRequired,
  missingConfiguration,
  protocolGap,
  timeout,
  deviceRejected,
  transportError,
}

enum PatchPumpValidationSeverity { warning, blocking }

class PatchPumpBasalSegment {
  const PatchPumpBasalSegment({
    required this.sequence,
    required this.startSecond,
    required this.endSecond,
    required this.rateX100,
  });

  final int sequence;
  final int startSecond;
  final int endSecond;
  final int rateX100;

  double get unitsPerHour => rateX100 / 100.0;

  Duration get duration => Duration(seconds: endSecond - startSecond);

  Map<String, dynamic> toJson() => {
        'sequence': sequence,
        'startSecond': startSecond,
        'endSecond': endSecond,
        'rateX100': rateX100,
      };

  factory PatchPumpBasalSegment.fromJson(Map<String, dynamic> json) {
    return PatchPumpBasalSegment(
      sequence: json['sequence'] as int,
      startSecond: json['startSecond'] as int,
      endSecond: json['endSecond'] as int,
      rateX100: json['rateX100'] as int,
    );
  }
}

class PatchPumpBasalProfile {
  PatchPumpBasalProfile(Iterable<PatchPumpBasalSegment> segments)
      : segments = List<PatchPumpBasalSegment>.unmodifiable(segments);

  final List<PatchPumpBasalSegment> segments;

  double get dailyUnits => segments.fold<double>(
        0,
        (sum, segment) => sum + segment.unitsPerHour * segment.duration.inSeconds / 3600,
      );

  int get maxRateX100 => segments.isEmpty
      ? 0
      : segments.map((segment) => segment.rateX100).reduce((left, right) => left > right ? left : right);

  Map<String, dynamic> toJson() => {
        'segments': segments.map((segment) => segment.toJson()).toList(),
      };

  factory PatchPumpBasalProfile.fromJson(Map<String, dynamic> json) {
    final raw = json['segments'] as List<dynamic>? ?? const [];
    return PatchPumpBasalProfile(
      raw.map(
        (item) => PatchPumpBasalSegment.fromJson(
          Map<String, dynamic>.from(item as Map),
        ),
      ),
    );
  }
}

class PatchPumpBolusRequest {
  const PatchPumpBolusRequest({
    required this.doseX100,
    required this.mode,
    this.squareDoseX100 = 0,
    this.durationMin = 0,
    this.confirmedWarningCodes = const <String>{},
  });

  final int doseX100;
  final PatchPumpBolusMode mode;

  /// Dual-wave square-wave dose (x100). Ignored for regular/square modes.
  final int squareDoseX100;
  final int durationMin;
  final Set<String> confirmedWarningCodes;

  double get units => doseX100 / 100.0;
}

enum PatchPumpTempBasalKind { percent, absolute }

class PatchPumpActiveBolus {
  const PatchPumpActiveBolus({
    required this.mode,
    required this.doseX100,
    required this.durationMin,
    required this.startedAt,
  });

  final PatchPumpBolusMode mode;
  final int doseX100;
  final int durationMin;
  final DateTime startedAt;

  double get units => doseX100 / 100.0;

  bool get isExtended => mode == PatchPumpBolusMode.square || mode == PatchPumpBolusMode.dual;

  /// 常规大剂量对照原型按 1 分钟窗口展示「正在输注」。
  static const Duration regularDisplayWindow = Duration(minutes: 1);

  DateTime get endsAt {
    if (isExtended) {
      final minutes = durationMin <= 0 ? 1 : durationMin;
      return startedAt.add(Duration(minutes: minutes));
    }
    return startedAt.add(regularDisplayWindow);
  }

  bool isActiveAt(DateTime now) => now.isBefore(endsAt);

  String get bannerText {
    final type = switch (mode) {
      PatchPumpBolusMode.square => '方波',
      PatchPumpBolusMode.dual => '双波',
      PatchPumpBolusMode.regular => '常规',
    };
    return '$type大剂量输注中 ${units.toStringAsFixed(1)} U';
  }

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'doseX100': doseX100,
        'durationMin': durationMin,
        'startedAt': startedAt.millisecondsSinceEpoch,
      };

  factory PatchPumpActiveBolus.fromJson(Map<String, dynamic> json) {
    return PatchPumpActiveBolus(
      mode: PatchPumpBolusMode.values.firstWhere(
        (value) => value.name == json['mode'],
        orElse: () => PatchPumpBolusMode.regular,
      ),
      doseX100: json['doseX100'] as int,
      durationMin: json['durationMin'] as int? ?? 0,
      startedAt: DateTime.fromMillisecondsSinceEpoch(json['startedAt'] as int),
    );
  }
}

class PatchPumpActiveTempBasal {
  const PatchPumpActiveTempBasal({
    required this.kind,
    required this.percentDelta,
    required this.rateX100,
    required this.durationMinutes,
    required this.startedAt,
    required this.standardProfile,
    required this.appliedProfile,
  });

  final PatchPumpTempBasalKind kind;
  final int percentDelta;
  final int rateX100;
  final int durationMinutes;
  final DateTime startedAt;
  final PatchPumpBasalProfile standardProfile;
  final PatchPumpBasalProfile appliedProfile;

  DateTime get endsAt => startedAt.add(Duration(minutes: durationMinutes));

  bool isActiveAt(DateTime now) => now.isBefore(endsAt);

  double get durationHours => durationMinutes / 60.0;

  String get bannerText {
    if (kind == PatchPumpTempBasalKind.percent) {
      final sign = percentDelta >= 0 ? '+' : '';
      return '临时基础率 $sign$percentDelta%';
    }
    return '临时基础率 ${(rateX100 / 100.0).toStringAsFixed(1)} U/h';
  }

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'percentDelta': percentDelta,
        'rateX100': rateX100,
        'durationMinutes': durationMinutes,
        'startedAt': startedAt.millisecondsSinceEpoch,
        'standardProfile': standardProfile.toJson(),
        'appliedProfile': appliedProfile.toJson(),
      };

  factory PatchPumpActiveTempBasal.fromJson(Map<String, dynamic> json) {
    return PatchPumpActiveTempBasal(
      kind: PatchPumpTempBasalKind.values.firstWhere(
        (value) => value.name == json['kind'],
        orElse: () => PatchPumpTempBasalKind.percent,
      ),
      percentDelta: json['percentDelta'] as int? ?? 0,
      rateX100: json['rateX100'] as int? ?? 0,
      durationMinutes: json['durationMinutes'] as int,
      startedAt: DateTime.fromMillisecondsSinceEpoch(json['startedAt'] as int),
      standardProfile: PatchPumpBasalProfile.fromJson(
        Map<String, dynamic>.from(json['standardProfile'] as Map),
      ),
      appliedProfile: PatchPumpBasalProfile.fromJson(
        Map<String, dynamic>.from(json['appliedProfile'] as Map),
      ),
    );
  }
}

class PatchPumpActivePause {
  const PatchPumpActivePause({
    required this.durationMinutes,
    required this.startedAt,
  });

  final int durationMinutes;
  final DateTime startedAt;

  DateTime get resumeAt => startedAt.add(Duration(minutes: durationMinutes));

  bool isActiveAt(DateTime now) => now.isBefore(resumeAt);

  Duration remainingAt(DateTime now) {
    final left = resumeAt.difference(now);
    return left.isNegative ? Duration.zero : left;
  }

  String bannerTextAt(DateTime now) {
    final left = remainingAt(now);
    final minutes = left.inMinutes;
    if (minutes >= 60 && minutes % 60 == 0) {
      return '胰岛素输注已暂停，约 ${minutes ~/ 60} 小时后自动恢复';
    }
    if (minutes >= 60) {
      return '胰岛素输注已暂停，约 ${minutes ~/ 60} 小时 ${minutes % 60} 分钟后自动恢复';
    }
    if (minutes <= 0) {
      return '胰岛素输注已暂停，即将自动恢复';
    }
    return '胰岛素输注已暂停，约 $minutes 分钟后自动恢复';
  }

  Map<String, dynamic> toJson() => {
        'durationMinutes': durationMinutes,
        'startedAt': startedAt.millisecondsSinceEpoch,
      };

  factory PatchPumpActivePause.fromJson(Map<String, dynamic> json) {
    return PatchPumpActivePause(
      durationMinutes: json['durationMinutes'] as int,
      startedAt: DateTime.fromMillisecondsSinceEpoch(json['startedAt'] as int),
    );
  }
}

class PatchPumpBolusRecord {
  const PatchPumpBolusRecord({
    required this.startedAt,
    required this.finishedAt,
    required this.doseX100,
    required this.infusionFlag,
    required this.result,
  });

  final DateTime startedAt;
  final DateTime finishedAt;
  final int doseX100;
  final int infusionFlag;
  final int result;

  double get units => doseX100 / 100.0;

  Map<String, dynamic> toJson() => {
        'startedAt': startedAt.millisecondsSinceEpoch,
        'finishedAt': finishedAt.millisecondsSinceEpoch,
        'doseX100': doseX100,
        'infusionFlag': infusionFlag,
        'result': result,
      };

  factory PatchPumpBolusRecord.fromJson(Map<String, dynamic> json) {
    return PatchPumpBolusRecord(
      startedAt: DateTime.fromMillisecondsSinceEpoch(json['startedAt'] as int),
      finishedAt: DateTime.fromMillisecondsSinceEpoch(json['finishedAt'] as int),
      doseX100: json['doseX100'] as int,
      infusionFlag: json['infusionFlag'] as int,
      result: json['result'] as int,
    );
  }
}

/// 当前储药量读数：≤50U 为确定 x100 整数，>50U 仅置 [unknown]。
class PatchPumpReservoirReading {
  const PatchPumpReservoirReading.precise(int this.amountX100)
      : unknown = false;

  const PatchPumpReservoirReading.aboveFiftyUnits()
      : unknown = true,
        amountX100 = null;

  /// true：设备上报 >50U（0xFFFFFFFF），没有确定数字。
  final bool unknown;
  final int? amountX100;

  factory PatchPumpReservoirReading.fromEvent(Map<String, dynamic> event) {
    if (event['reservoirUnknown'] == true) {
      return const PatchPumpReservoirReading.aboveFiftyUnits();
    }
    final value = event['reservoirX100'];
    if (value is int) {
      return PatchPumpReservoirReading.precise(value);
    }
    throw const FormatException('response field reservoirX100 missing');
  }
}

class PatchPumpDeviceRefreshData {
  const PatchPumpDeviceRefreshData({
    this.batteryPercent,
    this.deviceStatusCode,
    this.filled,
    this.totalInfusedX100,
    this.reservoirX100,
    this.reservoirUnknown = false,
    this.infusionRunning,
    this.deviceTimestamp,
    this.personalEdition,
  });

  final int? batteryPercent;
  final int? deviceStatusCode;
  final bool? filled;
  final int? totalInfusedX100;
  final int? reservoirX100;
  final bool reservoirUnknown;
  final bool? infusionRunning;
  final int? deviceTimestamp;
  final bool? personalEdition;
}

class PatchPumpSafetyPolicy {
  const PatchPumpSafetyPolicy({
    required this.maxBasalRateX100,
    required this.maxDailyBasalX100,
    required this.maxBolusX100,
    required this.maxDailyBolusX100,
    this.regularBolusRateX100 = 300,
    this.reservoirLowLimitX100 = 5000,
    this.recentBolusWindow = const Duration(hours: 1),
  });

  static const defaults = PatchPumpSafetyPolicy(
    maxBasalRateX100: 200,
    maxDailyBasalX100: 6000,
    maxBolusX100: 1000,
    maxDailyBolusX100: 6000,
    regularBolusRateX100: 300,
    reservoirLowLimitX100: 5000,
  );

  static const int minBasalRateX100 = 10;
  static const int maxBasalRateCapX100 = 1000;
  static const int basalRateStepX100 = 10;
  static const int minBolusX100 = 50;
  static const int maxBolusCapX100 = 2500;
  static const int bolusStepX100 = 50;

  /// 大剂量「总剂量」最大值（单位 U）。
  /// UI 输入与下发校验共用；后续改产品上限只改这一处。
  static const double maxBolusTotalUnits = 200;
  static int get maxBolusTotalX100 => (maxBolusTotalUnits * 100).round();
  static const int minDailyX100 = 500;
  static const int maxDailyCapX100 = 15000;
  static const int dailyStepX100 = 100;

  /// 常规大剂量输注速度（U/分钟 x100），对应协议 0x1D。
  static const int minRegularBolusRateX100 = 100;
  static const int maxRegularBolusRateCapX100 = 1500;

  /// 低药量报警阈值（U x100），对应协议 0x1E，默认 50U。
  static const int minReservoirLowLimitX100 = 500;
  static const int maxReservoirLowLimitCapX100 = 8000;

  final int maxBasalRateX100;
  final int maxDailyBasalX100;
  final int maxBolusX100;
  final int maxDailyBolusX100;
  final int regularBolusRateX100;
  final int reservoirLowLimitX100;
  final Duration recentBolusWindow;

  PatchPumpSafetyPolicy copyWith({
    int? maxBasalRateX100,
    int? maxDailyBasalX100,
    int? maxBolusX100,
    int? maxDailyBolusX100,
    int? regularBolusRateX100,
    int? reservoirLowLimitX100,
    Duration? recentBolusWindow,
  }) {
    return PatchPumpSafetyPolicy(
      maxBasalRateX100: maxBasalRateX100 ?? this.maxBasalRateX100,
      maxDailyBasalX100: maxDailyBasalX100 ?? this.maxDailyBasalX100,
      maxBolusX100: maxBolusX100 ?? this.maxBolusX100,
      maxDailyBolusX100: maxDailyBolusX100 ?? this.maxDailyBolusX100,
      regularBolusRateX100:
          regularBolusRateX100 ?? this.regularBolusRateX100,
      reservoirLowLimitX100:
          reservoirLowLimitX100 ?? this.reservoirLowLimitX100,
      recentBolusWindow: recentBolusWindow ?? this.recentBolusWindow,
    );
  }

  Map<String, dynamic> toJson() => {
        'maxBasalRateX100': maxBasalRateX100,
        'maxDailyBasalX100': maxDailyBasalX100,
        'maxBolusX100': maxBolusX100,
        'maxDailyBolusX100': maxDailyBolusX100,
        'regularBolusRateX100': regularBolusRateX100,
        'reservoirLowLimitX100': reservoirLowLimitX100,
      };

  factory PatchPumpSafetyPolicy.fromJson(Map<String, dynamic> json) {
    return PatchPumpSafetyPolicy(
      maxBasalRateX100: json['maxBasalRateX100'] as int? ?? defaults.maxBasalRateX100,
      maxDailyBasalX100: json['maxDailyBasalX100'] as int? ?? defaults.maxDailyBasalX100,
      maxBolusX100: json['maxBolusX100'] as int? ?? defaults.maxBolusX100,
      maxDailyBolusX100: json['maxDailyBolusX100'] as int? ?? defaults.maxDailyBolusX100,
      regularBolusRateX100:
          json['regularBolusRateX100'] as int? ?? defaults.regularBolusRateX100,
      reservoirLowLimitX100:
          json['reservoirLowLimitX100'] as int? ?? defaults.reservoirLowLimitX100,
    );
  }
}

class PatchPumpActivationConfig {
  const PatchPumpActivationConfig({
    required this.primeMotorSteps,
    required this.insertMotorSteps,
  });

  /// 调试阶段默认电机步数；正式联调后应替换为设备方提供的真实配置。
  static const debug = PatchPumpActivationConfig(
    primeMotorSteps: 10,
    insertMotorSteps: 10,
  );

  final int primeMotorSteps;
  final int insertMotorSteps;
}

class PatchPumpValidationIssue {
  const PatchPumpValidationIssue({
    required this.code,
    required this.message,
    required this.severity,
  });

  final String code;
  final String message;
  final PatchPumpValidationSeverity severity;
}

class PatchPumpValidationResult {
  PatchPumpValidationResult(Iterable<PatchPumpValidationIssue> issues)
      : issues = List<PatchPumpValidationIssue>.unmodifiable(issues);

  final List<PatchPumpValidationIssue> issues;

  bool get hasBlockers => issues.any(
        (issue) => issue.severity == PatchPumpValidationSeverity.blocking,
      );

  List<PatchPumpValidationIssue> get warnings =>
      issues.where((issue) => issue.severity == PatchPumpValidationSeverity.warning).toList(growable: false);

  bool warningsConfirmed(Set<String> confirmedCodes) => warnings.every((issue) => confirmedCodes.contains(issue.code));
}

class PatchPumpOperationResult<T> {
  const PatchPumpOperationResult({
    required this.code,
    required this.message,
    this.data,
    this.validation,
  });

  const PatchPumpOperationResult.success([T? data])
      : this(
          code: PatchPumpOperationCode.success,
          message: '',
          data: data,
        );

  final PatchPumpOperationCode code;
  final String message;
  final T? data;
  final PatchPumpValidationResult? validation;

  bool get isSuccess => code == PatchPumpOperationCode.success;
}

class PatchPumpAlarm {
  const PatchPumpAlarm({
    required this.code,
    required this.name,
    required this.severity,
    required this.occurredAt,
  });

  final int code;
  final String name;
  final PatchPumpAlarmSeverity severity;
  final DateTime occurredAt;
}

class PatchPumpSnapshot {
  const PatchPumpSnapshot({
    this.connectionState = PatchPumpConnectionState.disconnected,
    this.lifecycleStage = PatchPumpLifecycleStage.disconnected,
    this.mac = '',
    this.sn = '',
    this.firmwareVersion,
    this.batteryPercent,
    this.reservoirX100,
    this.reservoirUnknown = false,
    this.totalInfusedX100,
    this.filled,
    this.infusionRunning,
    this.deviceStatusCode,
    this.personalEdition,
    this.appliedBasalProfile,
    this.basalPreset,
    this.lastBolus,
    this.activeBolus,
    this.activeTempBasal,
    this.activePause,
    this.activeAlarms = const <PatchPumpAlarm>[],
    this.safetyPolicy = PatchPumpSafetyPolicy.defaults,
    this.lastUpdatedAt,
    this.boundAt,
    this.insertedAt,
  });

  final PatchPumpConnectionState connectionState;
  final PatchPumpLifecycleStage lifecycleStage;
  final String mac;
  final String sn;
  final String? firmwareVersion;
  final int? batteryPercent;
  final int? reservoirX100;

  /// true：当前储药量 >50U，[reservoirX100] 无确定数字。
  final bool reservoirUnknown;
  final int? totalInfusedX100;
  final bool? filled;
  final bool? infusionRunning;
  final int? deviceStatusCode;
  final bool? personalEdition;
  final PatchPumpBasalProfile? appliedBasalProfile;
  final PatchPumpBasalProfile? basalPreset;
  final PatchPumpBolusRecord? lastBolus;
  final PatchPumpActiveBolus? activeBolus;
  final PatchPumpActiveTempBasal? activeTempBasal;
  final PatchPumpActivePause? activePause;
  final List<PatchPumpAlarm> activeAlarms;
  final PatchPumpSafetyPolicy safetyPolicy;
  final DateTime? lastUpdatedAt;

  /// 本次绑定成功时刻。图谱和记录只展示该时刻到当前时间的数据。
  final DateTime? boundAt;

  /// 植入成功时刻。首页佩戴时长从此刻起算。
  final DateTime? insertedAt;

  bool get isReady => connectionState == PatchPumpConnectionState.ready;

  /// 原型 `canSendTherapy`：蓝牙已就绪，且泵处于 04 已植入或 05 输注中。
  bool get canSendTherapy =>
      isReady &&
      (lifecycleStage == PatchPumpLifecycleStage.inserted || lifecycleStage == PatchPumpLifecycleStage.infusing);

  /// 输注暂停时泵仍已连接，基础率/大剂量页不展示「未连接泵」提示。
  bool get showTherapyDisconnectedHint =>
      !canSendTherapy && lifecycleStage != PatchPumpLifecycleStage.paused;

  String get therapyTemplateOnlyReason {
    if (!isReady) return '蓝牙未连接：只能预设参数';
    if (lifecycleStage == PatchPumpLifecycleStage.paused) {
      return '当前泵处于输注暂停状态：只能预设参数';
    }
    return '当前未佩戴泵：只能预设参数';
  }

  bool isBolusInfusingAt(DateTime now) => activeBolus?.isActiveAt(now) == true;

  bool isTempBasalActiveAt(DateTime now) => activeTempBasal?.isActiveAt(now) == true;

  bool get isBound => mac.isNotEmpty || sn.isNotEmpty;

  bool get isBleConnected =>
      connectionState != PatchPumpConnectionState.disconnected;

  bool get isLinked => isBleConnected && isBound;

  /// 已绑定但蓝牙已断开。未启用（0x01 自检成功待灌药）及未连接/初始化不提示。
  bool get showBleDisconnectedHint =>
      isBound &&
      !isBleConnected &&
      lifecycleStage != PatchPumpLifecycleStage.stopped &&
      lifecycleStage != PatchPumpLifecycleStage.awaitingFill &&
      lifecycleStage != PatchPumpLifecycleStage.initializing &&
      lifecycleStage != PatchPumpLifecycleStage.disconnected;

  bool get isWearing =>
      lifecycleStage == PatchPumpLifecycleStage.infusing || lifecycleStage == PatchPumpLifecycleStage.paused;

  bool get isStopped => lifecycleStage == PatchPumpLifecycleStage.stopped;

  bool get therapyPillsEnabled => !isStopped;

  PatchPumpSnapshot copyWith({
    PatchPumpConnectionState? connectionState,
    PatchPumpLifecycleStage? lifecycleStage,
    String? mac,
    String? sn,
    String? firmwareVersion,
    int? batteryPercent,
    int? reservoirX100,
    bool? reservoirUnknown,
    int? totalInfusedX100,
    bool? filled,
    bool? infusionRunning,
    int? deviceStatusCode,
    bool? personalEdition,
    PatchPumpBasalProfile? appliedBasalProfile,
    PatchPumpBasalProfile? basalPreset,
    PatchPumpBolusRecord? lastBolus,
    PatchPumpActiveBolus? activeBolus,
    PatchPumpActiveTempBasal? activeTempBasal,
    PatchPumpActivePause? activePause,
    List<PatchPumpAlarm>? activeAlarms,
    PatchPumpSafetyPolicy? safetyPolicy,
    DateTime? lastUpdatedAt,
    DateTime? boundAt,
    DateTime? insertedAt,
    bool clearBoundAt = false,
    bool clearInsertedAt = false,
    bool clearLastBolus = false,
    bool clearActiveBolus = false,
    bool clearActiveTempBasal = false,
    bool clearActivePause = false,
  }) {
    final nextUnknown = reservoirUnknown ??
        (reservoirX100 != null ? false : this.reservoirUnknown);
    return PatchPumpSnapshot(
      connectionState: connectionState ?? this.connectionState,
      lifecycleStage: lifecycleStage ?? this.lifecycleStage,
      mac: mac ?? this.mac,
      sn: sn ?? this.sn,
      firmwareVersion: firmwareVersion ?? this.firmwareVersion,
      batteryPercent: batteryPercent ?? this.batteryPercent,
      reservoirX100: nextUnknown
          ? null
          : (reservoirX100 ?? this.reservoirX100),
      reservoirUnknown: nextUnknown,
      totalInfusedX100: totalInfusedX100 ?? this.totalInfusedX100,
      filled: filled ?? this.filled,
      infusionRunning: infusionRunning ?? this.infusionRunning,
      deviceStatusCode: deviceStatusCode ?? this.deviceStatusCode,
      personalEdition: personalEdition ?? this.personalEdition,
      appliedBasalProfile: appliedBasalProfile ?? this.appliedBasalProfile,
      basalPreset: basalPreset ?? this.basalPreset,
      lastBolus: clearLastBolus ? null : (lastBolus ?? this.lastBolus),
      activeBolus: clearActiveBolus ? null : (activeBolus ?? this.activeBolus),
      activeTempBasal: clearActiveTempBasal ? null : (activeTempBasal ?? this.activeTempBasal),
      activePause: clearActivePause ? null : (activePause ?? this.activePause),
      activeAlarms: activeAlarms ?? this.activeAlarms,
      safetyPolicy: safetyPolicy ?? this.safetyPolicy,
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
      boundAt: clearBoundAt ? null : (boundAt ?? this.boundAt),
      insertedAt: clearInsertedAt ? null : (insertedAt ?? this.insertedAt),
    );
  }
}

class PatchPumpPersistedState {
  const PatchPumpPersistedState({
    required this.stage,
    this.mac = '',
    this.appliedBasalProfile,
    this.basalPreset,
    this.lastBolus,
    this.activeBolus,
    this.activeTempBasal,
    this.activePause,
    this.safetyPolicy,
    this.boundAt,
    this.insertedAt,
  });

  final PatchPumpLifecycleStage stage;
  final String mac;
  final PatchPumpBasalProfile? appliedBasalProfile;
  final PatchPumpBasalProfile? basalPreset;
  final PatchPumpBolusRecord? lastBolus;
  final PatchPumpActiveBolus? activeBolus;
  final PatchPumpActiveTempBasal? activeTempBasal;
  final PatchPumpActivePause? activePause;
  final PatchPumpSafetyPolicy? safetyPolicy;
  final DateTime? boundAt;
  final DateTime? insertedAt;

  Map<String, dynamic> toJson() => {
        'stage': stage.name,
        if (mac.isNotEmpty) 'mac': mac,
        if (appliedBasalProfile != null) 'appliedBasalProfile': appliedBasalProfile!.toJson(),
        if (basalPreset != null) 'basalPreset': basalPreset!.toJson(),
        if (lastBolus != null) 'lastBolus': lastBolus!.toJson(),
        if (activeBolus != null) 'activeBolus': activeBolus!.toJson(),
        if (activeTempBasal != null) 'activeTempBasal': activeTempBasal!.toJson(),
        if (activePause != null) 'activePause': activePause!.toJson(),
        if (safetyPolicy != null) 'safetyPolicy': safetyPolicy!.toJson(),
        if (boundAt != null) 'boundAt': boundAt!.millisecondsSinceEpoch,
        if (insertedAt != null) 'insertedAt': insertedAt!.millisecondsSinceEpoch,
      };

  factory PatchPumpPersistedState.fromJson(Map<String, dynamic> json) {
    final stageName = json['stage'] as String?;
    final stage = PatchPumpLifecycleStage.values.firstWhere(
      (value) => value.name == stageName,
      orElse: () => PatchPumpLifecycleStage.reconciliationRequired,
    );
    final basal = json['appliedBasalProfile'];
    final preset = json['basalPreset'];
    final bolus = json['lastBolus'];
    final activeBolus = json['activeBolus'];
    final activeTempBasal = json['activeTempBasal'];
    final activePause = json['activePause'];
    final safety = json['safetyPolicy'];
    final boundAtMs = json['boundAt'];
    final insertedAtMs = json['insertedAt'];
    return PatchPumpPersistedState(
      stage: stage,
      mac: (json['mac'] as String? ?? '').trim().toUpperCase(),
      appliedBasalProfile: basal is Map ? PatchPumpBasalProfile.fromJson(Map<String, dynamic>.from(basal)) : null,
      basalPreset: preset is Map ? PatchPumpBasalProfile.fromJson(Map<String, dynamic>.from(preset)) : null,
      lastBolus: bolus is Map ? PatchPumpBolusRecord.fromJson(Map<String, dynamic>.from(bolus)) : null,
      activeBolus: activeBolus is Map
          ? PatchPumpActiveBolus.fromJson(
              Map<String, dynamic>.from(activeBolus),
            )
          : null,
      activeTempBasal: activeTempBasal is Map
          ? PatchPumpActiveTempBasal.fromJson(
              Map<String, dynamic>.from(activeTempBasal),
            )
          : null,
      activePause: activePause is Map
          ? PatchPumpActivePause.fromJson(
              Map<String, dynamic>.from(activePause),
            )
          : null,
      safetyPolicy: safety is Map ? PatchPumpSafetyPolicy.fromJson(Map<String, dynamic>.from(safety)) : null,
      boundAt: boundAtMs is int && boundAtMs > 0 ? DateTime.fromMillisecondsSinceEpoch(boundAtMs) : null,
      insertedAt: insertedAtMs is int && insertedAtMs > 0
          ? DateTime.fromMillisecondsSinceEpoch(insertedAtMs)
          : null,
    );
  }
}
