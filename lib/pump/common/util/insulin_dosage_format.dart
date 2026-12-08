/// 大剂量/基础率剂量：库内四舍五入保留 3 位小数；剩余药量保留 1 位小数。
abstract final class InsulinDosageFormat {
  static const int _storageScale = 3;
  static const int _remainingStorageScale = 1;
  static const int _basalDisplayScale = 1;
  /// 泵端剂量步进（U）：0.025 的整数倍。
  static const double doseQuantum = 0.025;
  static const int _doseQuantumFactor = 40;

  static String forStorage(num units) {
    return units.toStringAsFixed(_storageScale);
  }

  /// 基础率 / 大剂量落库：四舍五入 3 位小数。
  static double? toStorageDouble(dynamic value) {
    final parsed = _parseNum(value);
    if (parsed == null) {
      return null;
    }
    return double.parse(forStorage(parsed));
  }

  /// 剩余药量 / 日总量落库：四舍五入 1 位小数。
  static double? toRemainingStorageDouble(dynamic value) {
    final parsed = _parseNum(value);
    if (parsed == null) {
      return null;
    }
    return double.parse(parsed.toStringAsFixed(_remainingStorageScale));
  }

  static String forStorageFromString(String? value) {
    if (value == null || value.trim().isEmpty) {
      return value ?? '';
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null) {
      return value.trim();
    }
    return forStorage(parsed);
  }

  static String forDisplay(String? storedValue) {
    return _roundFixedDecimalString(
      forStorageFromString(storedValue),
      _storageScale,
      _basalDisplayScale,
    );
  }

  /// 当前基础率界面展示：千分位精度，去末尾 0，至少 1 位小数（1.000→1.0，1.090→1.09）。
  static String forCurrentBasalDisplay(num value) {
    return _stripTrailingZerosMinOneDecimal(forStorage(value));
  }

  /// 基础率 / 大剂量界面展示：最多 3 位小数，去掉末尾 0，至少保留 1 位小数（1.000 → 1.0）。
  static String forDoseDisplay(num value) {
    return _stripTrailingZerosMinOneDecimal(forStorage(value));
  }

  static String forDoseDisplayFromString(String? storedValue) {
    if (storedValue == null || storedValue.trim().isEmpty) {
      return storedValue ?? '';
    }
    final parsed = double.tryParse(storedValue.trim());
    if (parsed == null) {
      return storedValue.trim();
    }
    return forDoseDisplay(parsed);
  }

  /// 界面展示：基于定点字符串四舍五入，避免 double 往返误差（1.150 → 1.2）。
  static String forMetricDisplay(num value, {int fractionDigits = 1}) {
    return _roundFixedDecimalString(
      forStorage(value),
      _storageScale,
      fractionDigits,
    );
  }

  /// 剩余药量界面展示：1 位小数。
  static String forRemainingDisplay(num value) {
    return _roundFixedDecimalString(
      value.toStringAsFixed(_remainingStorageScale),
      _remainingStorageScale,
      _remainingStorageScale,
    );
  }

  static String forBolusDisplay(String? storedValue) {
    return forDoseDisplayFromString(storedValue);
  }

  /// 确认/下发：四舍五入到 [doseQuantum]（0.025U）整数倍。
  static double quantizeToDoseQuantum(double units) {
    if (units <= 0) {
      return 0;
    }
    final quantized =
        (_doseQuantumFactor * units).round() / _doseQuantumFactor;
    return double.parse(forStorage(quantized));
  }

  /// 是否为 0.025U 整数倍（步进前先对齐）。
  static bool isDoseQuantumMultiple(double units) {
    if (units <= 0) {
      return true;
    }
    final quantized = quantizeToDoseQuantum(units);
    return (units - quantized).abs() < 1e-9;
  }

  /// 步进前：非 0.025 整数倍则先量化，已是整数倍则保留三位精度。
  static double normalizeForStepping(double units) {
    if (units <= 0) {
      return 0;
    }
    if (isDoseQuantumMultiple(units)) {
      return toStorageDouble(units) ?? units;
    }
    return quantizeToDoseQuantum(units);
  }

  static String normalizeForMatch(String? dosage) {
    return forStorageFromString(dosage);
  }

  static bool equalsForMatch(String? a, String? b) {
    return normalizeForMatch(a) == normalizeForMatch(b);
  }

  static num? _parseNum(dynamic value) {
    if (value == null) {
      return null;
    }
    if (value is num) {
      return value;
    }
    return double.tryParse('$value');
  }

  static String _roundFixedDecimalString(
    String? value,
    int sourceScale,
    int targetScale,
  ) {
    if (value == null || value.trim().isEmpty) {
      return value ?? '';
    }
    final trimmed = value.trim();
    final negative = trimmed.startsWith('-');
    final unsigned = negative ? trimmed.substring(1) : trimmed;
    final parts = unsigned.split('.');
    final intPart = parts[0];
    if (!RegExp(r'^\d+$').hasMatch(intPart) ||
        (parts.length > 1 && !RegExp(r'^\d+$').hasMatch(parts[1]))) {
      return trimmed;
    }
    final frac = parts.length > 1 ? parts[1] : '';
    final sourceDigits = frac.padRight(sourceScale, '0').substring(0, sourceScale);
    var units = int.parse('$intPart$sourceDigits');
    final divisor = _pow10(sourceScale - targetScale);
    units = (units + divisor ~/ 2) ~/ divisor;
    final displayDivisor = _pow10(targetScale);
    final dispInt = units ~/ displayDivisor;
    final dispFrac = units % displayDivisor;
    final formatted =
        '$dispInt.${dispFrac.toString().padLeft(targetScale, '0')}';
    return negative ? '-$formatted' : formatted;
  }

  static int _pow10(int exponent) {
    var result = 1;
    for (var i = 0; i < exponent; i++) {
      result *= 10;
    }
    return result;
  }
  static String _stripTrailingZerosMinOneDecimal(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return trimmed;
    }
    final negative = trimmed.startsWith('-');
    final unsigned = negative ? trimmed.substring(1) : trimmed;
    final parts = unsigned.split('.');
    final intPart = parts[0];
    if (parts.length < 2) {
      return '${negative ? '-' : ''}$intPart.0';
    }
    var frac = parts[1];
    while (frac.length > 1 && frac.endsWith('0')) {
      frac = frac.substring(0, frac.length - 1);
    }
    if (frac.isEmpty) {
      frac = '0';
    }
    return '${negative ? '-' : ''}$intPart.$frac';
  }
}
