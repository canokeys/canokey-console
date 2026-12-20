import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/tlv.dart';
import 'package:canokey_console/src/rust/api/crypto.dart';
import 'package:get/get.dart';

enum AlgorithmType {
  unknown(0x00),
  pin(0xFF),
  tdes(0x03),
  aes128(0x08),
  aes192(0x0A),
  aes256(0x0C),
  rsa1024(0x06),
  rsa2048(0x07),
  rsa3072(0x05),
  rsa4096(0x16),
  eccp256(0x11),
  eccp384(0x14),
  eccp521(0x15),
  secp256k1(0x53),
  sm2(0x54),
  ed25519(0xE0),
  x25519(0xE1),
  mldsa65(0xE2),
  mlkem768(0xE3),
  mldsa44(0xE4),
  mlkem512(0xE5);

  const AlgorithmType(this.value);

  static AlgorithmType fromValue(int value) => values.firstWhere(
    (entry) => entry.value == value,
    orElse: () => throw ArgumentError('Invalid algorithm value: $value'),
  );

  final int value;

  bool get isMlDsa => this == mldsa44 || this == mldsa65;
  bool get isMlKem => this == mlkem512 || this == mlkem768;
  int? get ciphertextLength => switch (this) {
    mlkem512 => 768,
    mlkem768 => 1088,
    _ => null,
  };
  int? get seedLength => switch (this) {
    mldsa44 || mldsa65 => 32,
    mlkem512 || mlkem768 => 64,
    _ => null,
  };

  String get label => switch (this) {
    AlgorithmType.eccp256 => 'ECC P-256',
    AlgorithmType.eccp384 => 'ECC P-384',
    AlgorithmType.eccp521 => 'ECC P-521',
    AlgorithmType.secp256k1 => 'secp256k1',
    AlgorithmType.sm2 => 'SM2',
    AlgorithmType.ed25519 => 'Ed25519',
    AlgorithmType.rsa2048 => 'RSA 2048',
    AlgorithmType.rsa3072 => 'RSA 3072',
    AlgorithmType.rsa4096 => 'RSA 4096',
    AlgorithmType.mldsa65 => 'ML-DSA-65',
    AlgorithmType.mlkem768 => 'ML-KEM-768',
    AlgorithmType.mldsa44 => 'ML-DSA-44',
    AlgorithmType.mlkem512 => 'ML-KEM-512',
    _ => name.toUpperCase(),
  };
}

class PivAlgorithmExtensionConfig {
  final bool enabled;
  final int ed25519;
  final int rsa3072;
  final int rsa4096;
  final int x25519;
  final int secp256k1;
  final int sm2;
  final int secp521r1;
  final int mldsa65;
  final int mlkem768;
  final int? mldsa44;
  final int? mlkem512;
  // Keep the additional Ed448, X448, ML-DSA-87 and ML-KEM-1024 IDs intact
  // even though Console does not offer operations for them yet.
  final List<int> additionalIds;
  bool get hasFullV4Map => mldsa44 != null && additionalIds.length == 4;

  const PivAlgorithmExtensionConfig({
    required this.enabled,
    required this.ed25519,
    required this.rsa3072,
    required this.rsa4096,
    required this.x25519,
    required this.secp256k1,
    required this.sm2,
    required this.secp521r1,
    required this.mldsa65,
    required this.mlkem768,
    this.mldsa44,
    this.mlkem512,
    this.additionalIds = const [],
  }) : assert((mldsa44 == null) == (mlkem512 == null));

  static const defaults = PivAlgorithmExtensionConfig(
    enabled: true,
    ed25519: 0xE0,
    rsa3072: 0x05,
    rsa4096: 0x16,
    x25519: 0xE1,
    secp256k1: 0x53,
    sm2: 0x54,
    secp521r1: 0x15,
    mldsa65: 0xE2,
    mlkem768: 0xE3,
  );

  static const legacyV2 = PivAlgorithmExtensionConfig(
    enabled: true,
    ed25519: 0x22,
    rsa3072: 0x50,
    rsa4096: 0x51,
    x25519: 0x52,
    secp256k1: 0x53,
    sm2: 0x54,
    secp521r1: 0x15,
    mldsa65: 0xE2,
    mlkem768: 0xE3,
  );

