import 'dart:async';

import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/utils/apdu_log.dart';
import 'package:canokey_console/helper/utils/apdu_transport.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';
import 'package:canokey_console/helper/utils/audio.dart';
import 'package:canokey_console/helper/utils/card_session.dart';
import 'package:canokey_console/helper/utils/logging.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/helper/utils/protocol_operation.dart';
import 'package:canokey_console/helper/utils/serial_number.dart';
import 'package:canokey_console/src/rust/api/protocol.dart';
import 'package:ccid/ccid.dart'
    if (dart.library.html) 'package:canokey_console/helper/ccid_dummy.dart';
import 'package:convert/convert.dart';
import 'package:flutter/foundation.dart'
    show listEquals, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';
import 'package:get/get.dart';

part 'external_reader.dart';

final log = Logging.logger('SmartCard');

class CardChangedError extends StateError {
  CardChangedError() : super('A different CanoKey was detected');
}

enum ConnectionType { none, ccid, nfc, webusb }

/// Built-in Android NFC waits for a tap in idle or input. A connected
/// USB key or a selected external reader suspends built-in polling.
enum NfcState {
  mute,
  refresh,
  idle,
  processWithoutInput,
  input,
  processWithInput,
}

typedef RefreshCallback = Future<void> Function();

class SmartCard {
  static final CardSessions _sessions = CardSessions();

  static CardLease get currentLease =>
      _sessions.current?.lease ??
      (throw StateError('Protocol operations require SmartCard.process'));

  // Last discovery for navigation only. Operations use the live lease.
  static final device = ValueNotifier<DeviceFeatures?>(null);
  static String _serial = '';
  static String get _currentSN => _serial;
  static String? get connectedSerial => _serial.isEmpty ? null : _serial;
  static set _currentSN(String value) {
    if (value.isEmpty || value != _serial) device.value = null;
    _serial = value;
  }

  // The serial read while probing a CCID candidate happens before any session
  // binds; it is attached to each lease bound for that same physical card.
  static Uint8List? _ccidBootstrapSerial;

  static CcidCard? _ccidCard;
  static bool _connectionQuarantined = false;

  static const _nfcHaptics = MethodChannel('org.canokeys.console/nfcHaptics');

  static Future<void> _setScanHaptics(bool active) async {
    try {
      await _nfcHaptics.invokeMethod<void>(active ? 'start' : 'stop');
    } catch (error) {
      log.w('Failed to update NFC haptics', error: error);
    }
  }

  static Completer<bool>? _androidNfcCompleter;

  static Completer<void>? _androidNfcPollReset;
  static Future<void>? _androidNfcRecovery;
  static Completer<void>? _androidNfcRead;
  static int? _androidHapticOperation;
  static bool _androidNfcRefreshInProgress = false;
  static bool _androidNfcNeedsFreshTag = false;

  static Timer? _androidNfcTimer;

  static int _androidNfcOperation = 0;

  static int _cardProcessGeneration = 0;

  static int _androidNfcCleanup = 0;

  static bool _ccidPollInProgress = false;

  static final Set<String> _permissionDeniedCcidReaders = {};

  static int _activeCardOperations = 0;

  static NfcState _nfcState = NfcState.mute;
  static int _dialogInputScopeDepth = 0;
  static bool get dialogInputActive => _dialogInputScopeDepth > 0;
  static NfcState? _dialogInputRestoreState;
  static NfcState? _pendingDialogInputRestoreState;

  static NfcState get nfcState => _nfcState;
  static set nfcState(NfcState value) {
    // A dialog may be dismissed while its card operation is still settling.
    // Restore the page state when that operation returns to input.
    if (_dialogInputScopeDepth == 0 &&
        value == NfcState.input &&
        _pendingDialogInputRestoreState != null) {
      value = _pendingDialogInputRestoreState!;
      _pendingDialogInputRestoreState = null;
    }
    if (_nfcState == value) return;
    _nfcState = value;
    log.t('nfcState = $_nfcState');
  }

  static void beginDialogInputScope() {
    if (_dialogInputScopeDepth++ > 0) {
      return;
    }

    _dialogInputRestoreState = _pendingDialogInputRestoreState ?? nfcState;
    _pendingDialogInputRestoreState = null;
    if (nfcState == NfcState.idle) {
      nfcState = NfcState.input;
    }
  }

