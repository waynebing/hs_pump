import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_payload_cipher.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_security_context.dart';

abstract class PatchPumpTransport {
  Stream<Map<String, dynamic>> get events;

  PatchPumpSecurityContext get securityContext;

  Future<bool> startScan();
  Future<bool> stopScan();
  Future<bool> connect({required String mac, required String sn});
  Future<bool> disconnect();
  Future<bool> isSessionReady();
  Future<void> waitUntilEventChannelReady();

  /// Plaintext frame (FCB=0, V1.5 default).
  Future<int?> sendPlainFrameWithSeq({
    required int cmd,
    String? payloadHex,
    int? seq,
  });

  /// Encrypted frame (FCB ENC=1). Requires [securityContext.encryptedCipher].
  Future<int?> sendEncryptedFrameWithSeq({
    required int cmd,
    String? payloadHex,
    int? seq,
  });

  /// Dispatches to plain or encrypted send based on [mode].
  Future<int?> sendFrameWithSeq({
    required int cmd,
    String? payloadHex,
    int? seq,
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) {
    switch (mode) {
      case PatchPumpFrameMode.plain:
        return sendPlainFrameWithSeq(cmd: cmd, payloadHex: payloadHex, seq: seq);
      case PatchPumpFrameMode.encrypted:
        return sendEncryptedFrameWithSeq(
          cmd: cmd,
          payloadHex: payloadHex,
          seq: seq,
        );
    }
  }

  void configureEncryptedCipher(PatchPumpPayloadCipher? cipher);
}