  List<int> encode() => [
    enabled ? 0x01 : 0x00,
    ed25519,
    rsa3072,
    rsa4096,
    x25519,
    secp256k1,
    secp521r1,
    sm2,
    mldsa65,
    mlkem768,
    ?mldsa44,
    ?mlkem512,
    ...additionalIds,
  ];

  Map<int, AlgorithmType> toAlgorithmMap() => {
    ed25519: AlgorithmType.ed25519,
    rsa3072: AlgorithmType.rsa3072,
    rsa4096: AlgorithmType.rsa4096,
    x25519: AlgorithmType.x25519,
    secp256k1: AlgorithmType.secp256k1,
    sm2: AlgorithmType.sm2,
    secp521r1: AlgorithmType.eccp521,
    mldsa65: AlgorithmType.mldsa65,
    mlkem768: AlgorithmType.mlkem768,
    ?mldsa44: AlgorithmType.mldsa44,
    ?mlkem512: AlgorithmType.mlkem512,
  };

  int idFor(AlgorithmType algorithm) {
    return switch (algorithm) {
      AlgorithmType.ed25519 => ed25519,
      AlgorithmType.rsa3072 => rsa3072,
      AlgorithmType.rsa4096 => rsa4096,
      AlgorithmType.x25519 => x25519,
      AlgorithmType.secp256k1 => secp256k1,
      AlgorithmType.sm2 => sm2,
      AlgorithmType.eccp521 => secp521r1,
      AlgorithmType.mldsa65 => mldsa65,
      AlgorithmType.mlkem768 => mlkem768,
      AlgorithmType.mldsa44 => mldsa44 ?? algorithm.value,
      AlgorithmType.mlkem512 => mlkem512 ?? algorithm.value,
      _ => algorithm.value,
    };
  }

  static PivAlgorithmExtensionConfig decode(List<int> data) {
    if (data.length < 7) {
      throw ArgumentError(
        'Invalid PIV algorithm extension config length: ${data.length}',
      );
    }
    return PivAlgorithmExtensionConfig(
      enabled: data[0] != 0x00,
      ed25519: data[1],
      rsa3072: data[2],
      rsa4096: data[3],
      x25519: data[4],
      secp256k1: data[5],
      sm2: data.length >= 8 ? data[7] : data[6],
      secp521r1: data.length >= 8
          ? data[6]
          : PivAlgorithmExtensionConfig.defaults.secp521r1,
      mldsa65: data.length >= 9
          ? data[8]
          : PivAlgorithmExtensionConfig.defaults.mldsa65,
      mlkem768: data.length >= 10
          ? data[9]
          : PivAlgorithmExtensionConfig.defaults.mlkem768,
      mldsa44: data.length >= 12 ? data[10] : null,
      mlkem512: data.length >= 12 ? data[11] : null,
      additionalIds: List.unmodifiable(data.skip(12)),
    );
  }
}

enum PinPolicy {
  defaultPolicy(0x00),
  never(0x01),
  once(0x02),
  always(0x03);

  const PinPolicy(this.value);

  static PinPolicy fromValue(int value) => values.firstWhere(
        (entry) => entry.value == value,
        orElse: () => throw ArgumentError('Invalid pin policy value: $value'),
      );

  @override
  String toString() {
    switch (this) {
      case PinPolicy.defaultPolicy:
        return S.of(Get.context!).pivPinPolicyDefault;
      case PinPolicy.never:
        return S.of(Get.context!).pivPinPolicyNever;
      case PinPolicy.once:
        return S.of(Get.context!).pivPinPolicyOnce;
      case PinPolicy.always:
        return S.of(Get.context!).pivPinPolicyAlways;
    }
  }

  final int value;
}

PinPolicy recommendedPivPinPolicy(String slotNumber) {
  return switch (slotNumber.toUpperCase()) {
    '9C' => PinPolicy.always,
    '9E' => PinPolicy.never,
    _ => PinPolicy.once,
  };
}

enum TouchPolicy {
  defaultPolicy(0x00),
  never(0x01),
  always(0x02),
  cached(0x03);

  const TouchPolicy(this.value);

  static TouchPolicy fromValue(int value) => values.firstWhere(
        (entry) => entry.value == value,
        orElse: () => throw ArgumentError('Invalid touch policy value: $value'),
      );

