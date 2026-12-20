import 'dart:async';

import 'package:canokey_console/controller/base/base_controller.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/admin_theme.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/helper/utils/screenshot_mode.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:logger/logger.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';

abstract class PollingController extends Controller {
  Timer? _pollTimer;
  bool polled = false;
  bool _wasNfcConnection = false;
  bool _ccidRefreshAttempted = false;
  bool _ccidRefreshInProgress = false;
  bool _closed = false;
  Future<void>? _refreshFuture;
  Future<void> Function()? _registeredRefreshHandler;

  Future<void> doRefreshData();
  Logger get log;

  /// Pages that own entry refreshes must not also refresh at controller creation.
  bool get refreshWebOnReady => true;

  @override
  void onReady() async {
    super.onReady();
    _closed = false;

    if (ScreenshotMode.enabled) {
      try {
        await refreshData();
      } catch (e) {
        log.w('Failed to load screenshot data', error: e);
        polled = false;
        update();
      }
      return;
    }

    if (isWeb()) {
      // Web platform: initial read and polling
      if (refreshWebOnReady) {
        try {
          await refreshData();
        } catch (e) {
          log.w('Failed to read card on web platform', error: e);
        }
      }
      if (_closed) return;
      _pollTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (SmartCard.connectionType == ConnectionType.none) {
          polled = false;
          update();
        }
        // Ignore other cases because we cannot detect if CanoKey is connected via WebUSB.
      });
      return;
    }

    SmartCard.readers.changes.addListener(_onCardChanged);
    if (SmartCard.connectionType == ConnectionType.ccid) {
      await _refreshCcidOnce();
    }
    if (_closed) return;
    if (isAndroidApp()) {
      final handler = refreshData;
      _registeredRefreshHandler = handler;
      SmartCard.refreshHandler = handler;
      SmartCard.nfcState = _muteBuiltInNfc ? NfcState.mute : NfcState.idle;
    }
    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (SmartCard.connectionType == ConnectionType.ccid) {
        await _refreshCcidOnce(force: _wasNfcConnection);
      } else if (SmartCard.connectionType == ConnectionType.none) {
        _ccidRefreshAttempted = false;
        polled = false;
        update();
      }
      if (_closed || !isAndroidApp()) return;
      if (_muteBuiltInNfc && SmartCard.nfcState != NfcState.mute) {
        SmartCard.nfcState = NfcState.mute;
      } else if (!_muteBuiltInNfc && SmartCard.nfcState == NfcState.mute) {
        SmartCard.nfcState = NfcState.idle;
      }
    });
  }

  bool get _muteBuiltInNfc =>
      SmartCard.readers.external ||
      SmartCard.connectionType == ConnectionType.ccid;

  void _onCardChanged() {
    if (_closed) return;
    polled = false;
    _ccidRefreshAttempted = false;
    update();
  }

  @override
  void onClose() {
    SmartCard.readers.changes.removeListener(_onCardChanged);
    _closed = true;
    _pollTimer?.cancel();
    final handler = _registeredRefreshHandler;
    if (handler != null && identical(SmartCard.refreshHandler, handler)) {
      SmartCard.refreshHandler = null;
    }
    try {
      ScaffoldMessenger.of(Get.context!).hideCurrentSnackBar();
      ScaffoldMessenger.of(Get.context!).hideCurrentMaterialBanner();
      // ignore: empty_catches
    } catch (e) {}
    super.onClose();
  }

  /// Readback is optional only after an acknowledged write. Never replay the
  /// mutation or turn its committed success into an invitation to retry.
  Future<bool> refreshAfterWrite(Future<void> Function() readback) async {
    try {
      await readback();
      return true;
    } catch (error, stack) {
      log.w(
        'Write committed, but readback failed',
        error: error,
        stackTrace: stack,
      );
      polled = false;
      update();
      Prompts.showPrompt(
        S.current.operationSavedRefreshFailed,
        ContentThemeColor.warning,
      );
      return false;
    }
  }

  Future<void> refreshData() {
    final activeRefresh = _refreshFuture;
    if (activeRefresh != null) {
      log.t('refreshData: joining active refresh');
      return activeRefresh;
    }

    final timer = Stopwatch()..start();
    log.t('refreshData: started');
    late final Future<void> refresh;
    refresh = Future<void>.sync(doRefreshData)
        .then(
          (_) {
            _wasNfcConnection = SmartCard.connectionType == ConnectionType.nfc;
          },
          onError: (Object error, StackTrace stack) {
            log.e('refreshData: failed', error: error, stackTrace: stack);
            Error.throwWithStackTrace(error, stack);
          },
        )
        .whenComplete(() {
          log.t('refreshData: finished in ${timer.elapsedMilliseconds}ms');
          if (identical(_refreshFuture, refresh)) {
            _refreshFuture = null;
          }
        });
    _refreshFuture = refresh;
    return refresh;
  }

  Future<void> _refreshCcidOnce({bool force = false}) async {
    if (_closed ||
        _ccidRefreshInProgress ||
        (_ccidRefreshAttempted && !force)) {
      return;
    }
    final generation = SmartCard.readers.changes.value;
    _ccidRefreshAttempted = true;
    _ccidRefreshInProgress = true;
    try {
      await refreshData();
    } catch (e) {
      log.w('Failed to read CCID card', error: e);
    } finally {
      _ccidRefreshInProgress = false;
      if (generation != SmartCard.readers.changes.value) _onCardChanged();
    }
  }
}
