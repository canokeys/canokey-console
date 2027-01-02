import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:canokey_console/controller/base/polling_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/tlv.dart';
import 'package:canokey_console/helper/utils/applet_switches.dart';
import 'package:canokey_console/helper/utils/logging.dart';
import 'package:canokey_console/helper/utils/piv_card.dart';
import 'package:canokey_console/helper/utils/piv_csr.dart';
import 'package:canokey_console/helper/utils/piv_metadata_directory.dart';
import 'package:canokey_console/helper/utils/piv_pin_retries.dart';
import 'package:canokey_console/helper/utils/piv_signature.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/helper/utils/protocol_operation.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:canokey_console/models/piv.dart';
import 'package:canokey_console/models/piv_macos_setup.dart';
import 'package:canokey_console/models/piv_self_sign_options.dart';
import 'package:canokey_console/models/piv_signing_result.dart';
import 'package:canokey_console/models/piv_slot_review.dart';
import 'package:canokey_console/src/rust/api/crypto.dart';
import 'package:canokey_console/src/rust/api/piv_crypto.dart';
import 'package:convert/convert.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show PlatformInt64Util;
import 'package:get/get.dart';
import 'package:logger/logger.dart';

enum PivManagementKeyChangeResult {
  failed,
  success,
  keyChangedProtectionIncomplete,
  outcomeUnknown,
  previousKeyStillActive,
  cardStateChanged,
  authenticationFailed,
}

/// In-memory continuation owned by this PIV page. Never persisted or logged.
class _PendingManagementKeyChange {
  _PendingManagementKeyChange({
    required this.serial,
    required this.wasPolled,
    required this.oldKey,
    required this.newKey,
    required this.storeOnDevice,
    required this.adminBefore,
    required this.adminAfter,
    required this.protectedBefore,
    required this.protectedAfter,
  });
  final String serial;
  final bool wasPolled;
  final Uint8List oldKey, newKey;
  final bool storeOnDevice;
  final Uint8List adminBefore, adminAfter;
  final Uint8List? protectedBefore, protectedAfter;
  bool keyConfirmed = false;
  PivManagementKeyChangeResult get incomplete => keyConfirmed
      ? PivManagementKeyChangeResult.keyChangedProtectionIncomplete
      : PivManagementKeyChangeResult.outcomeUnknown;
  void clear() {
    for (final bytes in [
      oldKey,
      newKey,
      adminBefore,
      adminAfter,
      protectedBefore,
      protectedAfter,
    ]) {
      bytes?.fillRange(0, bytes.length, 0);
    }
  }
}

class PivController extends PollingController {
  PivController({
    PivCardClient? client,
    Future<AppletSwitchStatus> Function()? readAppletStatus,
  }) : _client = client ?? PivCardClient(),
       _readAppletStatus = readAppletStatus ?? AppletSwitches.readStatus;

  final Future<AppletSwitchStatus> Function() _readAppletStatus;

  final PivCardClient _client;
  _PendingManagementKeyChange? _pendingManagementKeyChange;
  bool get hasPendingManagementKeyChange => _pendingManagementKeyChange != null;
  bool get pendingManagementKeyRequiresPin =>
      _pendingManagementKeyChange?.protectedAfter != null;
  String get pendingPreviousManagementKey => _pendingManagementKeyChange == null
      ? ''
      : hex.encode(_pendingManagementKeyChange!.oldKey);
  String get pendingManagementKey => _pendingManagementKeyChange == null
      ? ''
      : hex.encode(_pendingManagementKeyChange!.newKey);
  PivManagementKeyChangeResult? get pendingManagementKeyResult =>
      _pendingManagementKeyChange?.incomplete;

  void _clearPendingManagementKeyChange() {
    _pendingManagementKeyChange?.clear();
    _pendingManagementKeyChange = null;
  }

  @override
  void onClose() {
    _clearPendingManagementKeyChange();
    _client.cancelPendingOperations();
    super.onClose();
  }

  Map<int, SlotInfo> slots = {};
  final Set<int> certificateSlots = {};
  final Map<int, Uint8List> certificateBytes = {};
  final Map<int, X509CertData> certificates = {};
  FirmwareVersion firmwareVersion = const FirmwareVersion(0, 0, 0);
  FunctionSetVersion functionSetVersion = FunctionSetVersion.v1;
  bool supportsTouch = true;
  bool extendedRetiredSlots = false;
  SlotInfo? pinInfo;
  int? legacyPinRetriesRemaining;
  int? get pinRetriesRemaining =>
      pinInfo?.remainingCount ?? legacyPinRetriesRemaining;
  SlotInfo? pukInfo;
  SlotInfo? managementKeyInfo;
  bool pinOnlyMode = false;
  String? disabledMessage;
  PivAlgorithmExtensionConfig algorithmExtensionConfig =
      PivAlgorithmExtensionConfig.defaults;

  @override
  Logger get log => Logging.logger('PIV:Controller');

  bool get supportsCurrentDevelopmentFeatures =>
      functionSetVersion == FunctionSetVersion.v5;

  bool get supportsMetadata =>
      firmwareVersion.compareTo(const FirmwareVersion(2, 0, 0)) >= 0;

  bool get supportsPinOnlyMode => supportsCurrentDevelopmentFeatures;

  bool get supportsPinRetryConfig => supportsCurrentDevelopmentFeatures;

  bool get supportsMetadataDirectory =>
      functionSetVersion == FunctionSetVersion.v5;

  bool get _isFirmware40 =>
      firmwareVersion.major == 4 && firmwareVersion.minor == 0;

  // Core 4.0 applies the same algorithm map to every ordinary PIV slot.
  // The special F9 attestation key is outside the slot manager.
  bool canProvisionAgreementKey(String slotNumber) =>
      _isFirmware40 || slotNumber == '9D';

  List<AlgorithmType> standaloneAlgorithms(String slotNumber) {
    if (_isFirmware40) return provisioningAlgorithms;
    return [
      if (canProvisionAgreementKey(slotNumber)) AlgorithmType.x25519,
      AlgorithmType.mlkem768,
    ].where(supportsAlgorithm).toList();
  }

  List<AlgorithmType> get provisioningAlgorithms => const [
    AlgorithmType.eccp256,
    AlgorithmType.eccp384,
    AlgorithmType.eccp521,
    AlgorithmType.secp256k1,
    AlgorithmType.sm2,
    AlgorithmType.ed25519,
    AlgorithmType.ed448,
    AlgorithmType.x25519,
    AlgorithmType.x448,
    AlgorithmType.mldsa44,
    AlgorithmType.mldsa65,
    AlgorithmType.mldsa87,
    AlgorithmType.mlkem512,
    AlgorithmType.mlkem768,
    AlgorithmType.mlkem1024,
    AlgorithmType.rsa2048,
    AlgorithmType.rsa3072,
    AlgorithmType.rsa4096,
  ].where(supportsAlgorithm).toList();

  bool get supportsMlDsaCsr =>
      _isFirmware40 &&
      algorithmExtensionConfig.hasFullV4Map &&
      algorithmExtensionConfig.enabled;

  bool get canConfigureAlgorithmIds =>
      extendedRetiredSlots &&
      (!_isFirmware40 || algorithmExtensionConfig.hasFullV4Map);

  // Existing RSA-1024 keys can sign on older firmware even though the
  // provisioning UI does not offer new RSA-1024 keys.
  bool canUseStoredKey(AlgorithmType algorithm) =>
      algorithm == AlgorithmType.rsa1024
      ? !_isFirmware40
      : supportsAlgorithm(algorithm);

  bool supportsAlgorithm(AlgorithmType algorithm) {
    if (_isFirmware40 && !algorithmExtensionConfig.hasFullV4Map) {
      return const {
        AlgorithmType.eccp256,
        AlgorithmType.eccp384,
        AlgorithmType.rsa2048,
      }.contains(algorithm);
    }
    switch (algorithm) {
      case AlgorithmType.eccp256:
      case AlgorithmType.eccp384:
      case AlgorithmType.rsa2048:
        return true;
      case AlgorithmType.eccp521:
        return supportsCurrentDevelopmentFeatures &&
            algorithmExtensionConfig.enabled;
      case AlgorithmType.ed25519:
      case AlgorithmType.rsa3072:
      case AlgorithmType.rsa4096:
      case AlgorithmType.x25519:
      case AlgorithmType.secp256k1:
      case AlgorithmType.sm2:
        return supportsMetadata && algorithmExtensionConfig.enabled;
      case AlgorithmType.mldsa65:
      case AlgorithmType.mlkem768:
        return supportsCurrentDevelopmentFeatures &&
            algorithmExtensionConfig.enabled;
      case AlgorithmType.mldsa44:
      case AlgorithmType.mlkem512:
      case AlgorithmType.ed448:
      case AlgorithmType.x448:
      case AlgorithmType.mldsa87:
      case AlgorithmType.mlkem1024:
        return _isFirmware40 && algorithmExtensionConfig.enabled;
      case AlgorithmType.unknown:
      case AlgorithmType.pin:
      case AlgorithmType.tdes:
      case AlgorithmType.aes128:
      case AlgorithmType.aes192:
      case AlgorithmType.aes256:
      case AlgorithmType.rsa1024:
        return false;
    }
  }

