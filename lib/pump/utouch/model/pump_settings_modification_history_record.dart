import '../protocol/pump_protocol_util.dart';
import 'pump_wall_time.dart';

/// 泵设置修改历史（协议 4.9.3.7，16 字节，4.9.2 type=5）。
class PumpSettingsModificationHistoryRecord {
  const PumpSettingsModificationHistoryRecord({
    required this.time,
    required this.flag,
    required this.controlAction,
    required this.value,
    required this.historyIndex,
  });

  final PumpWallTime time;
  final int flag;
  final int controlAction;
  final int value;
  final int historyIndex;

  @override
  String toString() {
    return 'SettingsModIndexed{time=$time, '
        'flag=${PumpProtocolUtil.pumpSettingsFlagLabel(flag)}, '
        'action=${PumpProtocolUtil.pumpSettingsControlLabel(flag, controlAction)}, '
        'value=$value, index=$historyIndex}';
  }
}
