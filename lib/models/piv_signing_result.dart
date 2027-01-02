import 'dart:typed_data';

import 'package:canokey_console/src/rust/api/protocol.dart' show ProtocolError;

sealed class PivSigningResult {
  const PivSigningResult();
}

final class PivSigned extends PivSigningResult {
  const PivSigned(this.signature);
  final Uint8List signature;
}

/// Only a failed VERIFY can identify an incorrect PIN. A later signing
/// command can fail its security policy even after a successful VERIFY.
final class PivPinRejected extends PivSigningResult {
  const PivPinRejected({this.remaining, this.blocked = false});
  final int? remaining;
  final bool blocked;

  factory PivPinRejected.fromStatus(int? status) {
    if (status == 0x6983) return const PivPinRejected(blocked: true);
    if (status != null && (status & 0xfff0) == 0x63c0) {
      return PivPinRejected(remaining: status & 0xf, blocked: status == 0x63c0);
    }
    return const PivPinRejected();
  }
}

enum PivSigningError implements PivSigningResult {
  readFailed,
  unsupported,
  noPublicKey,
  pinFormat,
  pinVerification,
  noKey,
  authorization,
  conditions,
  invalidInput,
  invalidResponse,
  connection,
  unknown;

  static PivSigningResult fromSigningCommand(ProtocolError details) {
    final sw = details.statusWord;
    return switch (details.kind) {
      'UnsupportedFeature' ||
      'UnsupportedDevice' ||
      'UnsupportedAlgorithm' => unsupported,
      'NotFound' => noKey,
      'SecurityStatusNotSatisfied' || 'AuthenticationFailed' => authorization,
      'ConditionsNotSatisfied' => conditions,
      'InvalidArgument' => invalidInput,
      'InvalidResponse' || 'ProtocolViolation' => invalidResponse,
      _ when details.phase == 'Parsing' => invalidResponse,
      _ when sw == 0x6a80 || sw == 0x6700 => invalidInput,
      _ when sw != null => PivSigningStatus(sw),
      _ => unknown,
    };
  }
}

/// Retain only the numeric status, never the command, PIN or input bytes.
final class PivSigningStatus extends PivSigningResult {
  const PivSigningStatus(this.word);
  final int word;
}