  bool _hasLoadedData = false;
  String? _dataSerial;
  @override
  String? get sourceSerial => _dataSerial;
  bool dataRefreshFailed = false;

  // PIN and key operations without a slot review still belong to the page
  // that opened the form. Capture its identity before queuing a new session.
  Future<void> _processPageCard(
    Future<void> Function() action, {
    bool Function()? dialogSucceeded,
  }) {
    final expected = _dataSerial;
    return SmartCard.process((sn) async {
      if (expected != null && (sn != expected || _dataSerial != expected)) {
        throw CardChangedError();
      }
      await action();
    }, dialogSucceeded: dialogSucceeded);
  }

  /// A transport disconnect or incomplete read does not erase the last snapshot.
  bool get hasLoadedData => polled || _hasLoadedData;

  void markDataStale() {
    _hasLoadedData = hasLoadedData;
    dataRefreshFailed = true;
    polled = false;
    update();
  }

  @override
  Future<void> doRefreshData() async {
    log.t('Call PivController.doRefreshData');
    await SmartCard.process((String sn) async {
      final pending = _pendingManagementKeyChange;
      if (pending != null && sn != pending.serial) {
        // This page still owns an unfinished action on the original card.
        // Another scan must not replace its capabilities or cached slot data.
        Prompts.showPrompt(
          S.current.pivManagementKeyCardStateChanged,
          PromptType.warning,
        );
        return;
      }
      if (_dataSerial != null && _dataSerial != sn) {
        if (SmartCard.dialogInputActive) throw CardChangedError();
        _adoptData(
          PivController(client: _client, readAppletStatus: _readAppletStatus),
        );
        _hasLoadedData = false;
        polled = false;
        dataRefreshFailed = false;
        update();
      }
      _dataSerial = sn;
      // Read into a separate snapshot. A lost response must not publish half
      // of a new directory or erase certificates already shown on this page.
      final next = PivController(
        client: _client,
        readAppletStatus: _readAppletStatus,
      );
      try {
        await next._readDataInSession();
        _adoptData(next);
        polled = disabledMessage == null;
        _hasLoadedData = polled;
        dataRefreshFailed = false;
        update();
      } catch (_) {
        markDataStale();
        rethrow;
      }
    });
  }

  void _adoptData(PivController next) {
    supportsTouch = next.supportsTouch;
    firmwareVersion = next.firmwareVersion;
    functionSetVersion = next.functionSetVersion;
    extendedRetiredSlots = next.extendedRetiredSlots;
    algorithmExtensionConfig = next.algorithmExtensionConfig;
    disabledMessage = next.disabledMessage;
    pinInfo = next.pinInfo;
    legacyPinRetriesRemaining = next.legacyPinRetriesRemaining;
    pukInfo = next.pukInfo;
    managementKeyInfo = next.managementKeyInfo;
    pinOnlyMode = next.pinOnlyMode;
    slots = Map.of(next.slots);
    certificateSlots
      ..clear()
      ..addAll(next.certificateSlots);
    certificateBytes
      ..clear()
      ..addAll(next.certificateBytes);
    certificates
      ..clear()
      ..addAll(next.certificates);
  }

  Future<void> _readDataInSession() async {
    final switchStatus = await _readAppletStatus();
    supportsTouch = switchStatus.device?.touch ?? true;
    firmwareVersion = switchStatus.firmwareVersion;
    functionSetVersion = switchStatus.functionSetVersion;
    extendedRetiredSlots = supportsCurrentDevelopmentFeatures;
    if (!switchStatus.pivEnabled) {
      disabledMessage = AppletSwitches.disabledMessage('PIV');
      polled = false;
      slots.clear();
      certificateSlots.clear();
      certificateBytes.clear();
      certificates.clear();
      pinInfo = null;
      legacyPinRetriesRemaining = null;
      pukInfo = null;
      managementKeyInfo = null;
      return;
    }
    disabledMessage = null;

    await _client.prepare();
    final configurationAvailable = await _refreshCapabilities();
    slots.clear();
    certificateSlots.clear();
    certificateBytes.clear();
    certificates.clear();
    await _refreshCredentialsInSession();
    // 3.0.x gates INS EE behind management authentication. Only use the
    // default key when freshly read metadata explicitly confirms it is active.
    // 3.1+ (including PIN-protected management keys) reads INS EE publicly.
    if (!configurationAvailable &&
        firmwareVersion.compareTo(const FirmwareVersion(3, 0, 0)) >= 0 &&
        firmwareVersion.compareTo(const FirmwareVersion(3, 1, 0)) < 0 &&
        managementKeyInfo?.defaultValue == true &&
        await _authenticateManagementKey(
          '010203040506070801020304050607080102030405060708',
        )) {
      await _refreshCapabilities();
    }
    final directory = await _readMetadataDirectory();
    if (directory == null) {
      await _refreshSlotsLegacy();
    } else {
      _refreshSlotsFromDirectory(directory);
    }
  }

  /// Refresh credential state before the owning NFC session is finished.
  Future<void> _refreshCredentialsInSession() async {
    final nextPin = supportsMetadata ? await _client.readMetadata(0x80) : null;
    final nextRetries = supportsMetadata
        ? null
        : await _client.readRemainingPinRetries();
    final nextPuk = supportsMetadata ? await _client.readMetadata(0x81) : null;
    final nextManagementKey = supportsMetadata
        ? await _client.readMetadata(0x9B)
        : null;
    final nextPinOnly = supportsPinOnlyMode
        ? await _readPinOnlyModeInSession()
        : false;
    pinInfo = nextPin;
    legacyPinRetriesRemaining = nextRetries;
    pukInfo = nextPuk;
    managementKeyInfo = nextManagementKey;
    pinOnlyMode = nextPinOnly;
  }

  /// Called inside the mutation's explicit processSequence. Bypass the page's
  /// shared refresh future: it may be queued behind this sequence's lease.
  Future<void> refreshAfterMutation() async {
    try {
      await doRefreshData();
    } catch (error, stack) {
      log.w(
        'PIV operation succeeded, but refresh failed',
        error: error,
        stackTrace: stack,
      );
      markDataStale();
    }
  }

  Future<bool> _refreshCapabilities() async {
    // The client maps an unavailable instruction and the 3.0.x management-key
    // gate (6982, card state untouched) to null; every other failure remains
    // visible.
    final config = await _client.readAlgorithmExtensions();
    if (config != null) {
      algorithmExtensionConfig = config;
      return true;
    }
    final isLegacyV2 =
        firmwareVersion.compareTo(const FirmwareVersion(2, 0, 0)) >= 0 &&
        firmwareVersion.compareTo(const FirmwareVersion(3, 0, 0)) < 0;
    algorithmExtensionConfig = isLegacyV2
        ? PivAlgorithmExtensionConfig.legacyV2
        : PivAlgorithmExtensionConfig.defaults;
    return false;
  }

  Future<PivMetadataDirectory?> _readMetadataDirectory() async {
    if (!supportsMetadataDirectory) {
      return null;
    }
    try {
      return PivMetadataDirectory.parse(await _client.readMetadataDirectory());
    } on ProtocolException catch (error) {
      if (error.details.kind == 'NotFound' ||
          error.details.kind == 'UnsupportedFeature') {
        return null;
      }
      rethrow;
    } catch (error) {
      log.w('Failed to parse PIV metadata directory', error: error);
      return null;
    }
  }

  void _refreshSlotsFromDirectory(PivMetadataDirectory directory) {
    for (final entry in directory.entries) {
      if (entry.hasKey) {
        slots[entry.slot] = entry.toSlotInfo(_client.resolveKeyAlgorithm);
      }
      if (entry.hasCertificate) {
        certificateSlots.add(entry.slot);
      }
    }
  }

  bool hasCertificate(int slot) =>
      certificateSlots.contains(slot) || certificateBytes.containsKey(slot);

  Future<bool> loadSlotDetails(int slot) async {
    log.t('Call PivController.loadSlotDetails');
    final expectedSerial = _dataSerial;
    if (!slots.containsKey(slot) && !hasCertificate(slot)) return true;

    var available = false;
    await SmartCard.process((String sn) async {
      if (expectedSerial != null &&
          (sn != expectedSerial || _dataSerial != expectedSerial)) {
        if (_dataSerial == expectedSerial) markDataStale();
        Prompts.showPrompt(S.current.pivSlotCardChanged, PromptType.warning);
        return;
      }

      var loaded = slots[slot];
      final needsKeyMetadata = loaded != null && loaded.public.isEmpty;
      final needsCertificate =
          hasCertificate(slot) && !certificateBytes.containsKey(slot);
      if (needsKeyMetadata || needsCertificate) await _client.prepare();
      if (needsKeyMetadata) {
        loaded = await _readKeyMetadata(slot) ?? loaded;
      }
      if (needsCertificate) {
        await _readSlotCertificate(slot, loaded);
      }
      final metadata = loaded;
      if (metadata != null) {
        metadata.cert = certificates[slot];
        metadata.certBytes = certificateBytes[slot];
        slots[slot] = metadata;
      }
      available = true;
      update();
    });
    return available;
  }

