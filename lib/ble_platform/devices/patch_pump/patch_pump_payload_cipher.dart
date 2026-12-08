import 'dart:typed_data';

/// Payload-level cipher for patch pump FCB ENC=1 frames.
///
/// V1.2 does not define the algorithm; inject a device-specific implementation
/// via [PatchPumpEncryptedPayloadCipher.delegate].
abstract interface class PatchPumpPayloadCipher {
  bool get isEncrypted;

  Uint8List encryptPayload(Uint8List plaintextPayload);

  Uint8List decryptPayload(Uint8List ciphertextPayload);
}

/// Identity transform for FCB=0 plaintext frames (V1.2 default).
final class PatchPumpPlaintextPayloadCipher implements PatchPumpPayloadCipher {
  const PatchPumpPlaintextPayloadCipher();

  @override
  bool get isEncrypted => false;

  @override
  Uint8List encryptPayload(Uint8List plaintextPayload) => Uint8List.fromList(plaintextPayload);

  @override
  Uint8List decryptPayload(Uint8List ciphertextPayload) => Uint8List.fromList(ciphertextPayload);
}

/// Wraps a device-specific algorithm when the pump enables FCB ENC.
final class PatchPumpEncryptedPayloadCipher implements PatchPumpPayloadCipher {
  PatchPumpEncryptedPayloadCipher(this._delegate);

  final PatchPumpPayloadCipher _delegate;

  @override
  bool get isEncrypted => true;

  @override
  Uint8List encryptPayload(Uint8List plaintextPayload) => _delegate.encryptPayload(plaintextPayload);

  @override
  Uint8List decryptPayload(Uint8List ciphertextPayload) => _delegate.decryptPayload(ciphertextPayload);
}
