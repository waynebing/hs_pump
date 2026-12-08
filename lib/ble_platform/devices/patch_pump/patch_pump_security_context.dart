import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_payload_cipher.dart';

/// Holds plaintext and optional encrypted payload ciphers for a session.
class PatchPumpSecurityContext {
  PatchPumpSecurityContext({
    PatchPumpPayloadCipher? plaintextCipher,
    this.encryptedCipher,
  }) : plaintextCipher = plaintextCipher ?? const PatchPumpPlaintextPayloadCipher();

  final PatchPumpPayloadCipher plaintextCipher;
  final PatchPumpPayloadCipher? encryptedCipher;

  PatchPumpPayloadCipher cipherFor({required bool encrypted}) {
    if (encrypted) {
      final cipher = encryptedCipher;
      if (cipher == null) {
        throw StateError(
          'encrypted patch pump commands require encryptedCipher',
        );
      }
      return cipher;
    }
    return plaintextCipher;
  }

  bool get supportsEncryptedCommands => encryptedCipher != null;
}

enum PatchPumpFrameMode {
  plain,
  encrypted,
}