  Future<void> _refreshSlotsLegacy() async {
    for (final slot in _keySlots) {
      SlotInfo? slotInfo;
      if (supportsMetadata) {
        slotInfo = await _readKeyMetadata(slot);
        if (slotInfo != null) {
          slots[slot] = slotInfo;
        }
      }
      if (_certDO.containsKey(slot)) {
        await _readSlotCertificate(slot, slotInfo);
      }
    }
  }

  Future<SlotInfo?> _readKeyMetadata(int slot) async {
    return _client.readMetadata(slot);
  }

  Future<void> _readSlotCertificate(int slot, SlotInfo? slotInfo) async {
    final certObject = _certDO[slot];
    if (certObject == null) {
      return;
    }
    Uint8List? bytes;
    try {
      bytes = await _client.readCertificate(certObject);
    } catch (error) {
      if (error is! FormatException &&
          !(error is ProtocolException && error.details.phase == 'Parsing')) {
        rethrow;
      }
      // An unreadable object still occupies the slot: replacement needs consent.
      certificateSlots.add(slot);
      log.w(
        'Unable to decode PIV certificate object in slot '
        '${slot.toRadixString(16)}',
        error: error,
      );
      return;
    }
    if (bytes == null) return;
    certificateSlots.add(slot);
    certificateBytes[slot] = bytes;
    slotInfo?.certBytes = bytes;
    try {
      final cert = parseX509CertFromDer(der: bytes);
      certificates[slot] = cert;
      slotInfo?.cert = cert;
    } on String catch (error) {
      // The Rust Result<X509CertData, String> bridge throws decoding errors.
      log.w(
        'Unable to parse PIV certificate in slot '
        '${slot.toRadixString(16)}',
        error: error,
      );
    }
  }

  PivPublicKey? publicKeyForSlot(SlotInfo slot) {
    if (slot.algorithm == AlgorithmType.unknown) return null;
    try {
      return PivSignatureTest.publicKeyFromSlot(slot);
    } catch (error) {
      log.w(
        'Unable to parse PIV public key in slot '
        '${slot.number.toRadixString(16)} (${slot.algorithm.name})',
        error: error,
      );
      return null;
    }
  }

  /// Export certificate public keys even when firmware cannot read key metadata.
  /// A certificate does not establish that the corresponding private key exists.
  Uint8List? publicKeyDerForSlot(int slot) {
    final metadata = slots[slot];
    if (metadata != null) {
      return publicKeyForSlot(metadata)?.encodedSubjectPublicKeyInfo;
    }
    final spki = certificates[slot]?.subjectPublicKeyInfo;
    return spki == null || spki.isEmpty ? null : spki;
  }

  Future<void> changePin(String oldPin, String newPin) {
    log.t('Call PivController.changePin');
    return _runPinChange(() => _client.changePin(oldPin, newPin));
  }

  Future<void> changePUK(String oldPin, String newPin) {
    log.t('Call PivController.changePUK');
    return _runPinChange(() => _client.changePuk(oldPin, newPin));
  }

  Future<void> unblockPin(String puk, String newPin) {
    log.t('Call PivController.unblockPin');
    return _runPinChange(() => _client.unblockPin(puk, newPin), refresh: true);
  }

  Future<void> _runPinChange(
    Future<bool> Function() operation, {
    bool refresh = false,
  }) async {
    await _processPageCard(() async {
      await _client.prepare();
      if (!await operation()) {
        Prompts.promptPinFailureResult(_client.lastStatusWord ?? '');
        return;
      }
      Navigator.pop(Get.context!);
      if (refresh) {
        try {
          await _refreshCredentialsInSession();
        } catch (error, stack) {
          log.w(
            'PIN unblocked, but credential refresh failed',
            error: error,
            stackTrace: stack,
          );
          markDataStale();
        }
        update();
      }
      Prompts.showPrompt(
        S.of(Get.context!).successfullyChanged,
        PromptType.success,
      );
    });
  }

  Future<PivManagementKeyChangeResult> changeManagementKey(
    String currentKey,
    String newKey, {
    String pin = '',
    bool usePinOnly = false,
    bool storeOnDevice = false,
    TouchPolicy? touchPolicy,
  }) async {
    // A pending action must be resolved using its original inputs. A second
    // submission cannot silently rotate to a different key or another card.
    if (hasPendingManagementKeyChange) {
      return continueManagementKeyChange(pin);
    }
    var result = PivManagementKeyChangeResult.failed;
    if ((usePinOnly || storeOnDevice) && !supportsPinOnlyMode) return result;
    if (!_validManagementKey(newKey)) return result;
    await SmartCard.process((String sn) async {
      // Another queued caller may have started before this action created its
      // pending record. It must not replace that record or issue another SET.
      if (hasPendingManagementKeyChange) {
        result = _pendingManagementKeyChange!.incomplete;
        return;
      }
      if (_dataSerial != null && _dataSerial != sn) {
        result = PivManagementKeyChangeResult.cardStateChanged;
        return;
      }
      try {
        await _client.prepare();
        final admin = Uint8List.fromList(
          await _getDataObject(_pivmanDataObject) ?? [],
        );
        final adminFields = _pivmanFields(admin, _pivmanDataTag);
        final flags = _pivmanFlags(admin);
        final hadProtectedKey = flags & _pivmanManagementKeyProtectedFlag != 0;
        final needsProtected = storeOnDevice || hadProtectedKey || usePinOnly;
        if (needsProtected && !await _verifyPinInSession(pin)) return;
        Uint8List? protected;
        Map<int, List<int>>? protectedFields;
        if (needsProtected) {
          protected = Uint8List.fromList(
            await _getDataObject(_pivmanProtectedDataObject) ?? [],
          );
          protectedFields = _pivmanFields(protected, _pivmanProtectedDataTag);
        }
        final oldKey = usePinOnly
            ? hex.encode(protectedFields?[_pivmanProtectedKeyTag] ?? [])
            : currentKey;
        if (!await _authenticateManagementKey(oldKey)) return;
        if (needsProtected && !await _verifyPinInSession(pin)) return;
        var nextFlags = storeOnDevice
            ? flags | _pivmanManagementKeyProtectedFlag
            : flags & ~_pivmanManagementKeyProtectedFlag;
        // Keep CanoKey's existing PUK-blocking policy when enabling protected
        // mode, but do not repeat it when rotating an already protected key.
        if (storeOnDevice && flags & _pivmanPukBlockedFlag == 0) {
          if (!await _client.blockPuk()) return;
          nextFlags |= _pivmanPukBlockedFlag;
        }
        if (nextFlags == 0) {
          adminFields.remove(_pivmanFlagsTag);
        } else {
          adminFields[_pivmanFlagsTag] = [nextFlags];
        }
        adminFields.remove(_pivmanSaltTag);
        if (protectedFields != null) {
          if (storeOnDevice) {
            protectedFields[_pivmanProtectedKeyTag] = hex.decode(newKey);
          } else {
            protectedFields.remove(_pivmanProtectedKeyTag);
          }
        }
        final pending = _PendingManagementKeyChange(
          serial: sn,
          wasPolled: polled,
          oldKey: Uint8List.fromList(hex.decode(oldKey)),
          newKey: Uint8List.fromList(hex.decode(newKey)),
          storeOnDevice: storeOnDevice,
          adminBefore: admin,
          adminAfter: _encodePivmanFields(adminFields, _pivmanDataTag),
          protectedBefore: protected,
          protectedAfter: protectedFields == null
              ? null
              : _encodePivmanFields(protectedFields, _pivmanProtectedDataTag),
        );
        _pendingManagementKeyChange = pending;
        // ykman order: preflight both objects, SET KEY, changed ADMIN DATA,
        // PRINTED. SET KEY retains authorization; no new-key authentication,
        // SELECT or object read is inserted between these writes.
        if (!await _setManagementKeyInSession(
          newKey,
          touchPolicy: touchPolicy ?? managementKeyTouchPolicy,
        )) {
          _clearPendingManagementKeyChange();
          return;
        }
        pending.keyConfirmed = true;
        result = pending.incomplete;
        if (!await _completeManagementKeyObjects(pending)) return;
        result = PivManagementKeyChangeResult.success;
        await _finishManagementKeyChange(pending);
      } catch (error, stack) {
        result = _pendingManagementKeyChange?.incomplete ?? result;
        log.w(
          'Management key change stopped: $result',
          error: error,
          stackTrace: stack,
        );
      }
    });
    if (hasPendingManagementKeyChange) markDataStale();
    update();
    return result;
  }

