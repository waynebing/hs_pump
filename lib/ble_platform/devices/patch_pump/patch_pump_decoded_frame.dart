import 'dart:typed_data';

/// Inner payload after optional decryption.
class PatchPumpDecodedFrame {
  const PatchPumpDecodedFrame({
    required this.seq,
    required this.cmd,
    required this.data,
    required this.encrypted,
    required this.fcb,
  });

  final int seq;
  final int cmd;
  final Uint8List data;
  final bool encrypted;
  final int fcb;
}