  static void endDialogInputScope() {
    if (_dialogInputScopeDepth == 0) {
      return;
    }
    if (--_dialogInputScopeDepth > 0) {
      return;
    }

    final restoreState = _dialogInputRestoreState;
    _dialogInputRestoreState = null;
    if (restoreState == null || restoreState == NfcState.input) {
      return;
    }
    if (nfcState == NfcState.input) {
      nfcState = restoreState;
    } else if (nfcState == NfcState.processWithInput) {
      _pendingDialogInputRestoreState = restoreState;
    }
  }

  static RefreshCallback? refreshHandler;

  static ConnectionType connectionType = ConnectionType.none;
  static String? connectionError;
  static final readers = ReaderSelection();
  static bool get usesNfc =>
      readers.external || connectionType == ConnectionType.nfc;

  static void startReaders() {
    if (isWeb()) return;
    if (isMobile()) {
      AppLifecycleListener(
        onPause: () => readers._lifecycle(true),
        onResume: () => readers._lifecycle(false),
      );
    }
    pollCcid();
  }

  /// On iOS, the built-in keyboard will be hidden if an external keyboard is connected.
  /// This function shows the keyboard by sending an eject consumer report.
  static Future<void> eject() async {
    if (!isIOSApp() ||
        readers.external ||
        connectionType != ConnectionType.ccid) {
      return;
    }
    final session = _sessions.current;
    if (session != null) {
      // PIN prompts retain the owner zone. The keyboard consumer report must
      // not overlap card I/O; it does not SELECT or change authentication.
      final lease = session.lease;
      if (!lease.isExchanging) await lease.exchange('FFEEFFEE');
      return;
    }
    if (_sessions.isBusy) return;
    await _sessions.run((session) async {
      _bindConnection();
      await session.lease.exchange('FFEEFFEE');
    });
  }

  static Future<void> startAndroidNfcHandler() async {
    var nfcUnavailable = false;
    while (true) {
      var retryDelay = const Duration(milliseconds: 100);
      // finish() cancels Android's native poll timeout without completing its
      // result. Release that Dart wait, but only poll again after cleanup.
      while (_androidNfcRecovery != null || _androidNfcRead != null) {
        await (_androidNfcRecovery ?? _androidNfcRead!.future);
      }
      if (readers._builtInGate case final gate?) {
        await gate.future;
        continue;
      }
      final reset = Completer<void>();
      _androidNfcPollReset = reset;
      try {
        final tag = await Future.any([
          FlutterNfcKit.poll(
            timeout: const Duration(seconds: 10),
            checkNDEF: false,
            readIso14443B: false,
            readIso15693: false,
            androidPlatformSound: false,
          ),
          reset.future.then((_) => null),
        ]);
        if (tag == null || reset.isCompleted || readers.external) continue;
        nfcUnavailable = false;
        if (_androidNfcNeedsFreshTag) {
          // Android's poll callback replaces the plugin's TagTechnology. A
          // failed close of the obsolete handle must not poison this new tag.
          _androidNfcNeedsFreshTag = false;
          _connectionQuarantined = false;
          connectionError = null;
          log.i('[nfcHandler] Fresh NFC tag restored the connection.');
        }
        // A re-poll of the tag held in the field is the in-flight operation's
        // own event (the process* states complete its completer below), so
        // evidence is only invalidated when a new use case binds its lease.
        switch (nfcState) {
          case NfcState.mute:
          case NfcState.input:
          case NfcState.refresh:
            break;

          case NfcState.idle:
            // A dismissed PIN dialog can restore idle before its refresh has
            // finished. Do not dispatch another refresh into that same future.
            final handler = refreshHandler;
            if (_androidNfcRefreshInProgress || handler == null) break;
            // Accept every new discovery once the previous owner has settled.
            // A time-based debounce drops genuine quick re-taps; Android may
            // not report that tag again until it leaves and re-enters the field.
            _beginAndroidNfcOperation();
            _pauseAndroidNfcPolling();
            _androidNfcRefreshInProgress = true;
            unawaited(
              Future<void>.sync(() {
                    Audio.poll();
                    Prompts.promptAndroidPolling();
                    nfcState = NfcState.refresh;
                    return handler();
                  })
                  .catchError((Object error, StackTrace stack) {
                    log.e(
                      '[nfcHandler] Failed to refresh NFC data.',
                      error: error,
                      stackTrace: stack,
                    );
                  })
                  .whenComplete(() {
                    _androidNfcRefreshInProgress = false;
                    if (_activeCardOperations == 0) {
                      Prompts.stopPromptAndroidPolling();
                      if (nfcState == NfcState.refresh) {
                        nfcState = NfcState.idle;
                      }
                      _resumeAndroidNfcPolling();
                    }
                  }),
            );

          case NfcState.processWithoutInput:
          case NfcState.processWithInput:
            _androidNfcTimer?.cancel();
            final completer = _androidNfcCompleter;
            if (completer != null && !completer.isCompleted) {
              _pauseAndroidNfcPolling();
              completer.complete(true);
            } else {
              log.w('[nfcHandler] No NFC operation is waiting for this tag.');
            }
            Audio.poll();
        }
      } catch (e, stack) {
        if (e is PlatformException && e.code == '404') {
          retryDelay = const Duration(seconds: 2);
          if (!nfcUnavailable) {
            log.w('[nfcHandler] NFC unavailable; retrying every 2 seconds.');
          }
          nfcUnavailable = true;
        } else if (e is PlatformException && e.code == '408') {
          // A native scan timed out normally, so NFC is available again.
          nfcUnavailable = false;
        } else {
          log.e(
            '[nfcHandler] Current state: $nfcState. Error polling NFC tag.',
            error: e,
            stackTrace: stack,
          );
        }
      } finally {
        if (identical(_androidNfcPollReset, reset)) {
          _androidNfcPollReset = null;
        }
      }
      await Future.delayed(retryDelay);
    }
  }