  /// One explicit continuation scan. Prove the replacement is active before
  /// completing only missing object writes. Never replay SET KEY here.
  Future<PivManagementKeyChangeResult> continueManagementKeyChange(
    String pin,
  ) async {
    final pending = _pendingManagementKeyChange;
    if (pending == null) return PivManagementKeyChangeResult.failed;
    var result = pending.incomplete;
    await SmartCard.process((sn) async {
      if (sn != pending.serial) {
        result = PivManagementKeyChangeResult.cardStateChanged;
        return;
      }
      try {
        await _client.prepare();
        if (!await _authenticateManagementKey(hex.encode(pending.newKey))) {
          if (!pending.keyConfirmed) {
            // Only an explicit card rejection permits testing the previous key;
            // a transport failure terminates this scan without another attempt.
            await _client.prepareIfStale();
            if (await _authenticateManagementKey(hex.encode(pending.oldKey))) {
              result = PivManagementKeyChangeResult.previousKeyStillActive;
              _clearPendingManagementKeyChange();
              return;
            }
          }
          result = PivManagementKeyChangeResult.authenticationFailed;
          return;
        }
        // Identical old/new key bytes cannot prove a lost touch-policy update.
        // Leave all objects alone and require a fresh explicit submission.
        if (!pending.keyConfirmed &&
            listEquals(pending.oldKey, pending.newKey)) {
          result = PivManagementKeyChangeResult.previousKeyStillActive;
          _clearPendingManagementKeyChange();
          return;
        }
        pending.keyConfirmed = true;
        result = pending.incomplete;
        if (pending.protectedAfter != null && !await _verifyPinInSession(pin)) {
          return;
        }
        final adminNow = await _getDataObject(_pivmanDataObject) ?? [];
        final protectedNow = pending.protectedAfter == null
            ? null
            : await _getDataObject(_pivmanProtectedDataObject) ?? <int>[];
        if ((!listEquals(adminNow, pending.adminBefore) &&
                !listEquals(adminNow, pending.adminAfter)) ||
            (protectedNow != null &&
                !listEquals(protectedNow, pending.protectedBefore) &&
                !listEquals(protectedNow, pending.protectedAfter))) {
          result = PivManagementKeyChangeResult.cardStateChanged;
          return;
        }
        if (!await _completeManagementKeyObjects(
          pending,
          adminNow: adminNow,
          protectedNow: protectedNow,
        )) {
          return;
        }
        result = PivManagementKeyChangeResult.success;
        await _finishManagementKeyChange(pending);
      } catch (error, stack) {
        result = pending.incomplete;
        log.w(
          'Management key continuation stopped: $result',
          error: error,
          stackTrace: stack,
        );
      }
    });
    update();
    return result;
  }

  Future<bool> _completeManagementKeyObjects(
    _PendingManagementKeyChange pending, {
    List<int>? adminNow,
    List<int>? protectedNow,
  }) async {
    if (!listEquals(adminNow ?? pending.adminBefore, pending.adminAfter) &&
        !await _putDataObject(_pivmanDataObject, pending.adminAfter)) {
      return false;
    }
    if (pending.protectedAfter != null &&
        !listEquals(
          protectedNow ?? pending.protectedBefore,
          pending.protectedAfter,
        ) &&
        !await _putDataObject(
          _pivmanProtectedDataObject,
          pending.protectedAfter!,
        )) {
      return false;
    }
    return true;
  }

  Future<void> _finishManagementKeyChange(
    _PendingManagementKeyChange pending,
  ) async {
    pinOnlyMode = pending.storeOnDevice;
    final wasPolled = pending.wasPolled;
    _clearPendingManagementKeyChange();
    try {
      await _refreshCredentialsInSession();
      polled = wasPolled;
      if (wasPolled) dataRefreshFailed = false;
    } catch (error, stack) {
      log.w(
        'Management key saved, but credential refresh failed',
        error: error,
        stackTrace: stack,
      );
      markDataStale();
    }
  }

  bool _validManagementKey(String key) =>
      key.length == 48 && RegExp(r'^[0-9a-fA-F]+$').hasMatch(key);

  Map<int, List<int>> _pivmanFields(List<int> data, int outerTag) {
    if (data.isEmpty) return {};
    final outer = TLV.parse(data);
    if (outer.length != 1 || outer[outerTag] is! List<int>) {
      throw const FormatException('Malformed PIV management data');
    }
    return Map<int, List<int>>.from(TLV.parse(outer[outerTag]));
  }

  Uint8List _encodePivmanFields(Map<int, List<int>> fields, int outerTag) =>
      fields.isEmpty
      ? Uint8List(0)
      : Uint8List.fromList(
          hex.decode(
            _tlv(
              outerTag,
              fields.entries
                  .expand((entry) => hex.decode(_tlv(entry.key, entry.value)))
                  .toList(),
            ),
          ),
        );

  PivSlotReview reviewSlot(String slot) {
    final id = int.parse(slot, radix: 16);
    return PivSlotReview(
      slot: slot,
      serial: _dataSerial,
      stale: dataRefreshFailed || !polled,
      metadataSupported: supportsMetadata,
      key: slots[id],
      hasCertificate: hasCertificate(id),
      certificate: certificateBytes[id],
      subject: certificates[id]?.subject,
      issuer: certificates[id]?.issuer,
      validTo: certificates[id]?.notAfter,
    );
  }

  // The UI may be displaying a cached NFC snapshot. Check identity and both
  // objects on the same lease as the write, before presenting credentials.
  Future<bool> _checkReview(
    String sn,
    String slot,
    PivSlotReview? review, {
    bool prepared = false,
  }) async {
    review?.stage = PivWriteStage.changed;
    if (review != null && (sn.isEmpty || review.slot != slot)) return false;
    if ((_dataSerial != null && _dataSerial != sn) ||
        (review != null && (review.serial != sn || _dataSerial != sn))) {
      if (review == null) throw CardChangedError();
      review.stage = PivWriteStage.cardChanged;
      return false;
    }
    if (!prepared) await _client.prepare();
    if (review == null) return true;
    final key = review.metadataSupported
        ? await _readKeyMetadata(review.id)
        : null;
    final cert = await _client.readCertificate(_certDO[review.id]!);
    if (!review.matches(key, cert)) return false;
    review.stage = PivWriteStage.beforeWrite;
    return true;
  }

  Future<bool> reconcileSlot(PivSlotReview review) async {
    var checked = false;
    await SmartCard.processSequence(() async {
      await SmartCard.process((sn) async {
        if (sn.isEmpty || sn != review.serial) return;
        await doRefreshData();
        if (!polled || dataRefreshFailed || _dataSerial != sn) return;
        checked = await loadSlotDetails(review.id);
      });
    });
    return checked;
  }

  Future<PivPublicKey?> _signingKey(
    String slot,
    AlgorithmType algorithm,
    PinPolicy pinPolicy,
    TouchPolicy touchPolicy,
    bool reuse,
    PivSlotReview? review,
  ) async {
    final id = int.parse(slot, radix: 16);
    if (reuse) {
      final existing = await _readKeyMetadata(id);
      if (existing == null ||
          existing.algorithm != algorithm ||
          existing.public.isEmpty ||
          (review != null && !listEquals(existing.public, review.public))) {
        return null;
      }
      return PivPublicKey.fromSlotMetadata(algorithm, existing.public);
    }
    review?.stage = PivWriteStage.keyPending;
    final spki = await _client.generateKey(
      slot: id,
      algorithm: algorithm.value,
      pinPolicy: pinPolicy.value,
      touchPolicy: touchPolicy.value,
    );
    review?.stage = PivWriteStage.keyWritten;
    return PivPublicKey.fromSubjectPublicKeyInfo(algorithm, spki);
  }

  Future<String?> generateCsr(
    String slot,
    AlgorithmType algorithm,
    PinPolicy pinPolicy,
    TouchPolicy touchPolicy,
    String pin,
    String managementKey,
    Map<String, String> subject,
    List<String> subjectAlternativeNames,
    bool usePinOnly, {
    bool reuseExistingKey = false,
    PivSlotReview? review,
  }) async {
    log.t('Call PivController.generateCsr');
    final c = Completer<String?>();
    await SmartCard.process((String sn) async {
      if (!await _checkReview(sn, slot, review)) return;
      if (!await _verifyPinInSession(pin)) {
        c.complete(null);
        return;
      }
      if (!reuseExistingKey &&
          !await _authenticateManagementKeyOrPinOnly(
            pin,
            managementKey,
            usePinOnly,
          )) {
        c.complete(null);
        return;
      }
      final PivPublicKey? publicKey;
      try {
        publicKey = await _signingKey(
          slot,
          algorithm,
          pinPolicy,
          touchPolicy,
          reuseExistingKey,
          review,
        );
      } on ProtocolException {
        return;
      }
      if (publicKey == null) return;
      final certificationRequestInfo =
          PivCsrBuilder.buildCertificationRequestInfo(
            subject: subject,
            publicKey: publicKey,
            subjectAlternativeNames: subjectAlternativeNames,
          );

      final signature = await _signInSession(
        slot,
        algorithm,
        certificationRequestInfo,
        publicKey,
      );
      if (signature == null) {
        c.complete(null);
        return;
      }
      c.complete(
        PivCsrBuilder.buildPem(
          certificationRequestInfo: certificationRequestInfo,
          algorithm: algorithm,
          signature: signature,
        ),
      );
    });
    if (!c.isCompleted) c.complete(null);
    return c.future;
  }

