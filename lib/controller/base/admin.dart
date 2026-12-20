import 'dart:async';
import 'dart:typed_data';
import 'dart:convert';
import 'package:canokey_console/helper/utils/card_session.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:canokey_console/helper/theme/admin_theme.dart';

import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/storage/local_storage.dart';
import 'package:canokey_console/helper/utils/admin_card.dart';
import 'package:canokey_console/helper/utils/logging.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/widgets/input_pin_dialog.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

final log = Logging.logger('AdminApplet');

/// PIN cache policy:
/// A local cache (in this controller) is maintained for each sn, which is used for avoiding
/// re-prompting the user for PIN.
/// If the user allows to save the PIN, the cache is also saved in the local storage, which
/// is identified by the sn.
mixin AdminApplet on GetxController {
  late final AdminCardClient _adminCardClient = AdminCardClient();
  AdminCardClient get adminCardClient => _adminCardClient;
  Uint8List? _leasePin;
  CardLease? _pinLease;
  String? _pinSerial;
  int? _pinGeneration;

  /// Explicit input for each upstream Admin request, never an authorization token.
  String get adminPinForCurrentLease {
    final lease = SmartCard.currentLease;
    if (!identical(lease, _pinLease) || _leasePin == null) {
      throw StateError('Admin PIN was not verified in this lease');
    }
    lease.check();
    if (_pinGeneration !=
        LocalStorage.credentialGeneration(_pinSerial!, _tag)) {
      _forgetLeasePin();
      throw StateError('Admin credential was invalidated');
    }
    return utf8.decode(_leasePin!);
  }

  void _forgetLeasePin() {
    _leasePin?.fillRange(0, _leasePin!.length, 0);
    _leasePin = null;
    _pinLease = null;
    _pinSerial = null;
    _pinGeneration = null;
  }

  Future<void> forgetAdminPin(String sn) async {
    _forgetLeasePin();
    _localPinCache.remove(sn);
    await LocalStorage.setPinCache(sn, _tag, null);
  }

  @override
  void onClose() {
    adminCardClient.cancelPendingOperations();
    _forgetLeasePin();
    _localPinCache.clear();
    super.onClose();
  }

  final _localPinCache = CredentialCache('ADMIN');
  final String _tag = 'ADMIN';

  /// Check the connected key before a cached PIN or a multi-step write.
  Future<bool> authenticateFor(String sn, Iterable<Func> requested) async {
    await adminCardClient.prepareIfStale();
    final features = adminCardClient.lease.features;
    if (features != null) {
      final version = CanoKey.functionSetFromFirmwareVersion(
        await adminCardClient.readFirmwareVersion(),
      );
      final available = CanoKey.supportedFunctions(version, features);
      if (!available.containsAll(requested)) {
        Prompts.showPrompt(S.current.notSupported, ContentThemeColor.warning);
        return false;
      }
    }
    return authenticate(sn);
  }

  /// Returns true if CanoKey is authenticated. Must be called within SmartCard.process.
  ///
  /// We first try to use the local cache. If not cached, try LocalStorage.
  /// Finally, prompt the user for PIN.
  Future<bool> authenticate(String sn) async {
    final attemptedPins = <String>{};
    Future<bool> tryCachedPin(String pin) async {
      if (!attemptedPins.add(pin)) return false;
      return _selectAndVerifyPin(pin, sn);
    }

    // Try local cache first
    if (_localPinCache.containsKey(sn)) {
      if (await tryCachedPin(_localPinCache[sn]!)) {
        return true;
      }
      _localPinCache.remove(sn);
    }

    // Try LocalStorage
    String? pinToTry = LocalStorage.getPinCache(sn, _tag);
    if (pinToTry != null) {
      if (await tryCachedPin(pinToTry)) {
        _localPinCache[sn] = pinToTry;
        return true;
      } else {
        await LocalStorage.setPinCache(sn, _tag, null);
      }
    }

    // Finally, prompt user
    // When using NFC, we need to finish NFC before showing the dialog
    await SmartCard.stopPollingNfc(withInput: true);
    final completer = Completer<bool>();
    InputPinDialog.show(
      title: S.of(Get.context!).settingsInputPin,
      label: S.of(Get.context!).adminPin,
      prompt: S.of(Get.context!).settingsInputPinPrompt,
      showSaveOption: true,
      onSubmit: (pin, savePin) async {
        try {
          final verified = await SmartCard.withInputCard<bool>(sn, () async {
            if (!await _selectAndVerifyPin(pin, sn)) return null;
            await updatePinCache(sn, pin, savePin);
            return true;
          });
          if (verified == true && !completer.isCompleted) {
            completer.complete(true);
            Navigator.pop(Get.context!);
          }
        } catch (error, stack) {
          if (!completer.isCompleted) completer.completeError(error, stack);
          Navigator.pop(Get.context!);
        }
      },
      onCancel: () async {
        SmartCard.nfcState = NfcState.idle;
        if (!completer.isCompleted) completer.complete(false);
      },
    );
    return await completer.future;
  }

  Future<void> updatePinCache(String sn, String pin, bool savePin) async {
    _localPinCache[sn] = pin;
    if (savePin) {
      await LocalStorage.setPinCache(sn, _tag, pin);
    }
  }

  /// Returns true if pin is verified
  Future<bool> _selectAndVerifyPin(String pin, String expectedSerial) async {
    _forgetLeasePin();
    final lease = SmartCard.currentLease;
    final binding = adminCardClient.currentProfile;
    if (binding == null ||
        !identical(binding.lease, lease) ||
        !binding.selectionFresh) {
      await adminCardClient.prepare();
    }
    // A real serial read, not the bootstrap-fed observation: this is the only
    // point that can detect the card being swapped before authentication.
    if (await adminCardClient.readSerialFromCard() !=
        expectedSerial.toUpperCase()) {
      throw StateError('Admin device changed before authentication');
    }
    if (await adminCardClient.verifyPin(pin)) {
      lease.check();
      _pinLease = lease;
      _pinSerial = expectedSerial;
      _pinGeneration = LocalStorage.credentialGeneration(expectedSerial, _tag);
      final bytes = _leasePin = Uint8List.fromList(utf8.encode(pin));
      lease.onClose(() {
        bytes.fillRange(0, bytes.length, 0);
        if (identical(_leasePin, bytes)) _forgetLeasePin();
      });
      return true;
    } else {
      Prompts.promptPinFailureResult(adminCardClient.lastStatusWord ?? '');
      return false;
    }
  }
}