  static void _pauseAndroidNfcPolling() {
    // Re-enabling reader mode while a tag is in use can disturb its connection.
    _androidNfcRead ??= Completer<void>();
    // Only accepted tags reach this point, never background polls or timeouts.
    _androidHapticOperation = _androidNfcOperation;
    unawaited(_setScanHaptics(true));
  }

  static void _stopAndroidScanHaptics(int operation) {
    if (_androidHapticOperation != operation) return;
    _androidHapticOperation = null;
    unawaited(_setScanHaptics(false));
  }

  static void _resumeAndroidNfcPolling() {
    _stopAndroidScanHaptics(_androidNfcOperation);
    final read = _androidNfcRead;
    _androidNfcRead = null;
    read?.complete();
  }

  static Future<bool> pollNfcOrWebUsb() async {
    _requireReusableConnection();
    if (connectionType == ConnectionType.ccid) {
      // No need to poll
      return true;
    }
    if (readers.external) return false;
    if (isAndroidApp()) {
      switch (nfcState) {
        case NfcState.mute:
        case NfcState.idle:
        case NfcState.input:
          log.e(
            "[pollNfcOrWebUsb] Tag should not be polled in $nfcState state.",
          );
          return false;

        case NfcState.processWithoutInput:
        case NfcState.processWithInput:
          log.t("[pollNfcOrWebUsb] Current state: $nfcState. Start polling.");
          final operation = _beginAndroidNfcOperation();
          Prompts.promptAndroidPolling();
          final completer = Completer<bool>();
          _androidNfcCompleter = completer;
          _androidNfcTimer = Timer(const Duration(seconds: 10), () {
            if (operation != _androidNfcOperation || completer.isCompleted) {
              return;
            }
            completer.complete(false);
            log.t('NFC polling timed out');
            nfcState = nfcState == NfcState.processWithoutInput
                ? NfcState.idle
                : NfcState.input;
          });
          final found = await completer.future;
          if (found) {
            _bindConnection();
            Prompts.promptAndroidReading();
          }
          return found;

        case NfcState.refresh:
          log.t(
            "[pollNfcOrWebUsb] Current state: refresh. Tag has been polled.",
          );
          _bindConnection();
          Prompts.promptAndroidReading();
          return true;
      }
    } else {
      final ios = isIOSApp();
      if (ios) {
        FocusManager.instance.primaryFocus?.unfocus();
        await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
      }
      final timer = Stopwatch()..start();
      if (ios) log.i('poll: ISO 14443, automatic NDEF discovery disabled');
      try {
        await FlutterNfcKit.poll(
          iosAlertMessage: S.of(Get.context!).iosAlertMessage,
          // Console uses its own ISO 7816 NDEF client on iOS.
          readIso15693: !ios,
          checkNDEF: !ios,
        );
        if (ios) log.i('poll returned after ${timer.elapsedMilliseconds}ms');
      } catch (error, stack) {
        if (!ios) rethrow;
        log.e(
          'poll failed after ${timer.elapsedMilliseconds}ms',
          error: error,
          stackTrace: stack,
        );
        // Poll can fail before the business-operation finally. Preserve its
        // original error even when backend cleanup also fails.
        try {
          await FlutterNfcKit.finish();
        } catch (cleanupError) {
          log.w('poll cleanup failed', error: cleanupError);
        }
        rethrow;
      }
      _bindConnection();
      if (ios) {
        unawaited(_setScanHaptics(true));
        try {
          await FlutterNfcKit.setIosAlertMessage(
            S.current.iosReadingAlertMessage,
          );
        } catch (error) {
          // A display update alone should not interrupt card I/O.
          log.w('Failed to update the iOS NFC prompt', error: error);
        }
      }
      return true;
    }
  }