  Future<PivMacOsSetupSlot> _readMacOsSetupSlotInSession(
    String slotNumber,
  ) async {
    final id = int.parse(slotNumber, radix: 16);
    final key = await _readKeyMetadata(id);
    if (key == null && _client.lastStatusWord?.toUpperCase() != '6A88') {
      throw StateError('Unable to inspect PIV key metadata');
    }
    final cert = await _client.readCertificate(_certDO[id]!);
    if (cert == null &&
        !{'6A82', '6A88'}.contains(_client.lastStatusWord?.toUpperCase())) {
      throw StateError('Unable to inspect PIV certificate');
    }
    final supported =
        key != null &&
        key.public.isNotEmpty &&
        (key.algorithm == AlgorithmType.eccp256 ||
            key.algorithm == AlgorithmType.rsa2048);
    final compatible =
        supported &&
        cert != null &&
        pivCertificateSupportsMacos(
          der: cert,
          expectedPublicKey: PivPublicKey.fromSlotMetadata(
            key.algorithm,
            key.public,
          ).encodedSubjectPublicKeyInfo,
          slot: id,
          nowUnix: PlatformInt64Util.from(
            DateTime.now().millisecondsSinceEpoch ~/ 1000,
          ),
        );
    return PivMacOsSetupSlot(
      slotNumber: slotNumber,
      key: key,
      certificate: cert,
      compatible: compatible,
    );
  }

  Future<PivMacOsSetupPlan?> inspectMacOsSetup() async {
    if (!supportsMetadata) return null;
    PivMacOsSetupPlan? plan;
    await _processPageCard(() async {
      await _client.prepare();
      final serial = await _client.readSerial();
      final entries = <PivMacOsSetupSlot>[];
      for (final slot in ['9A', '9D']) {
        entries.add(await _readMacOsSetupSlotInSession(slot));
      }
      plan = PivMacOsSetupPlan(serial: serial, slots: entries);
      for (final entry in entries) {
        final id = int.parse(entry.slotNumber, radix: 16);
        if (entry.key == null) {
          slots.remove(id);
        } else {
          slots[id] = entry.key!;
        }
        certificates.remove(id);
        certificateBytes.remove(id);
        certificateSlots.remove(id);
        if (entry.certificate != null) {
          certificateSlots.add(id);
          certificateBytes[id] = entry.certificate!;
          try {
            certificates[id] = parseX509CertFromDer(der: entry.certificate!);
          } catch (_) {
            /* Invalid certificates remain visible for replacement. */
          }
        }
      }
      update();
    });
    return plan;
  }

  /// Configure both roles, checking the reviewed card state again before writes.
  /// A failed second slot leaves the first intact; a fresh inspection can resume.
  Future<bool> configureMacOsLogin({
    required PivMacOsSetupPlan plan,
    required String pin,
    required String managementKey,
    required bool usePinOnly,
    required bool allowReplacement,
    required void Function(String slot, bool done) onProgress,
  }) async {
    if (plan.slots.length != 2 ||
        plan.slots[0].slotNumber != '9A' ||
        plan.slots[1].slotNumber != '9D') {
      return false;
    }
    if (plan.needsReplacementConsent && !allowReplacement) return false;
    return await SmartCard.processSequence(() async {
          final actual = await inspectMacOsSetup();
          if (actual == null || !plan.sameContents(actual)) return false;
          for (final slot in actual.slots) {
            if (slot.compatible) {
              onProgress(slot.slotNumber, true);
              continue;
            }
            onProgress(slot.slotNumber, false);
            final options = PivSelfSignOptions(
              slotNumber: slot.slotNumber,
              pinPolicy: PinPolicy.once,
            );
            if (slot.canReuseKey) options.algorithm = slot.key!.algorithm;
            options.applyMacOsLogin();
            final cert = await generateSelfSignedCertificate(
              slot.slotNumber,
              options.algorithm,
              slot.canReuseKey ? slot.key!.pinPolicy : options.pinPolicy,
              slot.canReuseKey ? slot.key!.touchPolicy : TouchPolicy.never,
              pin,
              managementKey,
              {'CN': 'CanoKey Mac ${slot.slotNumber}'},
              const [],
              365,
              usePinOnly,
              keyUsage: options.keyUsage,
              keyUsageCritical: options.keyUsageCritical,
              extendedKeyUsage: options.extendedKeyUsage.toList(),
              includeBasicConstraints: true,
              reuseExistingKey: slot.canReuseKey,
              expectedState: slot,
              expectedSerial: plan.serial,
            );
            if (cert == null) return false;
            onProgress(slot.slotNumber, true);
          }
          final verified = await inspectMacOsSetup();
          return verified != null &&
              verified.serial == plan.serial &&
              verified.complete;
        }) ??
        false;
  }

  Future<Uint8List?> generateSelfSignedCertificate(
    String slot,
    AlgorithmType algorithm,
    PinPolicy pinPolicy,
    TouchPolicy touchPolicy,
    String pin,
    String managementKey,
    Map<String, String> subject,
    List<String> subjectAlternativeNames,
    int validityDays,
    bool usePinOnly, {
    int keyUsage = 0,
    bool keyUsageCritical = true,
    List<String> extendedKeyUsage = const [],
    bool includeBasicConstraints = false,
    bool reuseExistingKey = false,
    PivSlotReview? review,
    PivMacOsSetupSlot? expectedState,
    String? expectedSerial,
  }) async {
    log.t('Call PivController.generateSelfSignedCertificate');
    final c = Completer<Uint8List?>();
    await SmartCard.process((String sn) async {
      if (!await _checkReview(sn, slot, review)) return;
      if (expectedSerial != null &&
          expectedSerial != await _client.readSerial()) {
        return;
      }
      if (expectedState != null) {
        final actual = await _readMacOsSetupSlotInSession(slot);
        if (!expectedState.sameContents(actual)) return;
      }
      if (!await _verifyPinInSession(pin)) {
        c.complete(null);
        return;
      }
      if (!(reuseExistingKey && algorithm == AlgorithmType.mldsa87) &&
          !await _authenticateManagementKeyOrPinOnly(
            pin,
            managementKey,
            usePinOnly,
          )) {
        c.complete(null);
        return;
      }
      final PivPublicKey? publicKey;
      try {
        publicKey = await _signingKey(
          slot,
          algorithm,
          pinPolicy,
          touchPolicy,
          reuseExistingKey,
          review,
        );
      } on ProtocolException {
        return;
      }
      if (publicKey == null) return;
      final now = DateTime.now().toUtc();
      final tbsCertificate = PivCertificateBuilder.buildTbsCertificate(
        subject: subject,
        publicKey: publicKey,
        serialNumber: _randomSerialNumber(),
        notBefore: now.subtract(Duration(minutes: 5)),
        notAfter: now.add(Duration(days: validityDays)),
        subjectAlternativeNames: subjectAlternativeNames,
        keyUsage: keyUsage,
        keyUsageCritical: keyUsageCritical,
        extendedKeyUsage: extendedKeyUsage,
        includeBasicConstraints: includeBasicConstraints,
      );
      final signature = await _signInSession(
        slot,
        algorithm,
        tbsCertificate,
        publicKey,
      );
      if (signature == null) {
        c.complete(null);
        return;
      }
      final cert = PivCertificateBuilder.buildCertificate(
        tbsCertificate: tbsCertificate,
        algorithm: algorithm,
        signature: signature,
      );
      if (algorithm != AlgorithmType.mldsa87) {
        if (!certificateFits(cert)) return;
        review?.stage = reuseExistingKey
            ? PivWriteStage.certificatePending
            : PivWriteStage.keyWrittenCertificatePending;
        if (!await _importCertInSession(slot, cert)) return;
      }
      c.complete(cert);
    });
    if (!c.isCompleted) c.complete(null);
    return c.future;
  }

  Future<bool> generateKey(
    String slot,
    AlgorithmType algorithm,
    PinPolicy pinPolicy,
    TouchPolicy touchPolicy,
    String pin,
    String managementKey,
    bool usePinOnly, {
    PivSlotReview? review,
  }) async {
    log.t('Call PivController.generateKey');
    final c = Completer<bool>();
    await SmartCard.process((String sn) async {
      if (!await _checkReview(sn, slot, review)) return;
      if (usePinOnly && !await _verifyPinInSession(pin)) {
        c.complete(false);
        return;
      }
      if (!await _authenticateManagementKeyOrPinOnly(
        pin,
        managementKey,
        usePinOnly,
      )) {
        c.complete(false);
        return;
      }
      review?.stage = PivWriteStage.keyPending;
      final publicKey = await _client.generateKey(
        slot: int.parse(slot, radix: 16),
        algorithm: algorithm.value,
        pinPolicy: pinPolicy.value,
        touchPolicy: touchPolicy.value,
      );
      c.complete(publicKey.isNotEmpty);
    });
    if (!c.isCompleted) c.complete(false);
    return c.future;
  }

