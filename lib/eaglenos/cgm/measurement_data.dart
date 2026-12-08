class MeasurementData {
  static final int FLAG_LOW_BATTERY = 1; //电池电压-电量不足
  static final int FLAG_TEMP_TOO_HIGH = 2; //温度异常-过高
  static final int FLAG_TEMP_TOO_LOW = 4; //温度异常-过低
  static final int FLAG_AFE_ABNORMAL = 8; //AFE异常
  static final int FLAG_CURRENT_INVALID = 16; //电流过大或过小失效
  static final int FLAG_GLUCOSE_CHANGE_TOO_FAST = 32; //血糖变化过快失效

  double? originalValue;
  int? timeOffset;
  int measurementStatus;
  double? current;
  double? temperature;
  double? batteryVoltage;
  int? wePotential;
  int? rePotential;
  int? cePotential;

  MeasurementData(this.measurementStatus);

  double? getOriginalValue() {
    return originalValue;
  }

  double? getBatteryVoltage() {
    return batteryVoltage;
  }

  int? getTimeOffset() {
    return timeOffset;
  }

  bool isFlagSet(int flag) {
    return (measurementStatus & flag) != 0;
  }

  // 是否低电量
  bool isLowBattery() {
    return isFlagSet(1);
  }

  // 是否温度过高
  bool isTemperatureTooHigh() {
    return isFlagSet(2);
  }

  // 是否温度过低
  bool isTemperatureTooLow() {
    return isFlagSet(4);
  }

  // 是否AFE异常
  bool isAfeAbnormal() {
    return isFlagSet(8);
  }

  // 是否电流无效
  bool isCurrentInvalid() {
    return isFlagSet(16);
  }

  // 是否血糖变化过快
  bool isGlucoseChangeTooFast() {
    return isFlagSet(32);
  }

  // 是否正常状态
  bool isNormal() {
    return measurementStatus == 0;
  }
}