  static int _beginAndroidNfcOperation() {
    _stopAndroidScanHaptics(_androidNfcOperation);
    _androidNfcCleanup++;
    _androidNfcTimer?.cancel();
    final previousCompleter = _androidNfcCompleter;
    if (previousCompleter != null && !previousCompleter.isCompleted) {
      previousCompleter.complete(false);
    }
    _androidNfcCompleter = null;
    return ++_androidNfcOperation;
  }

  static Future<void> stopPollingNfc({
    bool withInput = false,
    bool? dialogSucceeded,
    int? operation,
    int? process,
  }) async {
    if (readers.external || connectionType == ConnectionType.ccid) {
      return;
    }
    if (isAndroidApp()) {
      final cleanup = ++_androidNfcCleanup;
      final expectedOperation = operation ?? _androidNfcOperation;
      final expectedProcess = process ?? _cardProcessGeneration;
      if (expectedProcess == _cardProcessGeneration) {
        _stopAndroidScanHaptics(expectedOperation);
      }
      await Future.delayed(const Duration(milliseconds: 500));
      if (cleanup != _androidNfcCleanup ||
          expectedOperation != _androidNfcOperation ||
          expectedProcess != _cardProcessGeneration) {
        log.t('[stopPollingNfc] Superseded by newer NFC work. Ignored.');
        return;
      }
      _androidNfcTimer?.cancel();
      _androidNfcTimer = null;
      _androidNfcCompleter = null;
      Prompts.stopPromptAndroidPolling();
      switch (nfcState) {
        case NfcState.mute:
          log.e(
            "[stopPollingNfc] Current state: $nfcState. Tag should not be polled.",
          );

        case NfcState.idle:
        case NfcState.input:
          // No active scan. A transport error may already have played.
          break;

        case NfcState.processWithoutInput:
        case NfcState.refresh:
          nfcState = withInput ? NfcState.input : NfcState.idle;
          Audio.finish();

        case NfcState.processWithInput:
          nfcState = NfcState.input;
          // Returning to a prompt for more input isn't a completed action.
          if (dialogSucceeded != null) {
            unawaited(dialogSucceeded ? Audio.finish() : Audio.error());
          }
      }
      // PIN dialogs explicitly release the tag and need polling again before
      // their owning refresh completes. Otherwise keep the gate until the
      // entire use case (including controller cleanup) has settled.
      if (withInput ||
          (_activeCardOperations == 0 && !_androidNfcRefreshInProgress)) {
        _resumeAndroidNfcPolling();
      }
    } else {
      _sessions.invalidate();
      await _finishCardScan();
    }
  }

  // A scan can end for PIN input or on failure, before the operation succeeds.
  static Future<void> _finishCardScan() {
    if (isAndroidApp()) _stopAndroidScanHaptics(_androidNfcOperation);
    if (!isIOSApp()) return FlutterNfcKit.finish();
    unawaited(_setScanHaptics(false));
    return FlutterNfcKit.finish(
      iosAlertMessage: S.current.iosRemoveCardMessage,
    );
  }