  Future<PivPinRetryResetResult> setPinRetries(
    String pin,
    String managementKey,
    int pinRetries,
    int pukRetries,
    bool usePinOnly,
  ) async {
    log.t('Call PivController.setPinRetries');
    if (!supportsPinRetryConfig || pinOnlyMode || usePinOnly) {
      return PivPinRetryResetResult.failed;
    }
    final c = Completer<PivPinRetryResetResult>();
    await _processPageCard(() async {
      await _client.prepare();
      // Read the card as well: the UI state may be stale or the card changed.
      if (await _readPinOnlyModeInSession()) {
        c.complete(PivPinRetryResetResult.failed);
        return;
      }
      if (!await _verifyPinInSession(pin)) {
        c.complete(PivPinRetryResetResult.failed);
        return;
      }
      if (!await _authenticateManagementKeyOrPinOnly(
        pin,
        managementKey,
        usePinOnly,
      )) {
        c.complete(PivPinRetryResetResult.failed);
        return;
      }
      c.complete(
        await resetPivPinRetries(
          reset: () async {
            try {
              await _client.resetPinPukRetries(pinRetries, pukRetries);
              return true;
            } catch (_) {
              return false;
            }
          },
          authenticateManagementKey: () =>
              _authenticateManagementKey(managementKey),
          updateMetadata: () async {
            try {
              final adminData = await _getDataObject(_pivmanDataObject);
              if (adminData == null) return false;
              final flags = _pivmanFlags(adminData);
              if (flags & _pivmanPukBlockedFlag == 0) return true;
              return await _putDataObject(
                _pivmanDataObject,
                _buildPivmanData(adminData, flags & ~_pivmanPukBlockedFlag),
              );
            } catch (_) {
              return false;
            }
          },
        ),
      );
    });
    if (!c.isCompleted) c.complete(PivPinRetryResetResult.failed);
    return c.future;
  }

  Future<bool> enablePinOnlyMode(
    String pin,
    String currentManagementKey,
  ) async {
    log.t('Call PivController.enablePinOnlyMode');
    if (!supportsPinOnlyMode) {
      return false;
    }
    final c = Completer<bool>();
    await _processPageCard(() async {
      await _client.prepare();
      if (!await _verifyPinInSession(pin)) {
        c.complete(false);
        return;
      }
      if (!await _authenticateManagementKey(currentManagementKey)) {
        c.complete(false);
        return;
      }
      if (!await _client.blockPuk()) {
        c.complete(false);
        return;
      }
      final random = Random.secure();
      final newKey = hex.encode(
        List<int>.generate(24, (_) => random.nextInt(256)),
      );
      if (!await _setManagementKeyInSession(
        newKey,
        touchPolicy: managementKeyTouchPolicy,
      )) {
        c.complete(false);
        return;
      }
      if (!await _authenticateManagementKey(newKey)) {
        c.complete(false);
        return;
      }
      if (!await _writePinOnlyObjects(newKey, enabled: true)) {
        // Roll back the random management key; otherwise the card keeps an
        // unknown key with pin-only mode off and is locked out until reset. A
        // failed write discards the prepared profile, so re-establish the
        // profile and the management-key authorization before restoring the key.
        await _client.prepareIfStale();
        await _authenticateManagementKey(newKey);
        await _setManagementKeyInSession(
          currentManagementKey,
          touchPolicy: managementKeyTouchPolicy,
        );
        c.complete(false);
        return;
      }
      c.complete(true);
    });
    if (!c.isCompleted) c.complete(false);
    return c.future;
  }

  Future<bool> disablePinOnlyMode(
    String pin,
    String currentManagementKey,
    String newManagementKey,
    bool usePinOnly,
  ) async {
    log.t('Call PivController.disablePinOnlyMode');
    if (!supportsPinOnlyMode) {
      return false;
    }
    final c = Completer<bool>();
    await _processPageCard(() async {
      await _client.prepare();
      if (usePinOnly && !await _verifyPinInSession(pin)) {
        c.complete(false);
        return;
      }
      if (!await _authenticateManagementKeyOrPinOnly(
        pin,
        currentManagementKey,
        usePinOnly,
      )) {
        c.complete(false);
        return;
      }
      if (!await _setManagementKeyInSession(
        newManagementKey,
        touchPolicy: managementKeyTouchPolicy,
      )) {
        c.complete(false);
        return;
      }
      if (!await _authenticateManagementKey(newManagementKey)) {
        c.complete(false);
        return;
      }
      c.complete(await _writePinOnlyObjects(newManagementKey, enabled: false));
    });
    if (!c.isCompleted) c.complete(false);
    return c.future;
  }

  Future<Uint8List?> deriveSecret(
    String slot,
    String pin,
    Uint8List peerPublicKey,
    AlgorithmType algorithm,
  ) async {
    log.t('Call PivController.deriveSecret');
    if (algorithm.peerLength != peerPublicKey.length ||
        !supportsAlgorithm(algorithm)) {
      return null;
    }
    final c = Completer<Uint8List?>();
    await _processPageCard(() async {
      await _client.prepare();
      if (!await _verifyPinInSession(pin)) {
        c.complete(null);
        return;
      }
      try {
        c.complete(
          await _client.derive(
            int.parse(slot, radix: 16),
            algorithmExtensionConfig.idFor(algorithm),
            peerPublicKey,
          ),
        );
      } on ProtocolException {
        c.complete(null);
      }
    });
    if (!c.isCompleted) c.complete(null);
    return c.future;
  }

  Future<Uint8List?> decapsulate(
    String slot,
    String pin,
    Uint8List ciphertext,
    AlgorithmType algorithm,
  ) async {
    log.t('Call PivController.decapsulate');
    if (algorithm.ciphertextLength != ciphertext.length ||
        !supportsAlgorithm(algorithm)) {
      return null;
    }
    final c = Completer<Uint8List?>();
    try {
      await _processPageCard(() async {
        await _client.prepare();
        if (!await _verifyPinInSession(pin)) {
          c.complete(null);
          return;
        }
        try {
          c.complete(
            await _client.decapsulate(
              int.parse(slot, radix: 16),
              ciphertext,
              algorithm: algorithm,
            ),
          );
        } on ProtocolException {
          c.complete(null);
        }
      });
    } on CardChangedError {
      rethrow;
    } catch (_) {
      if (!c.isCompleted) {
        c.complete(null);
      }
    }
    if (!c.isCompleted) {
      c.complete(null);
    }
    return c.future;
  }

  /// A null result means polling stopped before a card operation began.
  Future<PivSigningResult?> signData(
    String slot,
    SlotInfo slotInfo,
    String pin,
    Uint8List data,
  ) async {
    log.t('Call PivController.signData');
    if (!canUseStoredKey(slotInfo.algorithm)) {
      return PivSigningError.unsupported;
    }
    final publicKey = publicKeyForSlot(slotInfo);
    if (publicKey == null) return PivSigningError.noPublicKey;

    PivSigningResult? result;
    try {
      await _processPageCard(() async {
        try {
          await _client.prepare();
          result = await _signDataInSession(
            slot,
            slotInfo.algorithm,
            pin,
            data,
            publicKey,
          );
        } on ProtocolException {
          result = PivSigningError.readFailed;
        } on CardChangedError {
          rethrow;
        } on UserCanceledError {
          rethrow;
        } catch (error) {
          // Never forward raw bridge errors or input data to the UI or log.
          result = _signingFailure(error);
        }
      }, dialogSucceeded: () => result is PivSigned);
    } on CardChangedError {
      rethrow;
    } on UserCanceledError {
      rethrow;
    } catch (error) {
      // Cleanup failures must not replace a known result from the card.
      result ??= _signingFailure(error);
    }
    return result;
  }

  PivSigningError _signingFailure(Object error) => switch (error) {
    PlatformException() || TimeoutException() => PivSigningError.connection,
    _ => PivSigningError.unknown,
  };

  Future<PivSigningResult> _signDataInSession(
    String slot,
    AlgorithmType algorithm,
    String pin,
    Uint8List data,
    PivPublicKey publicKey,
  ) async {
    // Let the signing dialog report the result once, after NFC cleanup.
    try {
      if (!await _client.verifyPin(pin)) {
        return PivPinRejected.fromStatus(
          int.tryParse(_client.lastStatusWord ?? '', radix: 16),
        );
      }
    } on ArgumentError {
      return PivSigningError.pinFormat;
    } on ProtocolException catch (error) {
      final details = error.details;
      if (details.kind == 'InvalidPin' ||
          details.kind == 'InvalidArgument' ||
          details.statusWord == 0x6700) {
        return PivSigningError.pinFormat;
      }
      return PivSigningError.pinVerification;
    }

    try {
      return PivSigned(
        await _requestSignature(slot, algorithm, data, publicKey),
      );
    } on ProtocolException catch (error) {
      return PivSigningError.fromSigningCommand(error.details);
    } on ArgumentError {
      return PivSigningError.invalidInput;
    } on String {
      return PivSigningError.invalidInput;
    }
  }

  Future<bool> verifySignature(
    SlotInfo slotInfo,
    Uint8List data,
    Uint8List signature,
  ) async {
    log.t('Call PivController.verifySignature');
    final publicKey = publicKeyForSlot(slotInfo);
    if (publicKey == null) {
      return false;
    }
    try {
      return await PivSignatureTest.verify(
        publicKey: publicKey,
        data: data,
        signature: signature,
      );
    } catch (_) {
      return false;
    }
  }

