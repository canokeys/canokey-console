import 'package:canokey_console/models/piv.dart';
import 'package:flutter/foundation.dart';

/// Public information displayed before a write. Do not keep references to
/// mutable controller caches or any credentials here.
class PivSlotReview {
  PivSlotReview({
    required this.slot,
    required this.serial,
    required this.metadataSupported,
    required this.stale,
    required SlotInfo? key,
    required this.hasCertificate,
    required Uint8List? certificate,
    required this.subject,
    required this.issuer,
    required this.validTo,
  }) : algorithm = key?.algorithm,
       pinPolicy = key?.pinPolicy,
       touchPolicy = key?.touchPolicy,
       public = List.unmodifiable(key?.public ?? const <int>[]),
       certificate = certificate == null
           ? null
           : Uint8List.fromList(certificate).asUnmodifiableView();

  final String slot;
  final String? serial;
  final bool metadataSupported, stale, hasCertificate;
  final AlgorithmType? algorithm;
  final PinPolicy? pinPolicy;
  final TouchPolicy? touchPolicy;
  final List<int> public;
  final Uint8List? certificate;
  final String? subject, issuer, validTo;
  int get id => int.parse(slot, radix: 16);
  bool get hasKey => algorithm != null;
  bool get keyUnknown => !metadataSupported || stale;

  bool matches(SlotInfo? key, Uint8List? bytes) =>
      (!metadataSupported ||
          (algorithm == key?.algorithm &&
              pinPolicy == key?.pinPolicy &&
              touchPolicy == key?.touchPolicy &&
              listEquals(public, key?.public ?? const <int>[]))) &&
      hasCertificate == (bytes != null) &&
      listEquals(certificate, bytes);

  // Advance before sending a mutating command. A lost response cannot prove
  // that the card rolled back a key or certificate.
  PivWriteStage stage = PivWriteStage.beforeWrite;
}

enum PivWriteStage {
  beforeWrite,
  cardChanged,
  changed,
  keyPending,
  keyWritten,
  certificatePending,
  keyWrittenCertificatePending,
}