  /// Resume an input prompt on a fresh scan. A null result keeps the prompt
  /// open, but always releases the scan before another submission. A non-null
  /// result transfers this lease back to the owning use case.
  static Future<T?> withInputCard<T>(
    String expectedSerial,
    Future<T?> Function() action,
  ) async {
    T? result;
    try {
      final epoch = Zone.current[_readerEpochKey];
      if (epoch != null && epoch != readers._epoch) {
        throw StateError('Card changed while waiting for input');
      }
      if (readers.external) currentLease.check();
      nfcState = NfcState.processWithInput;
      if (!await pollNfcOrWebUsb()) {
        Prompts.showPrompt(S.current.noCard, PromptType.warning);
        return null;
      }
      if (readers.external || connectionType != ConnectionType.ccid) {
        final serial = await _bootstrapIdentity();
        if (serial != expectedSerial.toUpperCase()) {
          throw CardChangedError();
        }
      }
      result = await action();
      if (result != null) nfcState = NfcState.processWithoutInput;
      return result;
    } on PlatformException catch (error, stack) {
      log.w('Input card scan failed', error: error, stackTrace: stack);
      Prompts.showPrompt(S.current.interrupted, PromptType.danger);
      return null;
    } finally {
      if (result == null) await stopPollingNfc(withInput: true);
    }
  }

  static Future<String> _bootstrapIdentity() async {
    const transport = SmartCardApduTransport();
    await executeProtocolOperation(
      ProtocolOperation.bootstrapIdentity(
        step: BootstrapIdentityStep.selectAdmin,
      ),
      transport,
    );
    final serial = await executeProtocolOperation(
      ProtocolOperation.bootstrapIdentity(step: BootstrapIdentityStep.serial),
      transport,
    );
    currentLease.recordBootstrapSerial(serial);
    return hex.encode(serial).toUpperCase();
  }

  static final Object _processSequenceKey = Object();
  static final Object _readerEpochKey = Object();

  /// One user action may contain several controller operations. Keep their
  /// polling, lease and cleanup together; each operation still selects and
  /// authenticates explicitly. No failed command is replayed.
  static Future<T?> processSequence<T>(Future<T> Function() action) async {
    T? result;
    await process((_) async {
      result = await runZoned(action, zoneValues: {_processSequenceKey: true});
    });
    return result;
  }

  /// Supply [dialogSucceeded] for dialogs that return a result instead of
  /// throwing on rejection. Only the owning Android NFC scan plays its tone.
  static Future<void> process(
    Function(String sn) f, {
    bool Function()? dialogSucceeded,
  }) async {
    if (Zone.current[_processSequenceKey] == true) {
      // Only an explicitly grouped sequence can reuse its owning session.
      // A lost/expired lease remains terminal, even for the next step.
      currentLease.check();
      await f(_currentSN);
      return;
    }
    try {
      final epoch = readers._epoch;
      await _sessions.run((_) async {
        if (epoch != readers._epoch) {
          throw StateError('Card changed while waiting');
        }
        if (readers.external && connectionType != ConnectionType.ccid) return;
        await runZoned(
          () => _process(f, dialogSucceeded),
          zoneValues: {_readerEpochKey: epoch},
        );
      });
    } finally {
      if (isAndroidApp() &&
          !_androidNfcRefreshInProgress &&
          _activeCardOperations == 0) {
        Prompts.stopPromptAndroidPolling();
        _resumeAndroidNfcPolling();
      }
    }
  }