  Future<bool> changeAlgorithmExtensionConfigAuthenticated({
    required PivAlgorithmExtensionConfig config,
    required String pin,
    required String managementKey,
    required bool usePinOnly,
  }) async {
    log.t('Call PivController.changeAlgorithmExtensionConfigAuthenticated');
    final c = Completer<bool>();
    await _processPageCard(() async {
      await _client.prepare();
      if (usePinOnly && !await _verifyPinInSession(pin)) {
        c.complete(false);
        return;
      }
      if (!await _authenticateManagementKeyOrPinOnly(
        pin,
        managementKey,
        usePinOnly,
      )) {
        c.complete(false);
        return;
      }
      try {
        await _client.setAlgorithmConfig(Uint8List.fromList(config.encode()));
      } on ProtocolException {
        c.complete(false);
        return;
      }
      algorithmExtensionConfig = config;
      c.complete(true);
    });
    if (!c.isCompleted) c.complete(false);
    return c.future;
  }

  Future<bool> importAuthenticated({
    required String slot,
    required String pin,
    required String managementKey,
    required bool usePinOnly,
    PivPrivateKeyData? privateKey,
    (AlgorithmType, Uint8List)? pqSeed,
    Uint8List? cert,
    required PinPolicy pinPolicy,
    required TouchPolicy touchPolicy,
    PivSlotReview? review,
  }) async {
    log.t('Call PivController.importAuthenticated');
    if (cert != null && !certificateFits(cert)) return false;
    if (pqSeed != null &&
        (privateKey != null ||
            cert != null ||
            !supportsAlgorithm(pqSeed.$1) ||
            pqSeed.$1.seedLength != pqSeed.$2.length)) {
      return false;
    }
    final c = Completer<bool>();
    await SmartCard.process((String sn) async {
      if (!await _checkReview(sn, slot, review)) return;
      if (usePinOnly && !await _verifyPinInSession(pin)) {
        c.complete(false);
        return;
      }
      if (!await _authenticateManagementKeyOrPinOnly(
        pin,
        managementKey,
        usePinOnly,
      )) {
        c.complete(false);
        return;
      }
      final importsKey = privateKey != null || pqSeed != null;
      if (importsKey) review?.stage = PivWriteStage.keyPending;
      if (privateKey != null &&
          !await _importPrivateKeyInSession(
            slot,
            privateKey,
            pinPolicy,
            touchPolicy,
          )) {
        c.complete(false);
        return;
      }
      if (pqSeed != null &&
          !await _importPostQuantumSeedInSession(
            slot,
            pqSeed.$1,
            pqSeed.$2,
            pinPolicy,
            touchPolicy,
          )) {
        c.complete(false);
        return;
      }
      if (cert != null) {
        review?.stage = importsKey
            ? PivWriteStage.keyWrittenCertificatePending
            : PivWriteStage.certificatePending;
      }
      if (cert != null && !await _importCertInSession(slot, cert)) {
        c.complete(false);
        return;
      }
      c.complete(true);
    });
    if (!c.isCompleted) c.complete(false);
    return c.future;
  }

  Future<bool> _importPrivateKeyInSession(
    String slotNumber,
    PivPrivateKeyData key,
    PinPolicy pinPolicy,
    TouchPolicy touchPolicy,
  ) async {
    final slot = int.parse(slotNumber, radix: 16);
    try {
      await _client.importPrivateKey(
        slot: slot,
        algorithm: key.algorithm,
        key: key,
        pinPolicy: pinPolicy.value,
        touchPolicy: touchPolicy.value,
      );
      return true;
    } on ProtocolException {
      return false;
    }
  }

  Future<bool> _importPostQuantumSeedInSession(
    String slotNumber,
    AlgorithmType algorithm,
    Uint8List seed,
    PinPolicy pinPolicy,
    TouchPolicy touchPolicy,
  ) async {
    final kind = switch (algorithm) {
      AlgorithmType.mldsa65 => 0,
      AlgorithmType.mlkem768 => 1,
      AlgorithmType.mldsa44 => 2,
      AlgorithmType.mlkem512 => 3,
      AlgorithmType.mldsa87 => 4,
      AlgorithmType.mlkem1024 => 5,
      _ => null,
    };
    if (kind == null) {
      return false;
    }
    final copy = Uint8List.fromList(seed);
    try {
      await _client.importPqSeed(
        slot: int.parse(slotNumber, radix: 16),
        kind: kind,
        seed: copy,
        pinPolicy: pinPolicy.value,
        touchPolicy: touchPolicy.value,
      );
      return true;
    } on ProtocolException {
      return false;
    } finally {
      copy.fillRange(0, copy.length, 0);
    }
  }

  // Core 4.0 reserves 6568 bytes per certificate object, including TLVs.
  bool certificateFits(Uint8List cert) =>
      !_isFirmware40 || cert.length + 9 <= 6568;

  /// Normalized certificate object value; libcanokey adds the outer 53
  /// container and the PUT DATA framing/segmentation.
  Uint8List buildPivCert(Uint8List cert) {
    return Uint8List.fromList([
      0x70, 0x82, (cert.length >> 8) & 0xFF, cert.length & 0xFF,
      ...cert,
      0x71, 0x01, 0x00, // uncompressed
      0xFE, 0x00, // empty LRC
    ]);
  }

  Future<bool> _importCertInSession(String slot, Uint8List cert) async {
    final objectId = _certDO[int.parse(slot, radix: 16)];
    if (objectId == null) {
      return false;
    }
    try {
      await _client.writeObject(
        0x5FC100 + objectId,
        cert.isEmpty ? Uint8List(0) : buildPivCert(cert),
      );
      return true;
    } on ProtocolException {
      return false;
    }
  }

  Future<bool> clearSlotAuthenticated({
    required String slot,
    required String pin,
    required String managementKey,
    required bool usePinOnly,
    PivSlotReview? review,
  }) async {
    log.t('Call PivController.clearSlotAuthenticated');
    if (!supportsCurrentDevelopmentFeatures) {
      return false;
    }
    final c = Completer<bool>();
    await SmartCard.process((String sn) async {
      if (!await _checkReview(sn, slot, review)) return;
      if (usePinOnly && !await _verifyPinInSession(pin)) {
        c.complete(false);
        return;
      }
      if (!await _authenticateManagementKeyOrPinOnly(
        pin,
        managementKey,
        usePinOnly,
      )) {
        c.complete(false);
        return;
      }
      try {
        review?.stage = PivWriteStage.keyPending;
        if (review?.hasKey ?? true) {
          await _client.deleteKey(int.parse(slot, radix: 16));
        }
      } catch (_) {
        c.complete(false);
        return;
      }
      c.complete(await _importCertInSession(slot, Uint8List(0)));
    });
    if (!c.isCompleted) c.complete(false);
    return c.future;
  }

  Future<bool> moveKeyAuthenticated({
    required String sourceSlot,
    required String targetSlot,
    required String pin,
    required String managementKey,
    required bool usePinOnly,
    PivSlotReview? review,
    PivSlotReview? destination,
  }) async {
    log.t('Call PivController.moveKeyAuthenticated');
    if (!supportsCurrentDevelopmentFeatures) {
      return false;
    }
    final c = Completer<bool>();
    await SmartCard.process((String sn) async {
      if (!await _checkReview(sn, sourceSlot, review)) return;
      review?.stage = PivWriteStage.changed;
      if (review != null &&
          (destination == null ||
              destination.hasKey ||
              destination.hasCertificate)) {
        return;
      }
      if (!await _checkReview(sn, targetSlot, destination, prepared: true)) {
        return;
      }
      review?.stage = PivWriteStage.beforeWrite;
      if (usePinOnly && !await _verifyPinInSession(pin)) return;
      if (!await _authenticateManagementKeyOrPinOnly(
        pin,
        managementKey,
        usePinOnly,
      )) {
        return;
      }
      try {
        review?.stage = PivWriteStage.keyPending;
        await _client.moveKey(
          int.parse(sourceSlot, radix: 16),
          int.parse(targetSlot, radix: 16),
        );
        c.complete(true);
      } catch (_) {
        c.complete(false);
      }
    });
    if (!c.isCompleted) c.complete(false);
    return c.future;
  }

  Future<Uint8List?> attestKey(String slot) async {
    log.t('Call PivController.attestKey');
    if (!supportsCurrentDevelopmentFeatures) {
      return null;
    }
    final c = Completer<Uint8List?>();
    await _processPageCard(() async {
      await _client.prepare();
      try {
        c.complete(await _client.attest(int.parse(slot, radix: 16)));
      } on ProtocolException {
        c.complete(null);
      }
    });
    if (!c.isCompleted) c.complete(null);
    return c.future;
  }