  @override
  String toString() {
    switch (this) {
      case TouchPolicy.defaultPolicy:
        return S.of(Get.context!).pivTouchPolicyDefault;
      case TouchPolicy.never:
        return S.of(Get.context!).pivTouchPolicyNever;
      case TouchPolicy.always:
        return S.of(Get.context!).pivTouchPolicyAlways;
      case TouchPolicy.cached:
        return S.of(Get.context!).pivTouchPolicyCached;
    }
  }

  final int value;
}

enum Origin {
  generated(0x01),
  imported(0x02);

  const Origin(this.value);

  static Origin fromValue(int value) => values.firstWhere(
        (entry) => entry.value == value,
        orElse: () => throw ArgumentError('Invalid origin value: $value'),
      );

  final int value;
}

class SlotInfo {
  final int number;
  final AlgorithmType algorithm;
  // The card's byte can remain unresolved while INS EE needs authentication.
  final int? wireAlgorithm;

  String get algorithmLabel {
    if (algorithm != AlgorithmType.unknown) return algorithm.label;
    final id = wireAlgorithm?.toRadixString(16).padLeft(2, '0').toUpperCase();
    return '${S.current.pivStatusUnknown} (0x${id ?? '??'})';
  }

  final PinPolicy pinPolicy;
  final TouchPolicy touchPolicy;
  final Origin origin;
  final List<int> public;
  final bool defaultValue;
  final int retriesCount;
  final int remainingCount;
  List<int>? certBytes;
  X509CertData? cert;

  SlotInfo(
      this.number,
      this.algorithm,
      this.pinPolicy,
      this.touchPolicy,
      this.origin,
      this.public,
      this.defaultValue,
      this.retriesCount,
      this.remainingCount,
      {this.wireAlgorithm});

  static SlotInfo parse(
    int number,
    List<int> buf, {
    AlgorithmType Function(int wireId)? resolveAlgorithm,
    PivAlgorithmExtensionConfig algorithmExtensionConfig =
        PivAlgorithmExtensionConfig.defaults,
  }) {
    Map map = TLV.parse(buf);
    List<int> requiredField(int tag, int length) {
      final value = map[tag];
      if (value is! List<int> || value.length != length) {
        throw FormatException(
          'PIV metadata lacks a displayable field ${tag.toRadixString(16)}',
        );
      }
      return value;
    }
    final algoId = requiredField(0x01, 1)[0];
    var algo = resolveAlgorithm != null
        ? resolveAlgorithm(algoId)
        : algorithmExtensionConfig.enabled
        ? (algorithmExtensionConfig.toAlgorithmMap()[algoId] ??
            AlgorithmType.fromValue(algoId))
        : AlgorithmType.fromValue(algoId);
    var pinPolicy = PinPolicy.defaultPolicy;
    var touchPolicy = TouchPolicy.defaultPolicy;
    if (number != 0x80 && number != 0x81) {
      pinPolicy = PinPolicy.fromValue(requiredField(0x02, 2)[0]);
      touchPolicy = TouchPolicy.fromValue(requiredField(0x02, 2)[1]);
    }
    var origin = Origin.generated;
    if (number != 0x80 && number != 0x81 && number != 0x9B) {
      origin = Origin.fromValue(requiredField(0x03, 1)[0]);
    }
    List<int> public = [];
    if (number != 0x80 && number != 0x81 && number != 0x9B) {
      public = (map[0x04] as List<int>?) ?? const [];
    }
    var defaultValue = false;
    if (number == 0x80 || number == 0x81 || number == 0x9B) {
      final flag = requiredField(0x05, 1)[0];
      if (flag != 0 && flag != 1) {
        throw const FormatException('Unknown PIV default-credential flag');
      }
      defaultValue = flag == 1;
    }
    var retriesCount = 0, remainingCount = 0;
    if (number == 0x80 || number == 0x81) {
      retriesCount = requiredField(0x06, 2)[0];
      remainingCount = requiredField(0x06, 2)[1];
    }
    return SlotInfo(number, algo, pinPolicy, touchPolicy, origin, public,
        defaultValue, retriesCount, remainingCount, wireAlgorithm: algoId);
  }

  @override
  String toString() {
    return 'SlotInfo{number: $number, algorithm: $algorithm, pinPolicy: $pinPolicy, touchPolicy: $touchPolicy, origin: $origin, public: $public, defaultValue: $defaultValue, retries: $remainingCount/$retriesCount}';
  }
}