  static Future<void> _process(
    Function(String sn) f,
    bool Function()? dialogSucceeded,
  ) async {
    _requireReusableConnection();
    final processGeneration = ++_cardProcessGeneration;
    final timer = Stopwatch()..start();
    log.t('process #$processGeneration: started; connection=$connectionType');
    _activeCardOperations++;
    try {
      if (connectionType == ConnectionType.ccid) {
        _bindConnection();
        if (readers.external && await _bootstrapIdentity() != _currentSN) {
          readers._invalidate();
          readers._setState(ReaderState.failed);
          final card = _ccidCard;
          _ccidCard = null;
          _connectionQuarantined = !await _disconnectCcidCard(card);
          throw CardChangedError();
        }
        await f(_currentSN);
      } else {
        if (nfcState == NfcState.idle) {
          nfcState = NfcState.processWithoutInput;
        }
        if (nfcState == NfcState.input) {
          nfcState = NfcState.processWithInput;
        }
        if (!await pollNfcOrWebUsb()) {
          log.t('process #$processGeneration: polling canceled');
          return;
        }
        bool? dialogResult;
        try {
          final sn = await _bootstrapIdentity();
          _currentSN = sn;
          final displaySerial = serialNumberToDecimal(sn);
          if (isWeb()) {
            connectionType = ConnectionType.webusb;
            log.i(
              '[process] CanoKey (WebUSB) Polled. SN: $displaySerial. Connection Type updated to WebUSB.',
            );
          } else {
            connectionType = ConnectionType.nfc;
            log.i(
              '[process] CanoKey (NFC) Polled. SN: $displaySerial. Connection Type updated to NFC.',
            );
          }
          await f(sn);
          if (isAndroidApp() && nfcState == NfcState.processWithInput) {
            dialogResult = dialogSucceeded?.call();
          }
        } on PlatformException catch (e, stack) {
          log.e(
            'process #$processGeneration: communication failed',
            error: e,
            stackTrace: stack,
          );
          if (e.message?.contains('SecurityError') == true) {
            // This is for WebUSB, handled by PollingController
            rethrow;
          }
          Prompts.stopPromptAndroidPolling(); // Hide other prompts first
          if (e.message == 'NotFoundError: No device selected.') {
            Prompts.showPrompt(
              S.of(Get.context!).pollCanceled,
              PromptType.danger,
            );
          } else if (e.message ==
              'NetworkError: A transfer error has occurred.') {
            Prompts.showPrompt(
              S.of(Get.context!).networkError,
              PromptType.danger,
            );
          } else if (e.message == 'SessionCanceled') {
            Prompts.showPrompt(
              S.of(Get.context!).pollCanceled,
              PromptType.danger,
            );
          } else if (e.code == '500') {
            Prompts.showPrompt(
              S.of(Get.context!).interrupted,
              PromptType.danger,
            );
          } else {
            Prompts.showPrompt(S.current.operationFailed, PromptType.danger);
          }
          if (isAndroidApp()) {
            Audio.error();
            switch (nfcState) {
              case NfcState.refresh:
              case NfcState.processWithoutInput:
                nfcState = NfcState.idle;

              case NfcState.processWithInput:
                nfcState = NfcState.input;

              case NfcState.mute:
              case NfcState.idle:
              case NfcState.input:
                break;
            }
          }
        } finally {
          await stopPollingNfc(
            dialogSucceeded: dialogResult,
            operation: _androidNfcOperation,
            process: processGeneration,
          );
        }
      }
    } catch (error, stack) {
      log.e(
        'process #$processGeneration: failed',
        error: error,
        stackTrace: stack,
      );
      rethrow;
    } finally {
      log.t(
        'process #$processGeneration: finished in ${timer.elapsedMilliseconds}ms',
      );
      _activeCardOperations--;
    }
  }

  // Capture the physical connection once; never route an old operation through
  // a newly selected global connection after an await.
  static void _requireReusableConnection() {
    if (_connectionQuarantined) {
      throw StateError(
        _androidNfcNeedsFreshTag
            ? 'NFC connection is invalid; scan the card again before reuse'
            : 'Card transport cleanup failed; restart the app before reuse',
      );
    }
  }

  static void _bindConnection() {
    _requireReusableConnection();
    final session = _sessions.current;
    if (session == null) return;
    final card = _ccidCard;
    final ccid = connectionType == ConnectionType.ccid;
    if (readers.external && !ccid) {
      throw StateError('External reader has no card');
    }
    final ccidBootstrapSerial = ccid ? _ccidBootstrapSerial : null;
    final trace = ApduLog(log.d);
    session.bind(
      (command) async {
        try {
          return await trace.exchange(
            command,
            () => ccid
                ? (card ?? (throw StateError('Card is not connected')))
                      .transceive(command)
                : FlutterNfcKit.transceive<String>(command),
          );
        } catch (_) {
          // Isolate a failed/timed-out backend before the use-case lock is freed.
          // Never replay the APDU. A later use case must connect/poll afresh.
          _sessions.invalidate();
          _connectionQuarantined = true;
          if (ccid) {
            _androidNfcNeedsFreshTag = false;
            if (identical(_ccidCard, card)) {
              _ccidCard = null;
              _ccidBootstrapSerial = null;
            }
            _connectionQuarantined = !await _disconnectCcidCard(card);
          } else {
            final recovery = isAndroidApp() ? Completer<void>() : null;
            if (recovery != null) {
              _androidNfcRecovery = recovery.future;
              final reset = _androidNfcPollReset;
              if (reset != null && !reset.isCompleted) reset.complete();
            }
            try {
              await _finishCardScan();
              _connectionQuarantined = false;
            } catch (cleanupError) {
              // In particular, Android can reject isConnected/close for an
              // out-of-date Tag. Keep the old channel unusable, but let a later
              // successful poll supply a replacement instead of requiring restart.
              if (recovery != null) _androidNfcNeedsFreshTag = true;
              log.w('NFC transport cleanup failed', error: cleanupError);
            } finally {
              if (recovery != null) {
                _androidNfcRecovery = null;
                recovery.complete();
              }
            }
          }
          if (_connectionQuarantined) {
            connectionError = _androidNfcNeedsFreshTag
                ? 'NFC connection is invalid; scan the card again before reuse'
                : 'Card transport cleanup failed; restart the app before reuse';
          }
          _currentSN = '';
          connectionType = ConnectionType.none;
          if (readers.external && readers.state == ReaderState.connected) {
            readers._invalidate();
            readers._setState(ReaderState.failed);
          }
          rethrow;
        }
      },
      medium: readers.external || (!ccid && !isWeb())
          ? CardMedium.nfc
          : CardMedium.usb,
    );
    if (ccidBootstrapSerial != null) {
      session.lease.recordBootstrapSerial(ccidBootstrapSerial);
    }
  }

