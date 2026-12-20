import 'package:canokey_console/controller/base/polling_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/admin_theme.dart';
import 'package:canokey_console/helper/utils/applet_switches.dart';
import 'package:canokey_console/helper/utils/logging.dart';
import 'package:canokey_console/helper/utils/openpgp_card.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:canokey_console/models/openpgp.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:logger/logger.dart';

class OpenPgpController extends PollingController {
  OpenPgpController({OpenPgpCardClient? client})
    : _client = client ?? OpenPgpCardClient();
  final OpenPgpCardClient _client;
  OpenPgpCardInfo? cardInfo;
  String? disabledMessage;
  bool supportsPinRetryConfig = false;
  bool supportsTouch = true;

  @override
  Logger get log => Logging.logger('OpenPGP:Controller');

  @override
  void onClose() {
    _client.cancelPendingOperations();
    super.onClose();
  }

  @override
  Future<void> doRefreshData() async {
    log.t('Call OpenPgpController.doRefreshData');
    await SmartCard.process((String sn) async {
      final switchStatus = await AppletSwitches.readStatus();
      supportsTouch = switchStatus.device?.touch ?? true;
      supportsPinRetryConfig = switchStatus.functionSet.contains(
        Func.pinRetryConfig,
      );
      if (!switchStatus.openPgpEnabled) {
        disabledMessage = AppletSwitches.disabledMessage('OpenPGP');
        polled = false;
        cardInfo = null;
        update();
        return;
      }
      disabledMessage = null;

      await _client.prepare();
      cardInfo = await _client.readCardInfo();
      polled = true;
      update();
    });
  }

  Future<void> changeUserPin(String oldPin, String newPin) async {
    log.t('Call OpenPgpController.changeUserPin');
    await _runOperation(() => _client.changeUserPin(oldPin, newPin));
  }

  Future<void> changeAdminPin(String oldPin, String newPin) async {
    log.t('Call OpenPgpController.changeAdminPin');
    await _runOperation(() => _client.changeAdminPin(oldPin, newPin));
  }

  Future<void> unblockUserPinWithAdmin(String adminPin, String newPin) async {
    log.t('Call OpenPgpController.unblockUserPinWithAdmin');
    await _runOperation(
      () => _client.unblockUserPinWithAdmin(adminPin, newPin),
    );
  }

  Future<void> unblockUserPinWithResetCode(
    String resetCode,
    String newPin,
  ) async {
    log.t('Call OpenPgpController.unblockUserPinWithResetCode');
    await _runOperation(
      () => _client.unblockUserPinWithResetCode(resetCode, newPin),
    );
  }

  Future<void> setResetCode(String adminPin, String resetCode) async {
    log.t('Call OpenPgpController.setResetCode');
    await _runOperation(() => _client.setResetCode(adminPin, resetCode));
  }

  Future<void> setPinRetries(
    String adminPin,
    int userRetries,
    int resetRetries,
    int adminRetries,
  ) async {
    log.t('Call OpenPgpController.setPinRetries');
    if (!supportsPinRetryConfig) {
      return;
    }
    await _runOperation(
      () => _client.setPinRetries(
        adminPin,
        userRetries,
        resetRetries,
        adminRetries,
      ),
    );
  }

  Future<void> setSignaturePinPolicy(
    String adminPin,
    bool verifyForEverySignature,
  ) async {
    log.t('Call OpenPgpController.setSignaturePinPolicy');
    await _runOperation(
      () => _client.setSignaturePinPolicy(adminPin, verifyForEverySignature),
    );
  }

  Future<void> setTouchPolicy(
    OpenPgpKeyType keyType,
    OpenPgpTouchPolicy policy,
    String adminPin,
  ) async {
    log.t('Call OpenPgpController.setTouchPolicy');
    await _runOperation(
      () => _client.setTouchPolicy(keyType, policy, adminPin),
      successMessage: () => S.of(Get.context!).openpgpUifChanged,
    );
  }

  Future<void> setTouchCacheTime(String adminPin, int seconds) async {
    log.t('Call OpenPgpController.setTouchCacheTime');
    await _runOperation(() => _client.setTouchCacheTime(adminPin, seconds));
  }

  Future<void> _runOperation(
    Future<bool> Function() operation, {
    String Function()? successMessage,
  }) async {
    await SmartCard.process((String sn) async {
      await _client.prepare();
      final ok = await operation();
      if (!ok) {
        Prompts.promptPinFailureResult(_client.lastStatusWord ?? '');
        return;
      }
      Navigator.pop(Get.context!);
      Prompts.showPrompt(
        successMessage?.call() ?? S.of(Get.context!).successfullyChanged,
        ContentThemeColor.success,
        forceSnackBar: true,
      );
      await refreshAfterWrite(() async {
        cardInfo = await _client.readCardInfo();
        update();
      });
    });
  }
}
