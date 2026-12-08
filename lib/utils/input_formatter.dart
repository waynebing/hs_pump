import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

class InputFormatter extends TextInputFormatter {
  final RegExp _numberOrKeywordReg;

  InputFormatter(this._numberOrKeywordReg);

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    if (_numberOrKeywordReg.hasMatch(newValue.text.toUpperCase())) {
      return newValue;
    }
    return oldValue;
  }
}

/// 小数输入：限制格式并在超过 [maxValue] 时拒绝输入并触发 [onExceedMax]。
class MaxDecimalInputFormatter extends TextInputFormatter {
  MaxDecimalInputFormatter({
    required this.maxValue,
    this.maxFractionDigits = 3,
    this.onExceedMax,
  });

  final double maxValue;
  final int maxFractionDigits;
  final VoidCallback? onExceedMax;

  static const double _epsilon = 1e-9;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty) {
      return newValue;
    }
    final pattern =
        RegExp(r'^\d*\.?\d{0,' '${maxFractionDigits.toString()}' r'}$');
    if (!pattern.hasMatch(text)) {
      return oldValue;
    }
    if (_wouldExceedMax(text)) {
      _notifyExceedMax();
      return oldValue;
    }
    return newValue;
  }

  void _notifyExceedMax() {
    final callback = onExceedMax;
    if (callback == null) {
      return;
    }
    // 输入法回调中同步 toast 可能不显示，延后到下一帧。
    SchedulerBinding.instance.addPostFrameCallback((_) {
      callback();
    });
  }

  bool _wouldExceedMax(String text) {
    final parsed = _parseNumeric(text);
    if (parsed == null) {
      return false;
    }
    return parsed > maxValue + _epsilon;
  }

  double? _parseNumeric(String text) {
    if (text.isEmpty || text == '.') {
      return null;
    }
    if (text.endsWith('.')) {
      return double.tryParse(text.substring(0, text.length - 1));
    }
    return double.tryParse(text);
  }
}