  static Future<String> transceive(String capdu) async {
    final session = _sessions.current;
    if (session != null) return session.lease.exchange(capdu);
    // Legacy one-off users also respect an active protocol use-case lease.
    return _sessions.run((session) async {
      _bindConnection();
      return session.lease.exchange(capdu);
    });
  }

  static Timer pollCcid() {
    Future<void> poll() async {
      if (_ccidPollInProgress) {
        return;
      }
      _ccidPollInProgress = true;
      try {
        await _pollCcidOnce();
      } finally {
        _ccidPollInProgress = false;
      }
    }

    unawaited(poll());
    return Timer.periodic(const Duration(seconds: 1), (_) => poll());
  }

  static Future<void> _pollCcidOnce() async {
    if (_connectionQuarantined || SmartCard.readers._switching) return;
    final epoch = SmartCard.readers._epoch;
    List<String> readers;
    try {
      readers = await Ccid().listReaders();
      if (_connectionQuarantined || epoch != SmartCard.readers._epoch) return;
      connectionError = null;
      _permissionDeniedCcidReaders.retainAll(readers);
    } catch (e) {
      log.e('Failed to get available readers. Will retry.', error: e);
      connectionError = e.toString();
      return;
    }

    SmartCard.readers._list(readers);
    if (SmartCard.readers.external) {
      await SmartCard.readers._sync();
      return;
    }
    // Observe unplug events without waiting for an in-flight use case. Channel
    // teardown and connection/probe APDUs still wait for exclusive ownership.
    if (_ccidCard case final card?) {
      if (!readers.contains(card.reader)) _sessions.invalidate();
    }
    await _sessions.run((_) => _updateCcidConnection(readers, epoch));
  }

  static Future<void> _updateCcidConnection(
    List<String> readers,
    int epoch,
  ) async {
    if (_connectionQuarantined || epoch != SmartCard.readers._epoch) return;
    if (SmartCard.readers.external) return;
    final activeCard = _ccidCard;
    if (activeCard != null && !readers.contains(activeCard.reader)) {
      log.i(
        'CanoKey (USB) removed: ${serialNumberToDecimal(_currentSN)}. Connection Type updated to None.',
      );
      _sessions.invalidate();
      if (!await _disconnectCcidCard(activeCard)) {
        _connectionQuarantined = true;
        connectionError =
            'Card transport cleanup failed; restart the app before reuse';
      }
      _ccidCard = null;
      _ccidBootstrapSerial = null;
      if (connectionType == ConnectionType.ccid) {
        _currentSN = '';
        connectionType = ConnectionType.none;
        if (isAndroidApp() && nfcState == NfcState.mute) {
          nfcState = NfcState.idle;
        }
      }
    }

    final name = readers.firstWhereOrNull(
      (name) =>
          name.toLowerCase().contains('canokey') &&
          !_permissionDeniedCcidReaders.contains(name),
    );
    if (name == null || _ccidCard != null || _activeCardOperations > 0) {
      return;
    }

    await _connectCcid(name, epoch);
  }

