import 'pump_constants.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_byte_util.dart';

/// 组包 / 解包 7e7e … 2e2e 明文帧（加解密不在此层处理）。
abstract final class PumpFrame {
  static int readCommandLe(List<int> frame) {
    if (frame.length < 6) {
      return -1;
    }
    return PumpByteUtil.readUint16Le(frame, 4);
  }

  static int readCommandBe(List<int> frame) {
    if (frame.length < 6) {
      return -1;
    }
    return PumpByteUtil.readUint16Be(frame, 4);
  }

  /// 解析指令字：协议为大端；兼容少数固件以小端回传。
  static int readCommand(List<int> frame) {
    final le = readCommandLe(frame);
    if (_isKnownCommand(le)) {
      return le;
    }
    final be = readCommandBe(frame);
    if (_isKnownCommand(be)) {
      return be;
    }
    return le;
  }

  static bool _isKnownCommand(int cmd) {
    switch (cmd) {
      case PumpConstants.cmdPairRequest:
      case PumpConstants.cmdPairCode:
      case PumpConstants.cmdHostDisconnect:
      case PumpConstants.cmdHistoryLargeBolus:
      case PumpConstants.cmdHistoryTempBasal:
      case PumpConstants.cmdHistoryChangeMed:
      case PumpConstants.cmdHistoryDailyTotal:
      case PumpConstants.cmdHistoryAlarm:
      case PumpConstants.cmdHistoryDone:
      case PumpConstants.cmdHistoryRecentBolus2h:
      case PumpConstants.cmdHistoryRecentTemp5h:
      case PumpConstants.cmdQueryHistoryIndex:
      case PumpConstants.cmdQueryHistoryFromIndex:
      case PumpConstants.cmdQueryDeliveryStatus:
      case PumpConstants.cmdQueryBasicStatus:
      case PumpConstants.cmdQueryCurrentBasalRate:
      case PumpConstants.cmdQueryAlarmStatus:
      case PumpConstants.cmdQuerySquareWaveBolusStatus:
      case PumpConstants.cmdQueryPercentTempBasalStatus:
      case PumpConstants.cmdQueryAbsoluteTempBasalStatus:
      case PumpConstants.cmdQueryMaxLimits:
      case PumpConstants.cmdQueryBasalProfile:
      case PumpConstants.cmdQueryBasalMode:
      case PumpConstants.cmdSetBasalProfile48:
      case PumpConstants.cmdSetPresetBolus:
      case PumpConstants.cmdGetPresetBolus:
      case PumpConstants.cmdControlInfusionPause:
      case PumpConstants.cmdGetPumpTime:
      case PumpConstants.cmdSetPumpTime:
      case PumpConstants.cmdQueryBasalSegmentStatus:
        return true;
      default:
        return false;
    }
  }

  static bool isPumpOrigin(List<int> frame) {
    final res = readResByte(frame);
    return res == (PumpConstants.resPump & 0xff);
  }

  static int readResByte(List<int>? frame) {
    if (frame == null || frame.length < 4) {
      return -1;
    }
    return frame[3] & 0xff;
  }

  /// 指令后负载（不含 res、cmd、CRC、帧尾）。
  static List<int> readPayload(List<int>? frame) {
    if (frame == null || frame.length < 7) {
      return const [];
    }
    final innerLen = frame[2] & 0xff;
    final dataLen = innerLen - 3;
    if (dataLen <= 0) {
      return const [];
    }
    var end = 6 + dataLen;
    if (end > frame.length - 4) {
      end = frame.length - 4;
    }
    if (end <= 6) {
      return const [];
    }
    return frame.sublist(6, end);
  }

  /// 在缓冲任意位置查找第一帧完整 7e7e…2e2e。
  /// 返回 `[startOffsetInclusive, frameLength]`，未凑齐返回 null。
  static List<int>? findFirstCompleteFrameSpan(List<int> buf, int len) {
    if (len < 6) {
      return null;
    }
    for (var s = 0; s + 4 <= len; s++) {
      if (buf[s] != 0x7e || buf[s + 1] != 0x7e) {
        continue;
      }
      final innerLen = buf[s + 2] & 0xff;
      final frameEnd = s + 3 + innerLen + 2 + 2;
      if (frameEnd > len) {
        return null;
      }
      if (buf[frameEnd - 2] == 0x2e && buf[frameEnd - 1] == 0x2e) {
        return [s, frameEnd - s];
      }
    }
    return null;
  }

  static List<int> sliceFrame(List<int> buf, int offset, int frameLen) {
    return buf.sublist(offset, offset + frameLen);
  }
}