  BigInt _randomSerialNumber() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[0] &= 0x7F;
    bytes[0] |= 0x01;
    return BigInt.parse(hex.encode(bytes), radix: 16);
  }

  // CSR and certificate creation retain their existing nullable contract.
  Future<Uint8List?> _signInSession(
    String slot,
    AlgorithmType algorithm,
    Uint8List data,
    PivPublicKey? publicKey,
  ) async {
    try {
      return await _requestSignature(slot, algorithm, data, publicKey);
    } on ProtocolException {
      return null;
    } on String {
      return null;
    }
  }

  /// Sign through libcanokey; host-side digest/padding stays here. ML-DSA
  /// messages and EdDSA messages outside the classic input budget use the
  /// firmware streaming modes; SM2 keeps the host-computed ZA digest.
  Future<Uint8List> _requestSignature(
    String slot,
    AlgorithmType algorithm,
    Uint8List data,
    PivPublicKey? publicKey,
  ) async {
    final slotId = int.parse(slot, radix: 16);
    final mode = switch (algorithm) {
      AlgorithmType.mldsa65 => 0,
      AlgorithmType.mldsa44 => 3,
      AlgorithmType.mldsa87 => 4,
      AlgorithmType.ed25519 when data.isEmpty || data.length > 512 => 1,
      AlgorithmType.ed448 when data.isEmpty || data.length > 544 => 5,
      _ => null,
    };
    if (mode != null) {
      return await _client.signStreaming(
        slot: slotId,
        mode: mode,
        message: data,
      );
    }
    return await _client.sign(
      slot: slotId,
      algorithm: algorithmExtensionConfig.idFor(algorithm),
      input: preparePivSigningInput(
        algorithm: algorithm.value,
        data: data,
        publicKey: publicKey?.rawPublicKey,
      ),
      inputKind: switch (algorithm) {
        AlgorithmType.rsa1024 ||
        AlgorithmType.rsa2048 ||
        AlgorithmType.rsa3072 ||
        AlgorithmType.rsa4096 => 0,
        AlgorithmType.ed25519 || AlgorithmType.ed448 => 2,
        _ => 1,
      },
    );
  }

  Future<bool> _verifyPinInSession(String pin) async {
    final ok = await _client.verifyPin(pin);
    if (!ok) {
      Prompts.promptPinFailureResult(_client.lastStatusWord ?? '');
    }
    return ok;
  }

  Future<bool> _authenticateManagementKeyOrPinOnly(
    String pin,
    String managementKey,
    bool usePinOnly,
  ) async {
    if (usePinOnly) {
      final protectedKey = await _readProtectedManagementKeyInSession();
      if (protectedKey == null) {
        return false;
      }
      final ok = await _authenticateManagementKey(protectedKey);
      if (ok && pin.isNotEmpty) {
        // Match YubiKey tooling: when the protected key path is used, leave PIN
        // verification as the most recent successful authentication state.
        await _verifyPinInSession(pin);
      }
      return ok;
    }
    return _authenticateManagementKey(managementKey);
  }

  Future<bool> _authenticateManagementKey(String key) async {
    if (key.length != 48 || !RegExp(r'^[0-9a-fA-F]+$').hasMatch(key)) {
      return false;
    }
    return _client.authenticateManagementKey(key, managementKeyAlgorithm);
  }

  Future<bool> _setManagementKeyInSession(
    String key, {
    required TouchPolicy touchPolicy,
  }) async {
    if (key.length != 48 || !RegExp(r'^[0-9a-fA-F]+$').hasMatch(key)) {
      return false;
    }
    final bytes = Uint8List.fromList(hex.decode(key));
    try {
      await _client.setManagementKey(
        algorithm: managementKeyAlgorithm.value,
        key: bytes,
        touch:
            managementKeyAlgorithm == AlgorithmType.aes192 &&
                touchPolicy == TouchPolicy.always
            ? 1
            : 0,
      );
      return true;
    } on ProtocolException {
      return false;
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
  }

  AlgorithmType get managementKeyAlgorithm =>
      managementKeyInfo?.algorithm ?? AlgorithmType.tdes;

  TouchPolicy get managementKeyTouchPolicy =>
      managementKeyInfo?.touchPolicy ?? TouchPolicy.never;

  bool get supportsManagementKeyTouchPolicy =>
      supportsTouch && managementKeyAlgorithm == AlgorithmType.aes192;

  Future<bool> _readPinOnlyModeInSession() async {
    final data = await _getDataObject(_pivmanDataObject);
    if (data == null || data.isEmpty) {
      return false;
    }
    return _pivmanFlags(data) & _pivmanManagementKeyProtectedFlag != 0;
  }

  Future<String?> _readProtectedManagementKeyInSession() async {
    final data = await _getDataObject(_pivmanProtectedDataObject);
    if (data == null || data.isEmpty) {
      return null;
    }
    try {
      final parsed = TLV.parse(data);
      final inner = parsed[_pivmanProtectedDataTag];
      if (inner is List<int>) {
        final innerMap = TLV.parse(inner);
        final key = innerMap[_pivmanProtectedKeyTag];
        if (key is List<int> && key.length == 24) {
          return hex.encode(key);
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<bool> _writePinOnlyObjects(
    String managementKey, {
    required bool enabled,
  }) async {
    final adminData = await _getDataObject(_pivmanDataObject);
    final newFlags = enabled
        ? _pivmanFlags(adminData) |
              _pivmanManagementKeyProtectedFlag |
              _pivmanPukBlockedFlag
        : _pivmanFlags(adminData) & ~_pivmanManagementKeyProtectedFlag;
    final adminOk = await _putDataObject(
      _pivmanDataObject,
      _buildPivmanData(adminData, newFlags),
    );
    if (!adminOk) {
      return false;
    }
    final protectedData = enabled
        ? Uint8List.fromList([
            _pivmanProtectedDataTag,
            0x1A,
            _pivmanProtectedKeyTag,
            0x18,
            ...hex.decode(managementKey),
          ])
        : Uint8List(0);
    return _putDataObject(_pivmanProtectedDataObject, protectedData);
  }

  int _pivmanFlags(List<int>? data) {
    if (data == null || data.isEmpty) {
      return 0;
    }
    try {
      final parsed = TLV.parse(data);
      final inner = parsed[_pivmanDataTag];
      if (inner is List<int>) {
        final innerMap = TLV.parse(inner);
        final flags = innerMap[_pivmanFlagsTag];
        if (flags is List<int> && flags.isNotEmpty) {
          return flags.first;
        }
      }
    } catch (_) {
      return 0;
    }
    return 0;
  }

  Uint8List _buildPivmanData(List<int>? existing, int flags) {
    List<int>? salt;
    List<int>? pinTimestamp;
    if (existing != null && existing.isNotEmpty) {
      try {
        final parsed = TLV.parse(existing);
        final inner = parsed[_pivmanDataTag];
        if (inner is List<int>) {
          final innerMap = TLV.parse(inner);
          final parsedSalt = innerMap[_pivmanSaltTag];
          final parsedPinTimestamp = innerMap[_pivmanPinTimestampTag];
          if (parsedSalt is List<int>) {
            salt = parsedSalt;
          }
          if (parsedPinTimestamp is List<int>) {
            pinTimestamp = parsedPinTimestamp;
          }
        }
      } catch (_) {}
    }
    final inner = <int>[];
    if (flags != 0) {
      inner.addAll([_pivmanFlagsTag, 0x01, flags]);
    }
    if (salt != null) {
      inner.addAll(hex.decode(_tlv(_pivmanSaltTag, salt)));
    }
    if (pinTimestamp != null) {
      inner.addAll(hex.decode(_tlv(_pivmanPinTimestampTag, pinTimestamp)));
    }
    if (inner.isEmpty) {
      return Uint8List(0);
    }
    return Uint8List.fromList(hex.decode(_tlv(_pivmanDataTag, inner)));
  }

  Future<List<int>?> _getDataObject(int objectId) =>
      _client.readObject(objectId);

  Future<bool> _putDataObject(int objectId, Uint8List data) async {
    try {
      await _client.writeObject(objectId, data);
      return true;
    } on ProtocolException {
      return false;
    }
  }

  String _tlv(int tag, List<int> value) {
    return tag.toRadixString(16).padLeft(2, '0') +
        _hexLength(value.length) +
        hex.encode(value);
  }

  String _hexLength(int length) {
    if (length <= 0x7F) {
      return length.toRadixString(16).padLeft(2, '0');
    }
    if (length <= 0xFF) {
      return '81${length.toRadixString(16).padLeft(2, '0')}';
    }
    return '82${length.toRadixString(16).padLeft(4, '0')}';
  }

  final Map<int, int> _certDO = {
    0x9A: 0x05,
    0x9C: 0x0A,
    0x9D: 0x0B,
    0x9E: 0x01,
    for (var slot = 0x82; slot <= 0x95; slot++) slot: slot - 0x75,
  };

  List<int> get _keySlots => [
    0x9A,
    0x9C,
    0x9D,
    0x9E,
    ...(extendedRetiredSlots ? _extendedRetiredSlots : _legacyRetiredSlots),
  ];

  final List<int> _legacyRetiredSlots = [0x82, 0x83];

  final List<int> _extendedRetiredSlots = [
    for (var slot = 0x82; slot <= 0x95; slot++) slot,
  ];

  static const int _pivmanDataObject = 0x5FFF00;
  static const int _pivmanProtectedDataObject = 0x5FC109;
  static const int _pivmanDataTag = 0x80;
  static const int _pivmanFlagsTag = 0x81;
  static const int _pivmanSaltTag = 0x82;
  static const int _pivmanPinTimestampTag = 0x83;
  static const int _pivmanProtectedDataTag = 0x88;
  static const int _pivmanProtectedKeyTag = 0x89;
  static const int _pivmanPukBlockedFlag = 0x01;
  static const int _pivmanManagementKeyProtectedFlag = 0x02;
}