  static Future<Uint8List> _probeCcidIdentity(
    CcidCard card,
    int epoch, {
    required bool external,
  }) async {
    final probe = _CcidProbeTransport(card);
    for (var attempt = 0; ; attempt++) {
      if (epoch != readers._epoch) throw StateError('Reader changed');
      await executeProtocolOperation(
        ProtocolOperation.bootstrapIdentity(
          step: BootstrapIdentityStep.selectAdmin,
        ),
        probe,
      );
      if (epoch != readers._epoch) throw StateError('Reader changed');
      try {
        return await executeProtocolOperation(
          ProtocolOperation.bootstrapIdentity(
            step: BootstrapIdentityStep.serial,
          ),
          probe,
        );
      } on ProtocolException catch (error) {
        // On reinsertion an ACR1251 can lose the selected applet between
        // SELECT and GET SERIAL. Only repeat this read-only identity probe.
        if (!external || attempt != 0 || error.details.statusWord != 0x6D00) {
          rethrow;
        }
        await Future<void>.delayed(const Duration(milliseconds: 450));
      }
    }
  }

  static Future<void> _connectCcid(
    String name,
    int epoch, {
    CcidReader? reader,
  }) async {
    if (_connectionQuarantined || epoch != readers._epoch) return;
    CcidCard? candidate;
    try {
      candidate = await (reader?.connect() ?? Ccid().connect(name));
      final serial = await _probeCcidIdentity(
        candidate,
        epoch,
        external: reader != null,
      );

      if (epoch != readers._epoch) throw StateError('Reader changed');
      _ccidCard = candidate;
      _ccidBootstrapSerial = Uint8List.fromList(serial);
      _currentSN = hex.encode(serial).toUpperCase();
      connectionType = ConnectionType.ccid;
      if (reader != null) {
        readers._setState(ReaderState.connected);
        return;
      }
      if (isAndroidApp()) {
        _beginAndroidNfcOperation();
        Prompts.stopPromptAndroidPolling();
        nfcState = NfcState.mute;
      }
      log.i(
        'Successfully connected to CanoKey (USB). SN: ${serialNumberToDecimal(_currentSN)}. Connection Type updated to CCID.',
      );
    } catch (e) {
      if (!await _disconnectCcidCard(candidate)) {
        _connectionQuarantined = true;
        connectionError =
            'Card transport cleanup failed; restart the app before reuse';
      }
      if (epoch != readers._epoch) return;
      if (reader != null) {
        readers._setState(
          e is ProtocolException && e.details.statusWord == 0x6A82
              ? ReaderState.unsupported
              : ReaderState.failed,
        );
        return;
      }
      if (_isUsbPermissionDenied(e)) {
        _permissionDeniedCcidReaders.add(name);
        log.w('USB permission denied for CanoKey reader $name.');
      } else if (_isNoCardReaderState(e)) {
        log.d('CanoKey CCID reader is not ready.', error: e);
      } else {
        log.e('Failed to connect to CanoKey (USB)', error: e);
      }
    }
  }

  static Future<bool> _disconnectCcidCard(CcidCard? card) async {
    if (card == null) return true;
    try {
      await card.disconnect();
      return true;
    } catch (e) {
      // Android removes the reader and closes its transport on detach before
      // Dart observes the unplug. There is nothing left to clean up in this case.
      if (e is PlatformException && e.code == 'CCID_READER_NOT_FOUND') {
        return true;
      }
      log.w('Failed to disconnect CanoKey (USB)', error: e);
      return false;
    }
  }

  static bool _isNoCardReaderState(Object error) {
    return error is PlatformException &&
        (error.code == 'NO_CARD' ||
            error.code == 'CCID_READER_NOT_FOUND' ||
            error.code == 'CCID_READER_NOT_CONNECTED' ||
            error.message == 'Failed to find a card' ||
            error.message == 'Card is not connected' ||
            error.message == 'Reader not found' ||
            error.message == 'Reader not connected');
  }

  static bool _isUsbPermissionDenied(Object error) {
    return error is PlatformException &&
        error.code == 'CCID_USB_PERMISSION_DENIED';
  }

  static void onWebUSBDisconnected() {
    _sessions.invalidate();
    log.i(
      'CanoKey (WebUSB) removed: ${serialNumberToDecimal(_currentSN)}. Connection Type updated to None.',
    );
    _currentSN = '';
    connectionType = ConnectionType.none;
  }
}

/// Bootstrap probe of a not-yet-active CCID candidate. The caller still owns
/// connection cleanup and disconnects the candidate on any failure.
class _CcidProbeTransport implements ApduTransport {
  _CcidProbeTransport(this.card);

  final CcidCard card;
  final _trace = ApduLog(log.d);

  @override
  Future<String> transceive(String capdu) =>
      _trace.exchange(capdu, () => card.transceive(capdu));
}
