import 'package:ecare_health_flutter/pump/utouch/protocol/pump_constants.dart';
import 'package:ecare_health_flutter/pump/utouch/protocol/pump_frame.dart';

/// BLE 传输层帧工具（业务解析在 Flutter pump 层）。
abstract final class UtouchPumpTransportUtil {
  static String formatCmdHex(int cmd16) {
    return (cmd16 & 0xffff).toRadixString(16).padLeft(4, '0').toUpperCase();
  }

  /// 泵侧应答帧：res 为 0xF2 或 0xF3。
  static bool isPumpResponseFrame(List<int>? frame) {
    if (frame == null || frame.length < 4) {
      return false;
    }
    final res = PumpFrame.readResByte(frame);
    return res == (PumpConstants.resPump & 0xff) || res == 0xf3;
  }

  /// 0x0293 索引历史上传结束：payload 首字节 flag=0（§4.4.4）。
  static bool isIndexedHistoryStreamBatchEnd(List<int>? frame) {
    if (frame == null) {
      return false;
    }
    if (PumpFrame.readCommand(frame) != PumpConstants.cmdQueryHistoryFromIndex) {
      return false;
    }
    final payload = PumpFrame.readPayload(frame);
    return payload.isNotEmpty && (payload[0] & 0xff) == 0;
  }
}
