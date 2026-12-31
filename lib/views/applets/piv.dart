import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:canokey_console/controller/applets/piv/piv_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/app_loader_overlay.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';
import 'package:canokey_console/helper/utils/piv_pin_retries.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/helper/utils/serial_number.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/applet_disabled_screen.dart';
import 'package:canokey_console/helper/widgets/field_validator.dart';
import 'package:canokey_console/helper/widgets/form_validator.dart';
import 'package:canokey_console/helper/widgets/input_pin_dialog.dart';
import 'package:canokey_console/helper/widgets/keyboard_safe_dialog.dart';
import 'package:canokey_console/helper/widgets/poll_canokey_screen.dart';
import 'package:canokey_console/helper/widgets/responsive_grid.dart';
import 'package:canokey_console/helper/widgets/spacing.dart';
import 'package:canokey_console/helper/widgets/validators.dart';
import 'package:canokey_console/models/piv.dart';
import 'package:canokey_console/models/piv_self_sign_options.dart';
import 'package:canokey_console/models/piv_slot_review.dart';
import 'package:canokey_console/src/rust/api/crypto.dart';
import 'package:canokey_console/src/rust/api/piv_crypto.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_certificate_extensions.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_macos_setup_dialog.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_management_key_authentication.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_pin_management_card.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_provisioning.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_slot_list_item.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_slot_manager.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_surface.dart';
import 'package:canokey_console/views/layout/layout.dart';
import 'package:convert/convert.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

class PivPage extends StatefulWidget {
  const PivPage({super.key});

  @override
  State<PivPage> createState() => _PivPageState();
}

class _PivPageState extends State<PivPage> with SingleTickerProviderStateMixin {
  final PivController controller = Get.put(PivController());

  Future<bool> _savePivFile({
    required String name,
    required String extension,
    required List<int> bytes,
    MimeType mimeType = MimeType.other,
    bool shareOnMobile = true,
  }) async {
    controller.log.t('Call _PivPageState._savePivFile');
    final l10n = S.of(context);
    try {
      final fileBytes = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
      if (shareOnMobile && isMobile()) {
        final box = context.findRenderObject() as RenderBox?;
        final result = await SharePlus.instance.share(
          ShareParams(
            files: [XFile.fromData(fileBytes, mimeType: mimeType.type)],
            fileNameOverrides: ['$name.$extension'],
            sharePositionOrigin: box == null
                ? null
                : box.localToGlobal(Offset.zero) & box.size,
          ),
        );
        return result.status == ShareResultStatus.success;
      }
      final path = await FileSaver.instance.saveAs(
        name: name,
        bytes: fileBytes,
        fileExtension: extension,
        mimeType: mimeType,
      );
      if (path == null || path.isEmpty) {
        return false;
      }
      if (path == 'Failed to save file') {
        Prompts.showPrompt(l10n.fileSaveFailed, PromptType.danger);
        return false;
      }
      Prompts.showPrompt(l10n.fileSaved, PromptType.success);
      return true;
    } catch (e) {
      Prompts.showPrompt(l10n.fileSaveFailedWithError(e), PromptType.danger);
      return false;
    }
  }

  String _sha256Fingerprint(List<int> bytes) {
    final digest = sha256Digest(data: bytes);
    return digest
        .map((byte) => byte.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join(':');
  }

  String _certificatePem(List<int> bytes) => _pem('CERTIFICATE', bytes);

  String _pem(String label, List<int> bytes) {
    final encoded = base64.encode(bytes);
    final lines = <String>[];
    for (var offset = 0; offset < encoded.length; offset += 64) {
      lines.add(
        encoded.substring(offset, (offset + 64).clamp(0, encoded.length)),
      );
    }
    return '-----BEGIN $label-----\n${lines.join('\n')}\n'
        '-----END $label-----';
  }

  String _formatBytes(int bytes) {
    if (bytes >= 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KiB';
    }
    return '$bytes B';
  }

  String _algorithmLabel(AlgorithmType algorithm) {
    return algorithm.label;
  }

  String _slotUsageHint(String slotNumber, AlgorithmType algorithm) {
    final base = switch (slotNumber) {
      '9A' => S.of(context).pivSlotAuthenticationHint,
      '9C' => S.of(context).pivSlotSignatureHint,
      '9D' => S.of(context).pivSlotKeyManagementHint,
      '9E' => S.of(context).pivSlotCardAuthenticationHint,
      _ => S.of(context).pivSlotRetiredHint,
    };
    if (algorithm.isKeyAgreement) {
      return '$base ${S.of(context).pivX25519CertificateDisabled}';
    }
    if (algorithm.isMlKem) {
      return '$base ${S.of(context).pivPostQuantumCertificateGenerationDisabled}';
    }
    if (algorithm == AlgorithmType.ed25519 ||
        algorithm == AlgorithmType.ed448 ||
        algorithm == AlgorithmType.sm2) {
      return '$base ${S.of(context).pivExtendedAlgorithmCompatibilityWarning}';
    }
    return base;
  }

  AlgorithmType? _selectedImportAlgorithm(PivPrivateKeyData? privateKey) =>
      privateKey == null ? null : AlgorithmType.fromValue(privateKey.algorithm);

  bool _certificateMatchesPrivateKey({
    required Uint8List certBytes,
    required PivPrivateKeyData privateKey,
  }) {
    final certificate = parseX509CertFromDer(der: certBytes);
    return listEquals(
      privateKey.subjectPublicKeyInfo,
      certificate.subjectPublicKeyInfo,
    );
  }

  String _certificateKeySummary(X509CertData cert) {
    final algorithm = cert.publicKeyAlgorithmName;
    final size = cert.publicKeySize;
    if (size == BigInt.zero) {
      return algorithm;
    }
    return '$algorithm, $size bits';
  }

  bool _slotHasKey(String slotNumber) {
    return controller.slots[int.parse(slotNumber, radix: 16)] != null;
  }

  bool _slotHasCertificate(String slotNumber) {
    return controller.hasCertificate(int.parse(slotNumber, radix: 16));
  }

  String _slotTitle(String slot) {
    final s = S.of(context);
    return pivSlotDisplayName(switch (slot) {
      '9A' => s.pivAuthentication,
      '9C' => s.pivSignature,
      '9D' => s.pivKeyManagement,
      '9E' => s.pivCardAuthentication,
      _ => s.pivRetiredSlot(int.parse(slot, radix: 16) - 0x81),
    });
  }

  String? get _algorithmLimit {
    final config = controller.algorithmExtensionConfig;
    if (controller.firmwareVersion.major == 4 && !config.hasFullV4Map) {
      return S.of(context).pivLimitedMap;
    }
    if (!config.enabled) {
      return S.of(context).pivNoExtensions;
    }
    return null;
  }

  Future<bool> _confirmChanges(PivChangeSummary summary) async {
    if (!summary.destructive) return true;
    final s = S.of(context);
    final bytes = summary.review.certificate;
    return await AppDialog.show<bool>(
          Theme(
            data: Theme.of(context).copyWith(
              colorScheme: Theme.of(context).colorScheme
                  .copyWith(error: PivStyle.danger(context)),
            ),
            child: AppDialogSurface(
              child: SizedBox(
                width: AppDialogWidth.medium,
                child: AppDialogLayout(
                  header: AppDialogHeader(title: s.pivReviewChanges),
                  body: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        summary,
                        if (summary.replacesCert && bytes != null)
                          TextButton.icon(
                            icon: const Icon(Icons.download),
                            onPressed: () => _showExportDialog(bytes),
                            label: Text(s.pivExportCertificate),
                          ),
                      ],
                    ),
                  ),
                  actions: [
                    AppDialogAction(
                      label: s.cancel,
                      secondary: true,
                      onPressed: () => Get.back(result: false),
                    ),
                    AppDialogAction(
                      label: summary.action(s),
                      destructive: true,
                      onPressed: () => Get.back(result: true),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ) ??
        false;
  }

  Future<T?> _submitSlot<T>(
    PivSlotReview review,
    Future<T?> Function() write,
    String failure, {
    String? success,
    bool mutates = true,
  }) async {
    final s = S.of(context);
    T? result;
    var entered = false;
    bool completed() => result != null && result != false;
    review.stage = PivWriteStage.beforeWrite;
    AppLoaderOverlay.show();
    try {
      await SmartCard.processSequence(() async {
        entered = true;
        result = await write();
        if (completed() && mutates) await controller.refreshAfterMutation();
      });
    } catch (_) {
      if (!entered) rethrow;
      if (completed() && mutates) controller.markDataStale();
    } finally {
      AppLoaderOverlay.hide();
    }
    if (!mounted || !entered) return null;
    if (completed()) {
      Navigator.pop(Get.context!);
      if (mutates && controller.dataRefreshFailed) {
        Prompts.showPrompt(s.pivDoneRefresh, PromptType.warning);
      } else if (success != null) {
        Prompts.showPrompt(success, PromptType.success);
      }
      return result;
    }
    if (review.stage == PivWriteStage.cardChanged) {
      Prompts.showCardChanged();
      return null;
    }
    if (review.stage == PivWriteStage.beforeWrite) {
      Prompts.showPrompt(
        mutates ? '$failure  ${s.pivNothingWritten}' : failure,
        PromptType.danger,
      );
      return null;
    }
    controller.markDataStale();
    Navigator.pop(Get.context!);
    final message = switch (review.stage) {
      PivWriteStage.changed => s.pivStateChanged,
      PivWriteStage.keyWritten => s.pivKeyPartial,
      PivWriteStage.keyWrittenCertificatePending => s.pivCertPending,
      _ => s.pivWriteUnknown,
    };
    final check = await AppDialog.show<bool>(
      AppConfirmationDialog(
        title: '${review.slot} · ${_slotTitle(review.slot)}',
        message: message,
        confirmLabel: s.pivCheckAgain,
      ),
    );
    if (check == true && mounted) {
      var checked = false;
      AppLoaderOverlay.show();
      try {
        checked = await controller.reconcileSlot(review);
      } catch (_) {
        controller.markDataStale();
      } finally {
        AppLoaderOverlay.hide();
      }
      if (checked && mounted) {
        await _showSlotDetailDialog(
          _slotTitle(review.slot),
          review.slot,
          null,
          previous: review,
        );
      } else {
        Prompts.showPrompt(s.pivDataRefreshIncomplete, PromptType.warning);
      }
    }
    return null;
  }

  bool get _canResetRetries =>
      controller.supportsPinRetryConfig &&
      !controller.pinOnlyMode &&
      controller.pinRetriesRemaining != 0;
  Widget _recoveryNotice() {
    final s = S.of(context);
    final locked = controller.pinRetriesRemaining == 0;
    final recoverable = controller.pukInfo?.remainingCount != 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        decoration: BoxDecoration(
          color: locked
              ? Theme.of(context).colorScheme.errorContainer
              : Theme.of(context).colorScheme.attentionSoft,
          borderRadius: ConsoleStyle.control,
        ),
        padding: const EdgeInsets.all(14),
        child: Wrap(
          spacing: 16,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              !locked
                  ? s.pivLastTry
                  : recoverable
                  ? s.pivRecovery
                  : s.pivNoRecovery,
              style: PivStyle.text(context, 14, bold: true).copyWith(
                color: locked
                    ? PivStyle.danger(context)
                    : Theme.of(context).colorScheme.attention,
              ),
            ),
            if (locked && recoverable)
              PivButton(
                width: null,
                label: s.pivUnblockPin,
                onPressed: () => _showChangePinDialog(
                  title: s.pivUnblockPin,
                  oldValueLabel: s.pivOldPUK,
                  newValueLabel: s.newPin,
                  prompt: s.pivUnblockPinPrompt,
                  validators: [LengthValidator(min: 6, max: 8)],
                  handler: controller.unblockPin,
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showMacSetup() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PivMacOsSetupDialog(controller: controller),
    );
  }

  Widget _macSetupButton() => PivButton(
    label: S.of(context).pivMacSetupTitle,
    icon: Icons.desktop_mac_outlined,
    primary: false,
    compact: true,
    width: null,
    onPressed: _showMacSetup,
  );

  @override
  Widget build(BuildContext context) =>
      GetBuilder(init: controller, builder: (_) => _buildLayout(context));

  Widget _buildLayout(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    // On Web, Flutter maps the browser host OS to the same target platform.
    final mac = defaultTargetPlatform == TargetPlatform.macOS;
    // The toolbar shares its width with the sidebar, title and advanced menu.
    final setupInToolbar =
        mac && width >= 768 && MediaQuery.textScalerOf(context).scale(13) <= 16;
    final showSlots =
        controller.hasLoadedData &&
        controller.disabledMessage == null &&
        !controller.hasPendingManagementKeyChange;
    final slotWidth = MediaQuery.textScalerOf(context).scale(14) > 18
        ? PageWidth.standard
        : PageWidth.professional;
    return Layout(
      pageWidth: showSlots ? slotWidth : PageWidth.status,
      title: S.of(context).pivPageTitle,

      onRefresh: controller.refreshData,
      topActions: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (setupInToolbar && showSlots) ...[
            _macSetupButton(),
            const SizedBox(width: 12),
          ],
          if (controller.hasLoadedData &&
              (controller.canConfigureAlgorithmIds || _canResetRetries))
            PopupMenuButton<String>(
              tooltip: S.of(context).pivAdvanced,
              icon: Icon(
                LucideIcons.settings,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              itemBuilder: (context) => [
                PopupMenuItem(
                  enabled: false,
                  child: Text(S.of(context).pivAdvanced),
                ),
                if (controller.canConfigureAlgorithmIds)
                  PopupMenuItem(
                    value: 'algorithms',
                    child: Text(S.of(context).pivAlgorithmIds),
                  ),
                if (_canResetRetries)
                  PopupMenuItem(
                    value: 'retries',
                    child: Text(S.of(context).pivSetPinPukRetries),
                  ),
              ],
              onSelected: (value) {
                if (value == 'algorithms' &&
                    controller.canConfigureAlgorithmIds) {
                  _showAlgorithmExtensionConfigDialog();
                }
                if (value == 'retries' && _canResetRetries) {
                  _showSetPinRetriesDialog();
                }
              },
            ),
          if (controller.disabledMessage == null &&
              controller.hasLoadedData &&
              (isWeb() || isIOSApp() || controller.dataRefreshFailed))
            IconButton(
              tooltip: S.of(context).refresh,
              onPressed: controller.refreshData,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              icon: Icon(LucideIcons.refreshCw),
            ),
        ],
      ),
      child: _buildBody(mac, setupInToolbar),
    );
  }

  Widget _buildBody(bool mac, bool setupInToolbar) {
    if (controller.disabledMessage != null) {
      return AppletDisabledScreen(
        message: controller.disabledMessage!,
        onRead: controller.refreshData,
      );
    }
    if (controller.hasPendingManagementKeyChange) {
      return Padding(
        padding: Spacing.all(24),
        child: Card(
          child: Padding(
            padding: Spacing.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _managementKeyChangeMessage(
                    controller.pendingManagementKeyResult!,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _showChangeManagementKeyDialog,
                  child: Text(S.of(context).pivContinueManagementKeyChange),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (!controller.hasLoadedData) {
      return PollCanoKeyScreen(
        previouslyRead: controller.sourceSerial != null,
        onRead: controller.refreshData,
        allowRetry: controller.dataRefreshFailed,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (controller.dataRefreshFailed)
          Padding(
            padding: Spacing.all(16),
            child: Text(S.of(context).pivDataRefreshIncomplete),
          ),
        if ((controller.pinRetriesRemaining ?? 2) <= 1) _recoveryNotice(),
        PivSlotManager(
          key: ValueKey(controller.sourceSerial),
          certificates: controller.certificates,
          supportsTouch: controller.supportsTouch,
          credentialSettings: PivPinManagementCard(
            supportsTouch: controller.supportsTouch,
            pinInfo: controller.pinInfo,
            pinRetriesRemaining: controller.pinRetriesRemaining,
            pukInfo: controller.pukInfo,
            managementKeyAlgorithm: controller.managementKeyAlgorithm,
            managementKeyTouchPolicy: controller.managementKeyTouchPolicy,
            pinOnlyMode: controller.pinOnlyMode,
            supportsPinOnlyMode: controller.supportsPinOnlyMode,
            onChangePin: () => _showChangePinDialog(
              title: S.of(context).changePin,
              oldValueLabel: S.of(context).oldPin,
              newValueLabel: S.of(context).newPin,
              prompt: S.of(context).changePinPrompt(6, 8),
              validators: [LengthValidator(min: 6, max: 8)],
              handler: controller.changePin,
            ),
            onChangePuk: () => _showChangePinDialog(
              title: S.of(context).pivChangePUK,
              oldValueLabel: S.of(context).pivOldPUK,
              newValueLabel: S.of(context).pivNewPUK,
              prompt: S.of(context).pivChangePUKPrompt(6, 8),
              validators: [LengthValidator(min: 6, max: 8)],
              handler: controller.changePUK,
            ),
            onChangeManagementKey: _showChangeManagementKeyDialog,

            onTogglePinOnlyMode: controller.pinOnlyMode
                ? _showDisablePinOnlyDialog
                : _showEnablePinOnlyDialog,
          ),
          slots: controller.slots,
          certificateAlgorithms: controller.certificates.map(
            (slot, cert) => MapEntry(slot, _certificateKeySummary(cert)),
          ),
          keyMetadataSupported: controller.supportsMetadata,
          retiredSlots: _retiredSlots(),
          hasCertificate: controller.hasCertificate,
          onOpenSlot: _showSlotDetailDialog,
          onImportSlot: (slot) async {
            if (await _loadSlotDetails(int.parse(slot, radix: 16)) && mounted) {
              _showImportDialog(slot);
            }
          },
          onGenerateSlot: (slot) async {
            if (await _loadSlotDetails(int.parse(slot, radix: 16)) && mounted) {
              _showGenerateDialog(slot, selfSigned: true);
            }
          },
          onExportSlot: _exportSlotCertificate,
        ),
        if (mac && !setupInToolbar) ...[
          const SizedBox(height: 16),
          _macSetupButton(),
        ],
      ],
    );
  }

  void _showChangePinDialog({
    required String title,
    required String oldValueLabel,
    required String newValueLabel,
    required String prompt,
    List<FieldValidatorRule> validators = const [],
    required Future<void> Function(String, String) handler,
  }) {
    controller.log.t('Call _PivPageState._showChangePinDialog');
    RxBool showOldPin = false.obs;
    RxBool showNewPin = false.obs;
    FormValidator validator = FormValidator();
    validator.addField(
      'old',
      required: true,
      controller: TextEditingController(),
      validators: validators,
    );
    validator.addField(
      'new',
      required: true,
      controller: TextEditingController(),
      validators: validators,
    );

    AppDialog.show(
      KeyboardSafeDialog(
        managesOwnScrolling: true,
        child: SizedBox(
          width: AppDialogWidth.compact,
          child: AppDialogColumn(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppDialogHeader(title: title),
              Padding(
                padding: Spacing.all(24),
                child: Form(
                  key: validator.formKey,
                  child: Column(
                    children: [
                      Text(
                        prompt,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      Spacing.height(16),
                      Obx(
                        () => TextFormField(
                          autofocus: true,
                          onTap: SmartCard.eject,
                          obscureText: !showOldPin.value,
                          controller: validator.getController('old'),
                          validator: validator.getValidator('old'),
                          decoration: InputDecoration(
                            labelText: oldValueLabel,
                            suffixIcon: SecretVisibilityButton(
                              visible: showOldPin.value,
                              onPressed: () =>
                                  showOldPin.value = !showOldPin.value,
                            ),
                          ),
                        ),
                      ),
                      Spacing.height(16),
                      Obx(
                        () => TextFormField(
                          onTap: SmartCard.eject,
                          obscureText: !showNewPin.value,
                          controller: validator.getController('new'),
                          validator: validator.getValidator('new'),
                          decoration: InputDecoration(
                            labelText: newValueLabel,
                            suffixIcon: SecretVisibilityButton(
                              visible: showNewPin.value,
                              onPressed: () =>
                                  showNewPin.value = !showNewPin.value,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              AppDialogActions(
                children: [
                  AppDialogAction(
                    label: S.of(Get.context!).cancel,
                    onPressed: () => Navigator.pop(Get.context!),
                    secondary: true,
                    destructive: false,
                  ),
                  AppDialogAction(
                    label: S.of(Get.context!).save,
                    onPressed: () async {
                      if (validator.validateForm()) {
                        await handler(
                          validator.getController('old')!.text,
                          validator.getController('new')!.text,
                        );
                      }
                    },
                    secondary: false,
                    destructive: false,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _secretField(
    FormValidator validator,
    String field,
    String label, {
    bool readOnly = false,
  }) {
    var hidden = true;
    return StatefulBuilder(
      builder: (context, setVisible) => TextFormField(
        onTap: SmartCard.eject,
        obscureText: hidden,
        autocorrect: false,
        enableSuggestions: false,
        readOnly: readOnly,
        controller: validator.getController(field),
        validator: readOnly ? null : validator.getValidator(field),
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: IconButton(
            tooltip: hidden
                ? S.of(context).pivShowKey
                : S.of(context).pivHideKey,
            icon: Icon(
              hidden
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
            ),
            onPressed: () => setVisible(() => hidden = !hidden),
          ),
        ),
      ),
    );
  }

  Widget _buildManagementKeyField(
    FormValidator validator,
    String field, {
    String? label,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _secretField(validator, field, label ?? S.of(context).pivManagementKey),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: () => validator.getController(field)!.text =
              '010203040506070801020304050607080102030405060708',
          child: Text(S.of(context).pivUseDefaultManagementKey),
        ),
      ),
    ],
  );
  bool _validateManagementKeyInput(
    FormValidator validator,
    String field,
    bool usePinOnly,
  ) {
    if (usePinOnly) {
      return true;
    }
    final value = validator.getController(field)!.text;
    if (value.length != 48 || !RegExp(r'^[0-9a-fA-F]+$').hasMatch(value)) {
      Prompts.showPrompt(
        '${S.of(context).pivManagementKey}: ${S.of(context).validationHexString}',
        PromptType.danger,
      );
      return false;
    }
    return true;
  }

  Widget _authPinField(FormValidator validator) => TextFormField(
    key: const ValueKey('management-auth-pin'),
    onTap: SmartCard.eject,
    obscureText: true,
    controller: validator.getController('pin'),
    validator: validator.getValidator('pin'),
    decoration: InputDecoration(labelText: 'PIN'),
  );

  Widget _buildManagementKeyAuthentication({
    required FormValidator validator,
    required String keyField,
    required bool usePinOnly,
    required ValueChanged<bool> onChanged,
    bool requiresPin = false,
    String? keyLabel,
  }) {
    return PivManagementKeyAuthentication(
      pinProtected: controller.pinOnlyMode,
      usePinOnly: usePinOnly,
      onChanged: onChanged,
      pinField: _authPinField(validator),
      managementKeyField: _buildManagementKeyField(
        validator,
        keyField,
        label: keyLabel,
      ),
      requiresPin: requiresPin,
    );
  }

  void _showAlgorithmExtensionConfigDialog() {
    controller.log.t('Call _PivPageState._showAlgorithmExtensionConfigDialog');
    final config = controller.algorithmExtensionConfig;
    bool enabled = config.enabled;
    bool usePinOnly = controller.pinOnlyMode;
    final validator = FormValidator();
    validator.addField(
      'pin',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(min: 6, max: 8)],
    );
    validator.addField(
      'managementKey',
      required: !usePinOnly,
      controller: TextEditingController(),
      validators: [
        LengthValidator(exact: 48, required: !usePinOnly),
        HexStringValidator(required: !usePinOnly),
      ],
    );

    final ids = config.extensionIds;
    for (final entry in ids.entries) {
      validator.addField(
        entry.key.name,
        required: true,
        controller: TextEditingController(text: entry.value.toString()),
        validators: [IntValidator(min: 0, max: 255)],
      );
    }

    int idValue(String name) =>
        int.parse(validator.getController(name)!.text.trim());

    AppDialog.show(
      AppDialogSurface(
        child: StatefulBuilder(
          builder: (context, setDialogState) => SizedBox(
            width: AppDialogWidth.medium,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppDialogHeader(title: S.of(context).pivAlgorithmIdsTitle),
                Flexible(
                  child: SingleChildScrollView(
                    padding: Spacing.all(24),
                    child: Form(
                      key: validator.formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildAlgorithmIdWarning(),
                          Spacing.height(16),
                          AppDialogCheckbox(
                            value: enabled,
                            onChanged: (value) => setDialogState(
                              () => enabled = value ?? enabled,
                            ),
                            title: Text(S.of(context).enabled),
                            subtitle: Text(S.of(context).pivAlgorithmIdsPrompt),
                          ),
                          Spacing.height(12),
                          _buildManagementKeyAuthentication(
                            validator: validator,
                            keyField: 'managementKey',
                            usePinOnly: usePinOnly,
                            onChanged: (value) =>
                                setDialogState(() => usePinOnly = value),
                          ),
                          Spacing.height(18),
                          Wrap(
                            runSpacing: 12,
                            spacing: 12,
                            children: [
                              for (final algorithm in ids.keys)
                                _buildAlgorithmIdField(
                                  validator,
                                  algorithm.name,
                                  switch (algorithm) {
                                    AlgorithmType.eccp521 => 'SECP521R1',
                                    AlgorithmType.ed448 => algorithm.label,
                                    _
                                        when algorithm.isMlDsa ||
                                            algorithm.isMlKem =>
                                      algorithm.label,
                                    _ => algorithm.name.toUpperCase(),
                                  },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                AppDialogActions(
                  children: [
                    AppDialogAction(
                      label: S.of(context).cancel,
                      onPressed: () => Get.back(),
                      secondary: true,
                      destructive: false,
                    ),
                    AppDialogAction(
                      label: S.of(context).save,
                      onPressed: () async {
                        if (!validator.validateForm(clear: true)) return;
                        final newConfig = PivAlgorithmExtensionConfig.decode([
                          enabled ? 1 : 0,
                          for (final algorithm in ids.keys)
                            idValue(algorithm.name),
                        ]);
                        final invalid = newConfig.invalidIds;
                        if (invalid.isNotEmpty) {
                          for (final algorithm in ids.keys) {
                            final field = algorithm.name;
                            if (invalid.contains(idValue(field))) {
                              validator.addError(
                                field,
                                S.current.pivInvalidAlgorithmId,
                              );
                            }
                          }
                          validator.validateForm();
                          return;
                        }
                        if (!_validateManagementKeyInput(
                          validator,
                          'managementKey',
                          usePinOnly,
                        )) {
                          return;
                        }
                        final successMessage = S
                            .of(context)
                            .successfullyChanged;
                        AppLoaderOverlay.show();
                        try {
                          await SmartCard.processSequence(() async {
                            final ok = await controller
                                .changeAlgorithmExtensionConfigAuthenticated(
                                  config: newConfig,
                                  pin: validator.getController('pin')!.text,
                                  managementKey: validator
                                      .getController('managementKey')!
                                      .text,
                                  usePinOnly: usePinOnly,
                                );
                            if (!ok) {
                              Prompts.showPrompt(
                                S.current.pivAlgorithmIdsUpdateFailed,
                                PromptType.danger,
                              );
                              return;
                            }
                            await controller.refreshAfterMutation();
                            Prompts.showPrompt(
                              successMessage,
                              PromptType.success,
                            );
                            Get.back();
                          });
                        } finally {
                          AppLoaderOverlay.hide();
                        }
                      },
                      secondary: false,
                      destructive: false,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAlgorithmIdField(
    FormValidator validator,
    String field,
    String label,
  ) {
    return SizedBox(
      width: 150,
      child: TextFormField(
        onTap: SmartCard.eject,
        controller: validator.getController(field),
        validator: validator.getValidator(field),
        decoration: InputDecoration(errorMaxLines: 3, labelText: label),
      ),
    );
  }

  Widget _buildAlgorithmIdWarning() {
    final warningColor = Theme.of(context).colorScheme.attention;
    return Container(
      width: double.infinity,
      padding: Spacing.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.attentionSoft,
        borderRadius: ConsoleStyle.control,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.shieldAlert, color: warningColor, size: 22),
          Spacing.width(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  S.of(context).pivModifyWithCaution,
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    fontWeight: FontWeight.w700,
                    color: warningColor,
                  ),
                ),
                Spacing.height(4),
                Text(
                  S.of(context).pivAlgorithmIdsWarning,
                  style: Theme.of(context).textTheme.bodySmall!
                      .copyWith(color: Theme.of(context).colorScheme.onSurface),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showSetPinRetriesDialog() {
    controller.log.t('Call _PivPageState._showSetPinRetriesDialog');
    bool usePinOnly = controller.pinOnlyMode;
    FormValidator validator = FormValidator();
    validator.addField(
      'pin',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(min: 6, max: 8)],
    );
    validator.addField(
      'managementKey',
      required: !usePinOnly,
      controller: TextEditingController(),
      validators: [
        LengthValidator(exact: 48, required: !usePinOnly),
        HexStringValidator(required: !usePinOnly),
      ],
    );
    validator.addField(
      'pinRetries',
      required: true,
      controller: TextEditingController(
        text: (controller.pinInfo?.retriesCount ?? 3).toString(),
      ),
      validators: [IntValidator(min: 1, max: 15)],
    );
    validator.addField(
      'pukRetries',
      required: true,
      controller: TextEditingController(
        text: (controller.pukInfo?.retriesCount ?? 3).toString(),
      ),
      validators: [IntValidator(min: 1, max: 15)],
    );

    AppDialog.show(
      KeyboardSafeDialog(
        managesOwnScrolling: true,
        child: StatefulBuilder(
          builder: (context, setDialogState) => SizedBox(
            width: AppDialogWidth.medium,
            child: AppDialogColumn(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppDialogHeader(title: S.of(context).pivSetPinPukRetries),
                Padding(
                  padding: Spacing.all(24),
                  child: Form(
                    key: validator.formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          S.of(context).pivSetPinPukRetriesPrompt,
                          style: Theme.of(context).textTheme.bodySmall!
                              .copyWith(
                                color: Theme.of(context).colorScheme.error,
                              ),
                        ),
                        Spacing.height(16),
                        _buildManagementKeyAuthentication(
                          validator: validator,
                          keyField: 'managementKey',
                          usePinOnly: usePinOnly,
                          onChanged: (value) =>
                              setDialogState(() => usePinOnly = value),
                          requiresPin: true,
                        ),
                        Spacing.height(16),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: validator.getController(
                                  'pinRetries',
                                ),
                                validator: validator.getValidator('pinRetries'),
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: S.of(context).pivPinRetries,
                                ),
                              ),
                            ),
                            Spacing.width(16),
                            Expanded(
                              child: TextFormField(
                                controller: validator.getController(
                                  'pukRetries',
                                ),
                                validator: validator.getValidator('pukRetries'),
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: S.of(context).pivPukRetries,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                AppDialogActions(
                  children: [
                    AppDialogAction(
                      label: S.of(context).cancel,
                      onPressed: () => Get.back(),
                      secondary: true,
                      destructive: false,
                    ),
                    AppDialogAction(
                      label: S.of(context).pivRetryReset,
                      onPressed: () async {
                        if (!validator.validateForm()) return;
                        if (!_validateManagementKeyInput(
                          validator,
                          'managementKey',
                          usePinOnly,
                        )) {
                          return;
                        }
                        AppLoaderOverlay.show();
                        try {
                          await SmartCard.processSequence(() async {
                            final result = await controller.setPinRetries(
                              validator.getController('pin')!.text,
                              validator.getController('managementKey')!.text,
                              int.parse(
                                validator.getController('pinRetries')!.text,
                              ),
                              int.parse(
                                validator.getController('pukRetries')!.text,
                              ),
                              usePinOnly,
                            );
                            if (result == PivPinRetryResetResult.failed) {
                              Prompts.showPrompt(
                                S.current.pivSetRetriesFailed,
                                PromptType.danger,
                              );
                              return;
                            }
                            await controller.refreshAfterMutation();
                            final metadataFailed =
                                result ==
                                PivPinRetryResetResult.metadataUpdateFailed;
                            Prompts.showPrompt(
                              metadataFailed
                                  ? S.current.pivSetRetriesMetadataFailed
                                  : S.current.pivSetRetriesSuccess,
                              metadataFailed
                                  ? PromptType.warning
                                  : PromptType.success,
                            );
                            Get.back();
                          });
                        } finally {
                          AppLoaderOverlay.hide();
                        }
                      },
                      secondary: false,
                      destructive: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showEnablePinOnlyDialog() {
    controller.log.t('Call _PivPageState._showEnablePinOnlyDialog');
    FormValidator validator = FormValidator();
    validator.addField(
      'pin',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(min: 6, max: 8)],
    );
    validator.addField(
      'managementKey',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(exact: 48), HexStringValidator()],
    );

    AppDialog.show(
      KeyboardSafeDialog(
        managesOwnScrolling: true,
        child: SizedBox(
          width: AppDialogWidth.medium,
          child: AppDialogColumn(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppDialogHeader(
                title: S.of(context).pivEnablePinProtectedManagementKey,
              ),
              Padding(
                padding: Spacing.all(24),
                child: Form(
                  key: validator.formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        S.of(context).pivEnablePinProtectedManagementKeyPrompt,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Spacing.height(12),
                      Text(
                        S.of(context).pivPrintedDataWarning,
                        style: Theme.of(context).textTheme.bodySmall!.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      Spacing.height(16),
                      _buildManagementKeyAuthentication(
                        validator: validator,
                        keyField: 'managementKey',
                        usePinOnly: false,
                        onChanged: (_) {},
                        requiresPin: true,
                        keyLabel: S.of(context).pivOldManagementKey,
                      ),
                    ],
                  ),
                ),
              ),
              AppDialogActions(
                children: [
                  AppDialogAction(
                    label: S.of(context).cancel,
                    onPressed: () => Get.back(),
                    secondary: true,
                    destructive: false,
                  ),
                  AppDialogAction(
                    label: S.of(context).enable,
                    onPressed: () async {
                      if (!validator.validateForm()) return;
                      AppLoaderOverlay.show();
                      try {
                        await SmartCard.processSequence(() async {
                          final ok = await controller.enablePinOnlyMode(
                            validator.getController('pin')!.text,
                            validator.getController('managementKey')!.text,
                          );
                          if (!ok) {
                            Prompts.showPrompt(
                              S
                                  .current
                                  .pivEnablePinProtectedManagementKeyFailed,
                              PromptType.danger,
                            );
                            return;
                          }
                          await controller.refreshAfterMutation();
                          Prompts.showPrompt(
                            S.current.pivEnablePinProtectedManagementKeySuccess,
                            PromptType.success,
                          );
                          Get.back();
                        });
                      } finally {
                        AppLoaderOverlay.hide();
                      }
                    },
                    secondary: false,
                    destructive: false,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDisablePinOnlyDialog() {
    controller.log.t('Call _PivPageState._showDisablePinOnlyDialog');
    bool usePinOnly = controller.pinOnlyMode;
    FormValidator validator = FormValidator();
    validator.addField(
      'pin',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(min: 6, max: 8)],
    );
    validator.addField(
      'currentManagementKey',
      required: !usePinOnly,
      controller: TextEditingController(),
      validators: [
        LengthValidator(exact: 48, required: !usePinOnly),
        HexStringValidator(required: !usePinOnly),
      ],
    );
    validator.addField(
      'newManagementKey',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(exact: 48), HexStringValidator()],
    );

    AppDialog.show(
      KeyboardSafeDialog(
        managesOwnScrolling: true,
        child: StatefulBuilder(
          builder: (context, setDialogState) => SizedBox(
            width: AppDialogWidth.medium,
            child: AppDialogColumn(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppDialogHeader(
                  title: S.of(context).pivDisablePinProtectedManagementKey,
                ),
                Padding(
                  padding: Spacing.all(24),
                  child: Form(
                    key: validator.formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          S
                              .of(context)
                              .pivDisablePinProtectedManagementKeyPrompt,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Spacing.height(16),
                        _buildManagementKeyAuthentication(
                          validator: validator,
                          keyField: 'currentManagementKey',
                          usePinOnly: usePinOnly,
                          onChanged: (value) =>
                              setDialogState(() => usePinOnly = value),
                          keyLabel: S.of(context).pivOldManagementKey,
                        ),
                        Spacing.height(16),
                        const Divider(height: 1),
                        Spacing.height(16),
                        _secretField(
                          validator,
                          'newManagementKey',
                          S.of(context).pivNewManagementKey,
                          readOnly: controller.hasPendingManagementKeyChange,
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton(
                            onPressed: () {
                              final random = Random.secure();
                              validator
                                  .getController('newManagementKey')!
                                  .text = hex.encode(
                                List<int>.generate(
                                  24,
                                  (_) => random.nextInt(256),
                                ),
                              );
                            },
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(92, 48),
                            ),
                            child: Text(S.of(context).pivRandomManagementKey),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                AppDialogActions(
                  children: [
                    AppDialogAction(
                      label: S.of(context).cancel,
                      onPressed: () => Get.back(),
                      secondary: true,
                      destructive: false,
                    ),
                    AppDialogAction(
                      label: S.of(context).disable,
                      onPressed: () async {
                        if (!validator.validateForm()) return;
                        if (!_validateManagementKeyInput(
                          validator,
                          'currentManagementKey',
                          usePinOnly,
                        )) {
                          return;
                        }
                        AppLoaderOverlay.show();
                        try {
                          await SmartCard.processSequence(() async {
                            final ok = await controller.disablePinOnlyMode(
                              usePinOnly
                                  ? validator.getController('pin')!.text
                                  : '',
                              usePinOnly
                                  ? ''
                                  : validator
                                        .getController('currentManagementKey')!
                                        .text,
                              validator.getController('newManagementKey')!.text,
                              usePinOnly,
                            );
                            if (!ok) {
                              Prompts.showPrompt(
                                S
                                    .current
                                    .pivDisablePinProtectedManagementKeyFailed,
                                PromptType.danger,
                              );
                              return;
                            }
                            await controller.refreshAfterMutation();
                            Prompts.showPrompt(
                              S
                                  .current
                                  .pivDisablePinProtectedManagementKeySuccess,
                              PromptType.success,
                            );
                            Get.back();
                          });
                        } finally {
                          AppLoaderOverlay.hide();
                        }
                      },
                      secondary: false,
                      destructive: false,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _managementKeyChangeMessage(PivManagementKeyChangeResult result) =>
      switch (result) {
        PivManagementKeyChangeResult.keyChangedProtectionIncomplete =>
          S.current.pivManagementKeyChangedProtectionIncomplete,
        PivManagementKeyChangeResult.outcomeUnknown =>
          S.current.pivManagementKeyChangeOutcomeUnknown,
        PivManagementKeyChangeResult.previousKeyStillActive =>
          S.current.pivManagementKeyPreviousStillActive,
        PivManagementKeyChangeResult.cardStateChanged =>
          S.current.pivManagementKeyCardStateChanged,
        PivManagementKeyChangeResult.authenticationFailed =>
          S.current.pivManagementKeyContinuationAuthenticationFailed,
        _ => S.current.pivManagementKeyChangeFailed,
      };

  void _showChangeManagementKeyDialog() {
    controller.log.t('Call _PivPageState._showChangeManagementKeyDialog');
    bool usePinOnly = controller.pinOnlyMode;
    bool storeOnDevice = controller.pinOnlyMode;
    String? recoveryMessage = controller.pendingManagementKeyResult == null
        ? null
        : _managementKeyChangeMessage(controller.pendingManagementKeyResult!);
    TouchPolicy managementKeyTouchPolicy = controller.managementKeyTouchPolicy;
    FormValidator validator = FormValidator();
    validator.addField(
      'pin',
      required: controller.pinOnlyMode,
      controller: TextEditingController(),
      validators: [LengthValidator(min: 6, max: 8)],
    );
    validator.addField(
      'old',
      required: !usePinOnly,
      controller: TextEditingController(
        text: controller.pendingPreviousManagementKey,
      ),
      validators: [
        LengthValidator(exact: 48, required: !usePinOnly),
        HexStringValidator(required: !usePinOnly),
      ],
    );
    validator.addField(
      'new',
      required: true,
      controller: TextEditingController(text: controller.pendingManagementKey),
      validators: [LengthValidator(exact: 48), HexStringValidator()],
    );

    AppDialog.show(
      KeyboardSafeDialog(
        managesOwnScrolling: true,
        child: StatefulBuilder(
          builder: (context, setDialogState) => SizedBox(
            width: AppDialogWidth.medium,
            child: AppDialogColumn(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppDialogHeader(title: S.of(context).pivChangeManagementKey),
                Padding(
                  padding: Spacing.all(24),
                  child: Form(
                    key: validator.formKey,
                    child: Column(
                      children: [
                        Text(
                          S.of(context).pivChangeManagementKeyPrompt,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        if (!controller.hasPendingManagementKeyChange)
                          _buildManagementKeyAuthentication(
                            validator: validator,
                            keyField: 'old',
                            usePinOnly: usePinOnly,
                            onChanged: (value) => setDialogState(() {
                              usePinOnly = value;
                            }),
                            requiresPin:
                                controller.pinOnlyMode || storeOnDevice,
                            keyLabel: S.of(context).pivOldManagementKey,
                          ),
                        if (controller.hasPendingManagementKeyChange)
                          _secretField(
                            validator,
                            'old',
                            S.of(context).pivOldManagementKey,
                            readOnly: true,
                          ),
                        if (controller.pendingManagementKeyRequiresPin)
                          TextFormField(
                            controller: validator.getController('pin'),
                            validator: validator.getValidator('pin'),
                            obscureText: true,
                            decoration: InputDecoration(labelText: 'PIN'),
                          ),
                        Spacing.height(12),
                        Text(S.of(context).pivManagementKeyChangeSafetyHint),
                        if (recoveryMessage != null) ...[
                          Spacing.height(12),
                          Text(
                            recoveryMessage!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                        const Divider(height: 32),
                        _secretField(
                          validator,
                          'new',
                          S.of(context).pivNewManagementKey,
                          readOnly: controller.hasPendingManagementKeyChange,
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton(
                            onPressed: controller.hasPendingManagementKeyChange
                                ? null
                                : () {
                                    final random = Random.secure();
                                    final values = List<int>.generate(
                                      24,
                                      (i) => random.nextInt(256),
                                    );
                                    validator.getController('new')!.text = hex
                                        .encode(values);
                                  },
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(92, 48),
                            ),
                            child: Text(S.of(context).pivRandomManagementKey),
                          ),
                        ),
                        if (!controller.hasPendingManagementKeyChange &&
                            controller.supportsManagementKeyTouchPolicy) ...[
                          Spacing.height(16),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              S.of(context).pivTouchPolicy,
                              style: Theme.of(context).textTheme.bodySmall!
                                  .copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          Spacing.height(8),
                          SegmentedButton<TouchPolicy>(
                            segments: [
                              ButtonSegment(
                                value: TouchPolicy.never,
                                label: Text(S.of(context).pivTouchPolicyNever),
                              ),
                              ButtonSegment(
                                value: TouchPolicy.always,
                                label: Text(S.of(context).pivTouchPolicyAlways),
                              ),
                            ],
                            selected: {managementKeyTouchPolicy},
                            onSelectionChanged: (value) => setDialogState(
                              () => managementKeyTouchPolicy = value.first,
                            ),
                          ),
                        ],
                        if (!controller.hasPendingManagementKeyChange &&
                            controller.pinOnlyMode) ...[
                          Spacing.height(12),
                          AppDialogCheckbox(
                            value: storeOnDevice,
                            onChanged: (value) => setDialogState(
                              () => storeOnDevice = value ?? true,
                            ),
                            title: Text(
                              S.of(context).pivStoreManagementKeyOnCard,
                            ),
                            subtitle: Text(
                              S.of(context).pivStoreManagementKeyOnCardPrompt,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                AppDialogActions(
                  children: [
                    AppDialogAction(
                      label: S.of(Get.context!).cancel,
                      onPressed: () {
                        Navigator.pop(Get.context!);
                      },
                      secondary: true,
                      destructive: false,
                    ),
                    AppDialogAction(
                      label: controller.hasPendingManagementKeyChange
                          ? S.of(context).pivContinueManagementKeyChange
                          : S.of(Get.context!).save,
                      onPressed: () async {
                        if (!validator.validateForm()) return;
                        if (!controller.hasPendingManagementKeyChange &&
                            !_validateManagementKeyInput(
                              validator,
                              'old',
                              usePinOnly,
                            )) {
                          return;
                        }
                        AppLoaderOverlay.show();
                        try {
                          final result =
                              controller.hasPendingManagementKeyChange
                              ? await controller.continueManagementKeyChange(
                                  validator.getController('pin')!.text,
                                )
                              : await controller.changeManagementKey(
                                  validator.getController('old')!.text,
                                  validator.getController('new')!.text,
                                  pin:
                                      validator.getController('pin')?.text ??
                                      '',
                                  usePinOnly: usePinOnly,
                                  storeOnDevice: storeOnDevice,
                                  touchPolicy: managementKeyTouchPolicy,
                                );
                          if (!context.mounted) return;
                          if (controller.hasPendingManagementKeyChange ||
                              result ==
                                  PivManagementKeyChangeResult
                                      .previousKeyStillActive) {
                            setDialogState(() {
                              recoveryMessage = _managementKeyChangeMessage(
                                result,
                              );
                              if (controller.hasPendingManagementKeyChange) {
                                validator.getController('old')!.text =
                                    controller.pendingPreviousManagementKey;
                              }
                            });
                            return;
                          }
                          if (result != PivManagementKeyChangeResult.success) {
                            Prompts.showPrompt(
                              _managementKeyChangeMessage(result),
                              PromptType.danger,
                            );
                            return;
                          }
                          Navigator.pop(Get.context!);
                          Prompts.showPrompt(
                            S.of(Get.context!).successfullyChanged,
                            PromptType.success,
                          );
                        } finally {
                          AppLoaderOverlay.hide();
                        }
                      },
                      secondary: false,
                      destructive: false,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<int> _retiredSlots() {
    if (!controller.extendedRetiredSlots) {
      return [0x82, 0x83];
    }
    return [for (var slot = 0x82; slot <= 0x95; slot++) slot];
  }

  Future<void> _exportSlotCertificate(String slotNumber) async {
    final id = int.parse(slotNumber, radix: 16);
    if (!await _loadSlotDetails(id)) return;
    if (!mounted) return;
    final bytes = controller.certificateBytes[id];
    if (bytes != null) _showExportDialog(bytes);
  }

  Future<bool> _loadSlotDetails(int slot) async {
    try {
      return await controller.loadSlotDetails(slot);
    } catch (error, stack) {
      controller.log.w(
        'Could not read PIV slot details',
        error: error,
        stackTrace: stack,
      );
      if (mounted) {
        Prompts.showPrompt(S.current.operationFailed, PromptType.danger);
      }
      return false;
    }
  }

  Widget _slotActionGroups(List<(String, List<Widget>)> groups) {
    final s = S.of(context);
    return ResponsiveGrid(
      minWidth: 190,
      spacing: 16,
      maxColumns: 4,
      children: [
        for (final (title, actions) in groups)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Divider(height: 24, color: PivStyle.border(context)),
              Text(
                title,
                style: PivStyle.text(context, 13, bold: true).copyWith(
                  color: title == s.pivDangerZone
                      ? PivStyle.danger(context)
                      : null,
                ),
              ),
              for (final action in actions) ...[
                const SizedBox(height: 8),
                action,
              ],
            ],
          ),
      ],
    );
  }

  Widget _slotActionButton({
    required String text,
    required VoidCallback onPressed,
    bool danger = false,
  }) => PivButton(
    label: text,
    onPressed: onPressed,
    danger: danger,
    compact: true,
  );

  Future<void> _showSlotDetailDialog(
    String title,
    String slotNumber,
    SlotInfo? _, {
    PivSlotReview? previous,
  }) async {
    controller.log.t('Call _PivPageState._showSlotDetailDialog');
    final slotId = int.parse(slotNumber, radix: 16);
    if ((previous == null && !await _loadSlotDetails(slotId)) || !mounted) {
      return;
    }
    final slot = controller.slots[slotId];
    final certBytes = controller.certificateBytes[slotId];
    final certificate = controller.certificates[slotId];
    final isKeyAgreementSlot = slot?.algorithm.isKeyAgreement ?? false;
    final isMlDsaSlot = slot?.algorithm.isMlDsa ?? false;
    final isMlKemSlot = slot?.algorithm.isMlKem ?? false;
    final canGenerateStandaloneKey = controller
        .standaloneAlgorithms(slotNumber)
        .isNotEmpty;
    final canUseKey =
        slot == null || controller.canUseStoredKey(slot.algorithm);
    final canGenerateCsr =
        canUseKey &&
        !isKeyAgreementSlot &&
        (!isMlDsaSlot || controller.supportsMlDsaCsr) &&
        !isMlKemSlot;
    final canSelfSign = canUseKey && !isKeyAgreementSlot && !isMlKemSlot;
    final s = S.of(context);
    final hasCert = controller.hasCertificate(slotId);
    final empty = slot == null && !hasCert && certBytes == null;
    final certificates = <(String, IconData, VoidCallback)>[
      if (canGenerateCsr)
        (
          s.pivGenerateCsr,
          Icons.description_outlined,
          () {
            Navigator.pop(Get.context!);
            _showGenerateDialog(slotNumber, selfSigned: false);
          },
        ),
      if (canSelfSign)
        (
          s.pivSelfSign,
          Icons.workspace_premium_outlined,
          () {
            Navigator.pop(Get.context!);
            _showGenerateDialog(slotNumber, selfSigned: true);
          },
        ),
    ];
    final keys = <(String, IconData, VoidCallback)>[
      if (canGenerateStandaloneKey)
        (
          s.pivGenerateKey,
          Icons.key_outlined,
          () {
            Navigator.pop(Get.context!);
            _showGenerateKeyDialog(slotNumber);
          },
        ),
      (
        s.pivImport,
        Icons.file_upload_outlined,
        () {
          Navigator.pop(Get.context!);
          _showImportDialog(slotNumber);
        },
      ),
    ];
    final provisioningActions = <Widget>[
      if (!empty)
        for (final (label, _, run) in [...certificates, ...keys])
          _slotActionButton(text: label, onPressed: run),
    ];
    final exportActions = <Widget>[
      if (controller.publicKeyDerForSlot(slotId) != null)
        _slotActionButton(
          text: S.of(context).pivExportPublicKey,
          onPressed: () {
            Navigator.pop(Get.context!);
            _showExportPublicKeyDialog(slotId);
          },
        ),
      if (certBytes != null)
        _slotActionButton(
          text: S.of(context).pivExportCertificate,
          onPressed: () {
            Navigator.pop(Get.context!);
            _showExportDialog(certBytes);
          },
        ),
      if (slot != null &&
          slot.origin == Origin.generated &&
          controller.extendedRetiredSlots &&
          !isMlKemSlot)
        _slotActionButton(
          text: S.of(context).pivDownloadAttestation,
          onPressed: () {
            Navigator.pop(Get.context!);
            _downloadAttestation(slotNumber);
          },
        ),
    ];
    final diagnosticActions = <Widget>[
      if (slot != null &&
          (isMlKemSlot || isKeyAgreementSlot) &&
          controller.supportsAlgorithm(slot.algorithm))
        _slotActionButton(
          text: isKeyAgreementSlot
              ? S.of(context).pivDeriveSecret
              : S.of(context).pivDecapsulateFile,
          onPressed: () {
            Navigator.pop(Get.context!);
            _sharedSecretFromFile(slotNumber, slot.algorithm);
          },
        ),
      if (slot != null && canUseKey && !isKeyAgreementSlot && !isMlKemSlot) ...[
        Builder(
          builder: (dialogContext) => _slotActionButton(
            text: S.of(context).pivSignMessage,
            onPressed: () =>
                _showMessageSignDialog(dialogContext, slotNumber, slot),
          ),
        ),
        _slotActionButton(
          text: S.of(context).pivSignFile,
          onPressed: () {
            Navigator.pop(Get.context!);
            _showFileSignDialog(slotNumber, slot);
          },
        ),
        _slotActionButton(
          text: S.of(context).pivVerifyFile,
          onPressed: () {
            Navigator.pop(Get.context!);
            _showFileVerifyDialog(slot);
          },
        ),
      ],
    ];
    final dangerActions = <Widget>[
      if (controller.supportsCurrentDevelopmentFeatures &&
          (slot != null || certBytes != null))
        _slotActionButton(
          text: S.of(context).pivClearSlot,
          danger: true,
          onPressed: () {
            Navigator.pop(Get.context!);
            _showDeleteDialog(slotNumber);
          },
        ),
      if (slot != null && controller.extendedRetiredSlots)
        _slotActionButton(
          text: S.of(context).pivMoveKey,
          onPressed: () {
            Navigator.pop(Get.context!);
            _showMoveKeyDialog(slotNumber);
          },
        ),
    ];
    final quick = <Widget>[];
    void promote(List<Widget> actions, String label) {
      final index = actions.indexWhere(
        (widget) => widget is PivButton && widget.label == label,
      );
      if (index < 0) return;
      final button = actions.removeAt(index) as PivButton;
      quick.add(
        PivButton(
          width: null,
          label: button.label,
          onPressed: button.onPressed,
          compact: true,
          primary: quick.isEmpty,
        ),
      );
    }

    if (slotNumber == '9C') promote(diagnosticActions, s.pivSignFile);
    if (isKeyAgreementSlot || isMlKemSlot) {
      promote(
        diagnosticActions,
        isKeyAgreementSlot ? s.pivDeriveSecret : s.pivDecapsulateFile,
      );
    }
    if (certBytes != null) promote(exportActions, s.pivExportCertificate);
    if (!empty && slot == null) promote(provisioningActions, s.pivImport);
    if (quick.isEmpty) promote(diagnosticActions, s.pivSignFile);
    final groups = [
      if (provisioningActions.isNotEmpty)
        (s.pivProvisioning, provisioningActions),
      if (exportActions.isNotEmpty) (s.pivExport, exportActions),
      if (diagnosticActions.isNotEmpty) (s.pivDiagnostics, diagnosticActions),
      if (dangerActions.isNotEmpty) (s.pivDangerZone, dangerActions),
    ];
    String comparison(bool same) => same ? s.pivUnchanged : s.pivChanged;
    String keyComparison(PivSlotReview before) {
      if (!before.metadataSupported ||
          (slot != null && slot.public.isEmpty) ||
          (before.hasKey && before.public.isEmpty)) {
        return s.pivStatusUnknown;
      }
      return comparison(
        listEquals(before.public, slot?.public ?? const <int>[]),
      );
    }

    final spki = certificate == null || slot == null || slot.public.isEmpty
        ? null
        : controller.publicKeyForSlot(slot)?.encodedSubjectPublicKeyInfo;
    final match = spki == null
        ? null
        : listEquals(spki, certificate?.subjectPublicKeyInfo);
    DateTime? date(String? value) {
      if (value == null) return null;
      return DateTime.tryParse(value) ??
          DateFormat('MMM d HH:mm:ss yyyy', 'en').tryParseUtc(
            value.replaceAll(RegExp(r'\s+'), ' ').split(' +').first,
          );
    }

    final now = DateTime.now();
    final expiry = date(certificate?.notAfter);
    final expired = expiry?.isBefore(now) ?? false;
    final future = date(certificate?.notBefore)?.isAfter(now) ?? false;
    final scroll = ScrollController();
    await AppDialog.show(
      PivDialog(
        child: SizedBox(
          width: empty
              ? 420
              : max(AppDialogWidth.medium, groups.length * 208.0 + 36),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * .90,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 8, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 12,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '$slotNumber · ${pivSlotDisplayName(title)}',
                              style: PivStyle.text(context, 19, bold: true),
                            ),
                            Text(
                              pivSlotStatus(
                                s,
                                slot,
                                hasCert,
                                controller.supportsMetadata,
                              ),
                              style: PivStyle.text(
                                context,
                                13,
                                secondary: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: s.close,
                        onPressed: () => Navigator.pop(Get.context!),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: Scrollbar(
                    controller: scroll,
                    thumbVisibility: !empty,
                    child: SingleChildScrollView(
                      controller: scroll,
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (previous != null) ...[
                            PivSurface(
                              tinted: true,
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.pivCompared,
                                    style: PivStyle.text(
                                      context,
                                      14,
                                      bold: true,
                                    ),
                                  ),
                                  Text(
                                    '${s.pivPublicKey} · ${keyComparison(previous)}',
                                  ),
                                  Text(
                                    '${s.pivCertificate} · ${hasCert && certBytes == null || previous.hasCertificate && previous.certificate == null ? s.pivStatusUnknown : comparison(listEquals(previous.certificate, certBytes))}',
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (slot == null ||
                              (slotNumber == '9C' &&
                                  !isKeyAgreementSlot &&
                                  !isMlKemSlot)) ...[
                            Text(
                              slot == null
                                  ? _slotUsageHint(
                                      slotNumber,
                                      AlgorithmType.eccp256,
                                    )
                                  : s.pivSelectForSigning,
                              style: PivStyle.text(
                                context,
                                13,
                                secondary: true,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          if (slot != null) ...[
                            PivSlotPolicies(
                              supportsTouch: controller.supportsTouch,
                              slot: slot,
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (hasCert) ...[
                            PivSurface(
                              tinted: true,
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    certificate?.subject ??
                                        s.pivCertificatePresent,

                                    style: PivStyle.text(
                                      context,
                                      14,
                                      bold: true,
                                    ),
                                  ),
                                  if (certificate != null) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      '${expired
                                          ? s.pivExpired
                                          : future
                                          ? s.pivNotYetValid
                                          : s.pivCertificateValidTo} · ${future ? certificate.notBefore : expiry?.toUtc().toIso8601String().split("T").first ?? certificate.notAfter}',
                                      style: PivStyle.text(context, 13)
                                          .copyWith(
                                            color: expired || future
                                                ? PivStyle.danger(context)
                                                : null,
                                          ),
                                    ),
                                  ],
                                  const SizedBox(height: 5),
                                  Text(
                                    match == null
                                        ? s.pivNotChecked
                                        : match
                                        ? s.pivCertificateMatchesPrivateKey
                                        : s.pivCertificateMismatchPrivateKey,
                                    style:
                                        PivStyle.text(
                                          context,
                                          13,
                                          secondary: true,
                                        ).copyWith(
                                          color: match == false
                                              ? PivStyle.danger(context)
                                              : null,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (quick.isNotEmpty) ...[
                            Wrap(spacing: 8, runSpacing: 8, children: quick),
                            const SizedBox(height: 12),
                          ],
                          if (slot?.algorithm == AlgorithmType.mldsa87) ...[
                            Text(
                              s.pivCertificateExportOnly,
                              style: PivStyle.text(
                                context,
                                13,
                                secondary: true,
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (certBytes != null) ...[
                            ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              title: Text(s.pivCertificateInfo),
                              children: [
                                PivButton(
                                  width: null,
                                  label: s.pivViewCertificate,
                                  onPressed: () =>
                                      _showCertificatePemDialog(certBytes),
                                ),
                                if (certificate != null)
                                  ResponsiveGrid(
                                    minWidth: 360,
                                    maxColumns: 2,
                                    children: [
                                      Column(
                                        children: [
                                          _certificateDetail(
                                            s.pivCertificateSubject,
                                            certificate.subject,
                                          ),
                                          _certificateDetail(
                                            s.pivCertificateIssuer,
                                            certificate.issuer,
                                          ),
                                          _certificateDetail(
                                            s.pivCertificateSerial,
                                            serialNumberToDecimal(
                                              certificate.serialNumber,
                                            ),
                                          ),
                                          _certificateDetail(
                                            s.pivCertificateValidFrom,
                                            certificate.notBefore,
                                          ),
                                          _certificateDetail(
                                            s.pivCertificateValidTo,
                                            certificate.notAfter,
                                          ),
                                        ],
                                      ),
                                      Column(
                                        children: [
                                          _certificateDetail(
                                            s.pivPublicKey,
                                            _certificateKeySummary(certificate),
                                          ),
                                          _certificateDetail(
                                            s.pivSignatureAlgorithm,
                                            certificate.signatureAlgorithmName,
                                          ),
                                          _certificateDetail(
                                            s.pivSha256Fingerprint,
                                            _sha256Fingerprint(certBytes),
                                          ),
                                          _certificateDetail(
                                            s.pivCertificateSize,
                                            _formatBytes(certBytes.length),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (empty)
                            for (final (label, icon, run) in [
                              ...keys,
                              ...certificates,
                            ]) ...[
                              Divider(
                                height: 1,
                                color: PivStyle.border(context),
                              ),
                              Builder(
                                builder: (dialogContext) => ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  leading: Icon(
                                    icon,
                                    size: 20,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                  title: Text(
                                    label,
                                    style: PivStyle.text(context, 14),
                                  ),
                                  trailing: Icon(
                                    Icons.chevron_right,
                                    size: 18,
                                    color: PivStyle.muted(context),
                                  ),
                                  onTap: () =>
                                      AppDialogSurface.run(dialogContext, run),
                                ),
                              ),
                            ]
                          else
                            _slotActionGroups(groups),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(scroll.dispose);
  }

  Widget _certificateDetail(String label, String value) => Container(
    constraints: const BoxConstraints(minHeight: 42),
    padding: const EdgeInsets.symmetric(vertical: 6),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: PivStyle.border(context))),
    ),
    child: LayoutBuilder(
      builder: (context, constraints) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: constraints.maxWidth < 330 ? 80 : 108,
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                label,
                style: PivStyle.text(context, 11, secondary: true),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: SelectableText(
                value,
                style: PivStyle.monospace(context, 12),
              ),
            ),
          ),
          SizedBox(
            width: 28,
            height: 30,
            child: IconButton(
              padding: EdgeInsets.zero,
              tooltip: MaterialLocalizations.of(context).copyButtonLabel,
              onPressed: () => Prompts.copyText(value),
              icon: Icon(
                Icons.copy_outlined,
                size: 14,
                color: PivStyle.muted(context),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  void _showCertificatePemDialog(Uint8List bytes) {
    final s = S.of(context);
    final pem = _certificatePem(bytes);
    AppDialog.show(
      PivDialog(
        child: SizedBox(
          width: 720,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * .8,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: PivSectionHeader(
                    icon: Icons.description_outlined,
                    title: s.pivCertificate,
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: SelectableText(
                      pem,
                      style: PivStyle.monospace(context, 12),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      PivButton(
                        label: MaterialLocalizations.of(context)
                            .copyButtonLabel,
                        icon: Icons.copy_outlined,
                        onPressed: () => Prompts.copyText(pem),
                      ),
                      PivButton(
                        label: s.close,
                        onPressed: () => Navigator.pop(Get.context!),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showExportDialog(Uint8List certificateBytes) {
    controller.log.t('Call _PivPageState._showExportDialog');
    AppDialog.show(
      AppDialogSurface(
        child: SizedBox(
          width: AppDialogWidth.compact,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppDialogHeader(title: S.of(context).pivExportCertificate),
              AppDialogActions(
                children: [
                  AppDialogAction(
                    label: 'DER',
                    onPressed: () async {
                      // Export DER
                      final saved = await _savePivFile(
                        name: 'certificate',
                        extension: 'der',
                        bytes: certificateBytes,
                      );
                      if (saved) {
                        Get.back();
                      }
                    },
                    secondary: false,
                    destructive: false,
                  ),
                  AppDialogAction(
                    label: 'PEM',
                    onPressed: () async {
                      final pem = _certificatePem(certificateBytes);
                      final saved = await _savePivFile(
                        name: 'certificate',
                        extension: 'pem',
                        bytes: utf8.encode(pem),
                        mimeType: MimeType.text,
                      );
                      if (saved) {
                        Get.back();
                      }
                    },
                    secondary: false,
                    destructive: false,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showExportPublicKeyDialog(int slotId) {
    controller.log.t('Call _PivPageState._showExportPublicKeyDialog');
    final publicKey = controller.publicKeyDerForSlot(slotId);
    if (publicKey == null) {
      Prompts.showPrompt(
        S.of(context).pivNoPublicKeyAvailable,
        PromptType.danger,
      );
      return;
    }
    final certificate = controller.certificates[slotId];
    final algorithm =
        controller.slots[slotId]?.algorithmLabel ??
        (certificate == null
            ? S.of(context).pivStatusUnknown
            : _certificateKeySummary(certificate));
    AppDialog.show(
      AppDialogSurface(
        child: SizedBox(
          width: AppDialogWidth.compact,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppDialogHeader(title: S.of(context).pivExportPublicKey),
              Padding(
                padding: Spacing.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      S.of(context).pivAlgorithmValue(algorithm),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Spacing.height(16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FilledButton(
                          onPressed: () async {
                            final saved = await _savePivFile(
                              name: 'public-key',
                              extension: 'der',
                              bytes: publicKey,
                            );
                            if (saved) {
                              Get.back();
                            }
                          },
                          child: Text('DER'),
                        ),
                        Spacing.width(12),
                        FilledButton(
                          onPressed: () async {
                            final saved = await _savePivFile(
                              name: 'public-key',
                              extension: 'pem',
                              bytes: utf8.encode(_pem('PUBLIC KEY', publicKey)),
                              mimeType: MimeType.text,
                            );
                            if (saved) {
                              Get.back();
                            }
                          },
                          child: Text('PEM'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMessageSignDialog(
    BuildContext currentDialogContext,
    String slotNumber,
    SlotInfo slot,
  ) {
    controller.log.t('Call _PivPageState._showMessageSignDialog');
    FormValidator validator = FormValidator();
    validator.addField(
      'pin',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(min: 6, max: 8)],
    );
    validator.addField(
      'message',
      required: true,
      controller: TextEditingController(text: 'hello canokey'),
    );
    final signature = ''.obs;

    final dialog = KeyboardSafeDialog(
      managesOwnScrolling: true,
      useCompositedKeyboardMotion: true,
      child: SizedBox(
        width: AppDialogWidth.medium,
        child: AppDialogColumn(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppDialogHeader(title: S.of(context).pivSignMessage),
            Padding(
              padding: Spacing.all(24),
              child: Form(
                key: validator.formKey,
                child: Column(
                  children: [
                    TextFormField(
                      onTap: SmartCard.eject,
                      obscureText: true,
                      controller: validator.getController('pin'),
                      validator: validator.getValidator('pin'),
                      decoration: InputDecoration(labelText: 'PIN'),
                    ),
                    Spacing.height(16),
                    TextFormField(
                      controller: validator.getController('message'),
                      validator: validator.getValidator('message'),
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: S.of(context).pivMessage,
                      ),
                    ),
                    Obx(
                      () => signature.value.isEmpty
                          ? SizedBox.shrink()
                          : Column(
                              children: [
                                Spacing.height(16),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    S.of(context).pivSignatureHex,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium!
                                        .copyWith(fontWeight: FontWeight.w600),
                                  ),
                                ),
                                Spacing.height(8),
                                Container(
                                  width: double.infinity,
                                  constraints: BoxConstraints(maxHeight: 120),
                                  padding: Spacing.all(12),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .surfaceContainer,
                                    borderRadius: ConsoleStyle.control,
                                  ),
                                  child: SingleChildScrollView(
                                    child: SelectableText(signature.value),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
            AppDialogActions(
              children: [
                AppDialogAction(
                  label: S.of(context).cancel,
                  onPressed: () => Get.back(),
                  secondary: true,
                  destructive: false,
                ),
                AppDialogAction(
                  label: S.of(context).pivSign,
                  onPressed: () async {
                    if (!validator.validateForm()) return;
                    AppLoaderOverlay.show();
                    try {
                      final result = await controller.signData(
                        slotNumber,
                        slot,
                        validator.getController('pin')!.text,
                        Uint8List.fromList(
                          utf8.encode(validator.getController('message')!.text),
                        ),
                      );
                      if (result == null) {
                        Prompts.showPrompt(
                          S.current.pivMessageSigningFailed,
                          PromptType.danger,
                        );
                        return;
                      }
                      signature.value = hex.encode(result);
                    } finally {
                      AppLoaderOverlay.hide();
                    }
                  },
                  secondary: false,
                  destructive: false,
                ),
              ],
            ),
          ],
        ),
      ),
    );
    AppDialog.replace(currentDialogContext, dialog, useSafeArea: false);
  }

  Future<void> _sharedSecretFromFile(
    String slotNumber,
    AlgorithmType algorithm,
  ) async {
    final files = await FilePicker.pickFiles();
    final file = files.firstOrNull;
    if (file == null || !mounted) return;
    final input = await file.xFile.readAsBytes();
    if (!mounted) return;
    final s = S.of(context);
    final length = algorithm.peerLength ?? algorithm.ciphertextLength!;
    if (input.length != length) {
      Prompts.showPrompt(
        algorithm.isKeyAgreement
            ? s.pivInvalidPeerLength(length)
            : s.pivInvalidCiphertextLength(length),
        PromptType.danger,
      );
      return;
    }
    final navigator = Navigator.of(context);
    InputPinDialog.show(
      title: algorithm.isKeyAgreement
          ? s.pivDeriveSecret
          : s.pivDecapsulateFile,
      label: 'PIN',
      prompt: s.pivOperationRequiresPin,
      validators: [LengthValidator(min: 6, max: 8)],
      onSubmit: (pin, _) async {
        final secret = algorithm.isKeyAgreement
            ? await controller.deriveSecret(slotNumber, pin, input, algorithm)
            : await controller.decapsulate(slotNumber, pin, input, algorithm);
        if (secret == null) {
          Prompts.showPrompt(s.operationFailed, PromptType.danger);
          return;
        }
        try {
          if (mounted &&
              await _savePivFile(
                name: 'shared-secret',
                extension: 'bin',
                bytes: secret,
                shareOnMobile: false,
              ) &&
              navigator.mounted) {
            navigator.pop();
          }
        } finally {
          secret.fillRange(0, secret.length, 0);
        }
      },
    );
  }

  void _showFileSignDialog(String slotNumber, SlotInfo slot) {
    controller.log.t('Call _PivPageState._showFileSignDialog');
    FormValidator validator = FormValidator();
    validator.addField(
      'pin',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(min: 6, max: 8)],
    );
    final selectedFileName = ''.obs;
    Uint8List? selectedBytes;

    AppDialog.show(
      KeyboardSafeDialog(
        managesOwnScrolling: true,
        child: Obx(
          () => SizedBox(
            width: AppDialogWidth.medium,
            child: AppDialogColumn(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppDialogHeader(title: S.of(context).pivSignFile),
                Padding(
                  padding: Spacing.all(24),
                  child: Form(
                    key: validator.formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          S.of(context).pivSignFilePrompt,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Spacing.height(16),
                        TextFormField(
                          autofocus: true,
                          onTap: SmartCard.eject,
                          obscureText: true,
                          controller: validator.getController('pin'),
                          validator: validator.getValidator('pin'),
                          decoration: InputDecoration(labelText: 'PIN'),
                        ),
                        Spacing.height(16),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                selectedFileName.value.isEmpty
                                    ? S.of(context).pivNoFileSelected
                                    : selectedFileName.value,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                            Spacing.width(12),
                            FilledButton(
                              onPressed: () async {
                                final result = await FilePicker.pickFiles();
                                final file = result.firstOrNull;
                                if (file == null) return;
                                selectedFileName.value = file.name;
                                selectedBytes = await file.xFile.readAsBytes();
                              },
                              child: Text(S.of(context).select),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                AppDialogActions(
                  children: [
                    AppDialogAction(
                      label: S.of(context).cancel,
                      onPressed: () => Get.back(),
                      secondary: true,
                      destructive: false,
                    ),
                    AppDialogAction(
                      label: S.of(context).pivSign,
                      onPressed: () async {
                        if (!validator.validateForm()) return;
                        final data = selectedBytes;
                        if (data == null) {
                          Prompts.showPrompt(
                            S.of(context).pivSelectFileFirst,
                            PromptType.danger,
                          );
                          return;
                        }
                        AppLoaderOverlay.show();
                        try {
                          final signature = await controller.signData(
                            slotNumber,
                            slot,
                            validator.getController('pin')!.text,
                            data,
                          );
                          if (signature == null) {
                            Prompts.showPrompt(
                              S.current.pivFileSigningFailed,
                              PromptType.danger,
                            );
                            return;
                          }
                          final saved = await _savePivFile(
                            name: selectedFileName.value.isEmpty
                                ? 'signature'
                                : selectedFileName.value,
                            extension: 'sig',
                            bytes: signature,
                          );
                          if (saved) {
                            Get.back();
                          }
                        } finally {
                          AppLoaderOverlay.hide();
                        }
                      },
                      secondary: false,
                      destructive: false,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showFileVerifyDialog(SlotInfo slot) {
    controller.log.t('Call _PivPageState._showFileVerifyDialog');
    final selectedFileName = ''.obs;
    final selectedSignatureName = ''.obs;
    final verifyResult = ''.obs;
    Uint8List? selectedBytes;
    Uint8List? selectedSignature;

    AppDialog.show(
      AppDialogSurface(
        child: Obx(
          () => SizedBox(
            width: AppDialogWidth.medium,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppDialogHeader(title: S.of(context).pivVerifyFileSignature),
                Padding(
                  padding: Spacing.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        S.of(context).pivVerifyFileSignaturePrompt,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Spacing.height(16),
                      _buildFilePickerRow(
                        label: S.of(context).pivFile,
                        value: selectedFileName.value,
                        onPick: () async {
                          final result = await FilePicker.pickFiles();
                          final file = result.firstOrNull;
                          if (file == null) return;
                          selectedFileName.value = file.name;
                          selectedBytes = await file.xFile.readAsBytes();
                          verifyResult.value = '';
                        },
                      ),
                      Spacing.height(12),
                      _buildFilePickerRow(
                        label: S.of(context).pivSignatureFile,
                        value: selectedSignatureName.value,
                        onPick: () async {
                          final result = await FilePicker.pickFiles();
                          final file = result.firstOrNull;
                          if (file == null) return;
                          selectedSignatureName.value = file.name;
                          selectedSignature = await file.xFile.readAsBytes();
                          verifyResult.value = '';
                        },
                      ),
                      if (verifyResult.value.isNotEmpty) ...[
                        Spacing.height(16),
                        Text(
                          verifyResult.value,
                          style: Theme.of(context).textTheme.bodyMedium!
                              .copyWith(
                                color:
                                    verifyResult.value ==
                                        S.current.pivSignatureVerified
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).colorScheme.error,
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
                AppDialogActions(
                  children: [
                    AppDialogAction(
                      label: S.of(context).close,
                      onPressed: () => Get.back(),
                      secondary: true,
                      destructive: false,
                    ),
                    AppDialogAction(
                      label: S.of(context).pivVerify,
                      onPressed: () async {
                        final data = selectedBytes;
                        final signature = selectedSignature;
                        if (data == null || signature == null) {
                          Prompts.showPrompt(
                            S.of(context).pivSelectFileAndSignatureFirst,
                            PromptType.danger,
                          );
                          return;
                        }
                        final ok = await controller.verifySignature(
                          slot,
                          data,
                          signature,
                        );
                        verifyResult.value = ok
                            ? S.current.pivSignatureVerified
                            : S.current.pivSignatureVerificationFailed;
                      },
                      secondary: false,
                      destructive: false,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilePickerRow({
    required String label,
    required String value,
    required VoidCallback onPick,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall!
                    .copyWith(fontWeight: FontWeight.w600),
              ),
              Spacing.height(4),
              Text(
                value.isEmpty ? S.of(context).pivNotSelected : value,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
        Spacing.width(12),
        FilledButton(onPressed: onPick, child: Text(S.of(context).select)),
      ],
    );
  }

  void _showImportDialog(String slotNumber) {
    controller.log.t('Call _PivPageState._showImportDialog');
    final review = controller.reviewSlot(slotNumber);
    Rx<int> step = 0.obs;
    Rx<bool> hasCert = false.obs;
    Rx<bool> hasKey = false.obs;
    Rx<bool> selected = false.obs;
    Rx<String> parseMessage = ''.obs;
    RxList<String> importWarnings = <String>[].obs;
    RxList<String> importErrors = <String>[].obs;
    PinPolicy pinPolicy = recommendedPivPinPolicy(slotNumber);
    TouchPolicy touchPolicy = TouchPolicy.never;
    bool usePinOnly = controller.pinOnlyMode;
    FormValidator authValidator = FormValidator();
    authValidator.addField(
      'pin',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(min: 6, max: 8)],
    );
    authValidator.addField(
      'managementKey',
      required: false,
      controller: TextEditingController(),
      validators: [
        LengthValidator(exact: 48, required: false),
        HexStringValidator(required: false),
      ],
    );
    PivPrivateKeyData? privateKey;
    (AlgorithmType, Uint8List)? pqSeed;
    final seedAlgorithms = AlgorithmType.values
        .where(
          (algorithm) =>
              algorithm.seedLength != null &&
              controller.supportsAlgorithm(algorithm),
        )
        .toList();
    X509CertData? cert;
    Uint8List? certBytes;

    AlgorithmType? selectedAlgorithm() =>
        pqSeed?.$1 ?? _selectedImportAlgorithm(privateKey);

    PivChangeSummary summary() => PivChangeSummary(
      review: review,
      pinPolicy: hasKey.value ? pinPolicy : null,
      touchPolicy: hasKey.value && controller.supportsTouch
          ? touchPolicy
          : null,
      importing: true,
      writesKey: hasKey.value,
      writesCert: hasCert.value,
      algorithm: selectedAlgorithm(),
    );

    bool certificateMatchesSelectedKey() {
      if (certBytes == null || privateKey == null) {
        return true;
      }
      return _certificateMatchesPrivateKey(
        certBytes: certBytes!,
        privateKey: privateKey!,
      );
    }

    bool validateSelectedImport() {
      if (importErrors.isNotEmpty) {
        Prompts.showPrompt(importErrors.first, PromptType.danger);
        return false;
      }
      return true;
    }

    void analyzeSelectedImport() {
      importWarnings.clear();
      importErrors.clear();

      final algorithm = selectedAlgorithm();

      if (algorithm != null && !controller.supportsAlgorithm(algorithm)) {
        importErrors.add(
          '${_algorithmLabel(algorithm)}: ${S.of(context).notSupported}',
        );
      }

      if (certBytes != null && !controller.certificateFits(certBytes!)) {
        importErrors.add(S.of(context).pivCertificateTooLarge);
      }
      if (!controller.canProvisionAgreementKey(slotNumber) &&
          algorithm?.isKeyAgreement == true) {
        importErrors.add(S.of(context).pivX25519OnlyIn9D);
      }
      if (certBytes != null &&
          hasKey.value &&
          !certificateMatchesSelectedKey()) {
        importErrors.add(S.of(context).pivCertificateDoesNotMatchPrivateKey);
      }
      if (certBytes != null && algorithm?.isKeyAgreement == true) {
        importErrors.add(S.of(context).pivX25519CannotUseCertificate);
      }

      if (hasKey.value && _slotHasKey(slotNumber)) {
        importWarnings.add(S.of(context).pivImportWillReplacePrivateKey);
      }
      if (certBytes != null && _slotHasCertificate(slotNumber)) {
        importWarnings.add(S.of(context).pivImportWillReplaceCertificate);
      }
      if (certBytes != null && !hasKey.value && _slotHasKey(slotNumber)) {
        final key = controller.slots[review.id];
        final spki = key == null || key.public.isEmpty
            ? null
            : controller.publicKeyForSlot(key)?.encodedSubjectPublicKeyInfo;
        if (spki != null && !listEquals(spki, cert?.subjectPublicKeyInfo)) {
          importErrors.add(S.of(context).pivCertificateDoesNotMatchPrivateKey);
        } else {
          importWarnings.add(
            spki == null
                ? S.of(context).pivNotChecked
                : S.of(context).pivCertificateOnlyKeepsPrivateKey,
          );
        }
      }
      if (certBytes == null &&
          hasKey.value &&
          _slotHasCertificate(slotNumber)) {
        importWarnings.add(S.of(context).pivKeyOnlyKeepsCertificate);
      }
    }

    Future<void> nextStep() async {
      if (step.value == 0) {
        if (!hasCert.value && !hasKey.value) {
          Prompts.showPrompt(
            S.of(context).pivSelectCertificateOrKeyFirst,
            PromptType.danger,
          );
          return;
        }
        if (!validateSelectedImport()) {
          return;
        }
        step.value = hasKey.value ? 1 : 2;
        return;
      }
      if (step.value < 3) {
        step.value++;
        return;
      }
      if (!validateSelectedImport() ||
          !authValidator.validateForm() ||
          !_validateManagementKeyInput(
            authValidator,
            'managementKey',
            usePinOnly,
          )) {
        return;
      }
      if (!await _confirmChanges(summary())) return;
      final seed = pqSeed;
      final seedCopy = seed == null
          ? null
          : (seed.$1, Uint8List.fromList(seed.$2));
      try {
        await _submitSlot<bool>(
          review,
          () => controller.importAuthenticated(
            review: review,
            slot: slotNumber,
            pin: authValidator.getController('pin')!.text,
            managementKey: authValidator.getController('managementKey')!.text,
            usePinOnly: usePinOnly,
            privateKey: privateKey,
            pqSeed: seedCopy,
            cert: certBytes,
            pinPolicy: pinPolicy,
            touchPolicy: touchPolicy,
          ),
          S.current.pivImportFailed,
          success: S.current.pivImportSucceeded,
        );
      } finally {
        seedCopy?.$2.fillRange(0, seedCopy.$2.length, 0);
      }
    }

    void prevStep() {
      if (step.value == 0) {
        Get.back();
      } else if (step.value > 0) {
        step.value = step.value == 2 && !hasKey.value ? 0 : step.value - 1;
      }
    }

    var importDialogClosed = false;

    void releasePrivateKey() {
      final seed = pqSeed;
      pqSeed = null;
      seed?.$2.fillRange(0, seed.$2.length, 0);
      final key = privateKey;
      privateKey = null;
      if (key != null) {
        try {
          key.close();
        } finally {
          key.dispose();
        }
      }
    }

    void resetImportState() {
      releasePrivateKey();
      hasCert.value = false;
      hasKey.value = false;
      cert = null;
      certBytes = null;
      parseMessage.value = '';
      importWarnings.clear();
      importErrors.clear();
    }

    void parseImportFile(Uint8List bytes) {
      resetImportState();
      try {
        final result = parsePivImportFile(bytes: bytes);
        privateKey = result.privateKey;
        cert = result.certificate;
        certBytes = cert?.bytes;
        hasKey.value = privateKey != null;
        hasCert.value = cert != null;
      } catch (error) {
        parseMessage.value = error.toString();
      } finally {
        bytes.fillRange(0, bytes.length, 0);
      }
      if (!hasCert.value && !hasKey.value && parseMessage.value.isEmpty) {
        parseMessage.value = S.of(context).pivUnsupportedImportFile;
      }
      analyzeSelectedImport();
    }

    String keySummary() {
      final algorithm = selectedAlgorithm();
      if (algorithm == null) {
        return S.of(context).pivEmpty;
      }
      return _algorithmLabel(algorithm);
    }

    Future<void> pickSeed(AlgorithmType algorithm) async {
      final files = await FilePicker.pickFiles();
      final file = files.firstOrNull;
      if (file == null || importDialogClosed || !mounted) return;
      final bytes = await file.xFile.readAsBytes();
      if (importDialogClosed || !mounted) {
        bytes.fillRange(0, bytes.length, 0);
        return;
      }
      resetImportState();
      selected.value = true;
      if (bytes.length != algorithm.seedLength) {
        bytes.fillRange(0, bytes.length, 0);
        parseMessage.value = S
            .of(context)
            .pivInvalidSeedLength(algorithm.seedLength!);
        return;
      }
      pqSeed = (algorithm, bytes);
      hasKey.value = true;
      analyzeSelectedImport();
    }

    AppDialog.show(
      AppDialogSurface(
        child: Obx(
          () => PivFormSteps(
            title: '$slotNumber · ${S.of(context).pivImport}',
            current: step.value == 0 || hasKey.value
                ? step.value
                : step.value - 1,
            next: nextStep,
            back: prevStep,
            submit: S.of(context).pivImport,
            steps: [
              Step(
                title: Text(S.of(context).pivSelectFile),
                content: InkWell(
                  onTap: () async {
                    final result = await FilePicker.pickFiles();
                    final file = result.firstOrNull;
                    if (file != null) {
                      final bytes = await file.xFile.readAsBytes();
                      if (importDialogClosed) {
                        bytes.fillRange(0, bytes.length, 0);
                        return;
                      }
                      selected.value = true;
                      parseImportFile(bytes);
                      if (hasKey.value && hasCert.value) {
                        await nextStep();
                      }
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: ConsoleStyle.control,
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                    child: Center(
                      heightFactor: 1.2,
                      child: Padding(
                        padding: Spacing.all(8),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Icon(LucideIcons.uploadCloud, size: 24),
                            SizedBox(
                              width: 340,
                              child: Text(
                                S.of(context).pivSelectFilePrompt,
                                style: Theme.of(context).textTheme.titleMedium!
                                    .copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            if (selected.value &&
                                !hasCert.value &&
                                !hasKey.value)
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text(
                                  parseMessage.value.isEmpty
                                      ? S.of(context).pivSelectFileHint
                                      : parseMessage.value,
                                  style: Theme.of(context).textTheme.bodyMedium!
                                      .copyWith(
                                        fontWeight: FontWeight.w500,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .error,
                                      ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            if (importErrors.isNotEmpty) ...[
                              Spacing.height(8),
                              for (final message in importErrors)
                                Text(
                                  message,
                                  style: Theme.of(context).textTheme.bodySmall!
                                      .copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .error,
                                      ),
                                  textAlign: TextAlign.center,
                                ),
                            ],
                            if (importErrors.isEmpty &&
                                importWarnings.isNotEmpty) ...[
                              Spacing.height(8),
                              for (final message in importWarnings)
                                Text(
                                  message,
                                  style: Theme.of(context).textTheme.bodySmall!
                                      .copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .attention,
                                      ),
                                  textAlign: TextAlign.center,
                                ),
                            ],
                            if (hasKey.value && pqSeed != null)
                              Text(keySummary()),
                            if (seedAlgorithms.isNotEmpty)
                              PopupMenuButton<AlgorithmType>(
                                onSelected: pickSeed,
                                itemBuilder: (context) => [
                                  for (final algorithm in seedAlgorithms)
                                    PopupMenuItem(
                                      value: algorithm,
                                      child: Text(
                                        '${algorithm.label} (${_formatBytes(algorithm.seedLength!)})',
                                      ),
                                    ),
                                ],
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Text(S.of(context).pivSelectSeedFile),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (hasKey.value)
                Step(
                  title: Text(
                    controller.supportsTouch
                        ? S.of(context).pivPinAndTouchPolicy
                        : S.of(context).pivPinPolicy,
                  ),
                  content: Column(
                    children: [
                      Text(
                        _slotUsageHint(
                          slotNumber,
                          selectedAlgorithm() ?? AlgorithmType.eccp256,
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Spacing.height(12),
                      DropdownButtonFormField(
                        initialValue: pinPolicy,
                        items:
                            [PinPolicy.never, PinPolicy.once, PinPolicy.always]
                                .map(
                                  (e) => DropdownMenuItem(
                                    value: e,
                                    child: Text(e.toString()),
                                  ),
                                )
                                .toList(),
                        onChanged: (value) =>
                            setState(() => pinPolicy = value!),
                        decoration: InputDecoration(
                          labelText: S.of(context).pivPinPolicy,
                        ),
                        dropdownColor: Theme.of(context).colorScheme.surface,
                      ),
                      if (controller.supportsTouch) ...[
                        Spacing.height(12),
                        DropdownButtonFormField(
                          initialValue: touchPolicy,
                          items:
                              [
                                    TouchPolicy.never,
                                    TouchPolicy.cached,
                                    TouchPolicy.always,
                                  ]
                                  .map(
                                    (e) => DropdownMenuItem(
                                      value: e,
                                      child: Text(e.toString()),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (value) =>
                              setState(() => touchPolicy = value!),
                          decoration: InputDecoration(
                            labelText: S.of(context).pivTouchPolicy,
                          ),
                          dropdownColor: Theme.of(context).colorScheme.surface,
                        ),
                      ],
                    ],
                  ),
                ),
              Step(
                title: Text(S.of(context).pivReview),
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    summary(),
                    Spacing.height(10),
                    if (cert != null)
                      Text(
                        '${S.of(context).pivCertificate}: ${cert!.subject != "" ? cert!.subject : S.of(context).pivEmpty}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    if (cert != null) ...[
                      Spacing.height(8),
                      Text(
                        '${S.of(context).pivCertificateKey}: ${_certificateKeySummary(cert!)}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                    if (certBytes != null && hasKey.value) ...[
                      Spacing.height(8),
                      Text(
                        certificateMatchesSelectedKey()
                            ? S.of(context).pivCertificateMatchesPrivateKey
                            : S.of(context).pivCertificateMismatchPrivateKey,
                        style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                          color: certificateMatchesSelectedKey()
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Step(
                title: Text(S.of(context).pivVerifyManagementKey),
                content: StatefulBuilder(
                  builder: (context, setDialogState) => Form(
                    key: authValidator.formKey,
                    child: Column(
                      children: [
                        summary(),
                        Spacing.height(14),
                        _buildManagementKeyAuthentication(
                          validator: authValidator,
                          keyField: 'managementKey',
                          usePinOnly: usePinOnly,
                          onChanged: (value) =>
                              setDialogState(() => usePinOnly = value),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(() {
      importDialogClosed = true;
      releasePrivateKey();
    });
  }

  void _showGenerateDialog(String slotNumber, {required bool selfSigned}) {
    controller.log.t('Call _PivPageState._showGenerateDialog');
    int step = 0;
    final options = PivSelfSignOptions(
      slotNumber: slotNumber,
      pinPolicy: recommendedPivPinPolicy(slotNumber),
    );
    late StateSetter updateOptions;
    final review = controller.reviewSlot(slotNumber);
    final algorithms = controller.provisioningAlgorithms
        .where(
          (a) =>
              !a.isKeyAgreement &&
              !a.isMlKem &&
              (!a.isMlDsa || selfSigned || controller.supportsMlDsaCsr),
        )
        .toList();
    final existing = controller.slots[review.id];
    final canReuse =
        existing != null &&
        review.public.isNotEmpty &&
        algorithms.contains(review.algorithm) &&
        controller.publicKeyForSlot(existing) != null;
    var reuse = canReuse;
    if (reuse) options.algorithm = review.algorithm!;
    AlgorithmType selected() => reuse ? review.algorithm! : options.algorithm;
    bool writesCert() => selfSigned && selected() != AlgorithmType.mldsa87;
    bool needsManagement() => !reuse || writesCert();
    PivChangeSummary summary() => PivChangeSummary(
      review: review,
      pinPolicy: reuse ? review.pinPolicy : options.pinPolicy,
      touchPolicy: controller.supportsTouch
          ? (reuse ? review.touchPolicy : options.touchPolicy)
          : null,
      writesKey: !reuse,
      writesCert: writesCert(),
      algorithm: selected(),
    );

    bool usePinOnly = controller.pinOnlyMode;
    FormValidator pinValidator = FormValidator();
    FormValidator subjectValidator = FormValidator();
    pinValidator.addField(
      'pin',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(min: 6, max: 8)],
    );
    pinValidator.addField(
      'managementKey',
      required: !usePinOnly,
      controller: TextEditingController(),
      validators: [
        LengthValidator(exact: 48, required: !usePinOnly),
        HexStringValidator(required: !usePinOnly),
      ],
    );
    subjectValidator.addField(
      'cn',
      required: true,
      controller: TextEditingController(),
    );
    subjectValidator.addField('o', controller: TextEditingController());
    subjectValidator.addField('ou', controller: TextEditingController());
    subjectValidator.addField(
      'c',
      controller: TextEditingController(),
      validators: [LengthValidator(exact: 2)],
    );
    subjectValidator.addField('sans', controller: TextEditingController());
    subjectValidator.addField(
      'validityDays',
      required: true,
      controller: TextEditingController(text: '365'),
      validators: [
        IntValidator(
          min: 1,
          max: DateTime.utc(9999, 12, 31).difference(DateTime.now()).inDays,
        ),
      ],
    );

    Future<void> nextStep() async {
      if (step == 1 && !subjectValidator.validateForm()) return;
      if (step < 2) {
        updateOptions(() => step++);
        return;
      }
      if (!pinValidator.validateForm()) return;
      if (needsManagement() &&
          !_validateManagementKeyInput(
            pinValidator,
            'managementKey',
            usePinOnly,
          )) {
        return;
      }
      if (!await _confirmChanges(summary())) return;
      final subject = <String, String>{};
      void addSubject(String key, String field) {
        final value = subjectValidator.getController(field)!.text.trim();
        if (value.isNotEmpty) subject[key] = value;
      }

      addSubject('CN', 'cn');
      addSubject('O', 'o');
      addSubject('OU', 'ou');
      addSubject('C', 'c');
      final sans = subjectValidator
          .getController('sans')!
          .text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      final algorithm = selected();
      final pin = pinValidator.getController('pin')!.text;
      final key = needsManagement()
          ? pinValidator.getController('managementKey')!.text
          : '';
      if (selfSigned) {
        final cert = await _submitSlot<Uint8List>(
          review,
          () => controller.generateSelfSignedCertificate(
            slotNumber,
            algorithm,
            options.pinPolicy,
            options.touchPolicy,
            pin,
            key,
            subject,
            sans,
            int.parse(subjectValidator.getController('validityDays')!.text),
            usePinOnly,
            reuseExistingKey: reuse,
            review: review,
            keyUsage: options.keyUsage,
            keyUsageCritical: options.keyUsageCritical,
            extendedKeyUsage: options.extendedKeyUsage.toList(),
            includeBasicConstraints: options.includeBasicConstraints,
          ),
          S.current.pivCreateCertificateFailed,
          mutates: needsManagement(),
        );
        if (cert != null && mounted) {
          _showCertificateResultDialog(slotNumber, cert, algorithm);
        }
      } else {
        final csr = await _submitSlot<String>(
          review,
          () => controller.generateCsr(
            slotNumber,
            algorithm,
            options.pinPolicy,
            options.touchPolicy,
            pin,
            key,
            subject,
            sans,
            usePinOnly,
            reuseExistingKey: reuse,
            review: review,
          ),
          S.current.pivGenerateCsrFailed,
          success: S.current.pivCsrGenerated,
          mutates: !reuse,
        );
        if (csr != null && mounted) _showCsrResultDialog(slotNumber, csr);
      }
    }

    void prevStep() {
      if (step == 0) {
        Get.back();
      } else {
        updateOptions(() => step--);
      }
    }

    AppDialog.show(
      PivDialog(
        child: StatefulBuilder(
          builder: (context, setDialogState) {
            updateOptions = setDialogState;
            final s = S.of(context);
            return PivFormSteps(
              title:
                  '$slotNumber · ${selfSigned ? s.pivSelfSignCertificate : s.pivGenerateCsr}',
              current: step,
              next: nextStep,
              back: prevStep,
              submit: selfSigned ? s.pivCreateCertificate : s.pivGenerateCsr,
              steps: [
                Step(
                  title: Text(
                    S.of(context).pivKeyOptions,
                    style: PivStyle.text(context, 14, bold: true),
                  ),
                  content: Padding(
                    padding: Spacing.top(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selfSigned
                              ? s.pivSelfSignedCertificateWarning
                              : s.pivCsrHint,
                          style: PivStyle.text(context, 13, secondary: true),
                        ),
                        const SizedBox(height: 12),
                        if (canReuse)
                          SwitchListTile.adaptive(
                            value: reuse,
                            onChanged: (v) => updateOptions(() => reuse = v),
                            title: Text(s.pivReuse),
                            subtitle: Text(
                              reuse ? s.pivWillKeepKey : s.pivWriteKeyWarning,
                            ),
                          ),
                        if (reuse) ...[
                          PivSlotPolicies(
                            slot: existing!,
                            supportsTouch: controller.supportsTouch,
                          ),
                          if (selected() == AlgorithmType.mldsa87)
                            Text(s.pivCertificateExportOnly),
                        ] else ...[
                          if (!canReuse && review.hasKey)
                            Text(
                              s.pivKeyNotReadable,
                              style: PivStyle.text(context, 13, bold: true),
                            ),
                          PivAlgorithmPicker(
                            value: options.algorithm,
                            algorithms: algorithms,
                            limitHint: _algorithmLimit,
                            onChanged: (a) =>
                                updateOptions(() => options.algorithm = a),
                          ),
                          Spacing.height(18),
                          DropdownButtonFormField(
                            isExpanded: true,
                            key: ValueKey(options.pinPolicy),
                            initialValue: options.pinPolicy,
                            items:
                                [
                                      PinPolicy.never,
                                      PinPolicy.once,
                                      PinPolicy.always,
                                    ]
                                    .map(
                                      (e) => DropdownMenuItem(
                                        value: e,
                                        child: Text(e.toString()),
                                      ),
                                    )
                                    .toList(),
                            onChanged: (value) =>
                                updateOptions(() => options.pinPolicy = value!),
                            decoration: InputDecoration(
                              labelText: S.of(context).pivPinPolicy,
                            ),
                            dropdownColor: Theme.of(context)
                                .colorScheme
                                .surface,
                          ),
                          if (controller.supportsTouch) ...[
                            Spacing.height(18),
                            DropdownButtonFormField(
                              isExpanded: true,
                              initialValue: options.touchPolicy,
                              items:
                                  [
                                        TouchPolicy.never,
                                        TouchPolicy.cached,
                                        TouchPolicy.always,
                                      ]
                                      .map(
                                        (e) => DropdownMenuItem(
                                          value: e,
                                          child: Text(e.toString()),
                                        ),
                                      )
                                      .toList(),
                              onChanged: (value) => updateOptions(
                                () => options.touchPolicy = value!,
                              ),
                              decoration: InputDecoration(
                                labelText: S.of(context).pivTouchPolicy,
                              ),
                              dropdownColor: Theme.of(context)
                                  .colorScheme
                                  .surface,
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
                Step(
                  title: Text(
                    selfSigned
                        ? S.of(context).pivCertificateSubjectAndExtensions
                        : S.of(context).pivCsrSubject,
                    style: PivStyle.text(context, 14, bold: true).copyWith(
                      color: step == 1
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
                  ),
                  content: Padding(
                    padding: Spacing.top(10),
                    child: Form(
                      key: subjectValidator.formKey,
                      child: Column(
                        children: [
                          PivSectionHeader(
                            icon: Icons.person_outline,
                            title: S.of(context).pivCertificateSubjectStep,
                            description: S.of(context).pivSubjectDescription,
                          ),
                          const SizedBox(height: 16),
                          ResponsiveGrid(
                            minWidth: 240,
                            maxColumns: 2,
                            children: [
                              TextFormField(
                                style: PivStyle.text(context, 12),
                                controller: subjectValidator.getController(
                                  'cn',
                                ),
                                validator: (value) => subjectValidator
                                    .getValidator<String>('cn')!(value?.trim()),
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                  labelStyle: PivStyle.text(
                                    context,
                                    12,
                                    secondary: true,
                                  ),
                                  labelText: S.of(context).pivCommonName,
                                ),
                              ),
                              TextFormField(
                                style: PivStyle.text(context, 12),
                                controller: subjectValidator.getController('c'),
                                validator: subjectValidator.getValidator('c'),
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                  labelStyle: PivStyle.text(
                                    context,
                                    12,
                                    secondary: true,
                                  ),
                                  labelText: S.of(context).pivCountryCode,
                                ),
                              ),
                              TextFormField(
                                style: PivStyle.text(context, 12),
                                controller: subjectValidator.getController('o'),
                                validator: subjectValidator.getValidator('o'),
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                  labelStyle: PivStyle.text(
                                    context,
                                    12,
                                    secondary: true,
                                  ),
                                  labelText: S.of(context).pivOrganization,
                                ),
                              ),
                              TextFormField(
                                style: PivStyle.text(context, 12),
                                controller: subjectValidator.getController(
                                  'sans',
                                ),
                                validator: subjectValidator.getValidator(
                                  'sans',
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                  labelStyle: PivStyle.text(
                                    context,
                                    12,
                                    secondary: true,
                                  ),
                                  labelText: S.of(context).pivDnsSans,
                                ),
                              ),
                              TextFormField(
                                style: PivStyle.text(context, 12),
                                controller: subjectValidator.getController(
                                  'ou',
                                ),
                                validator: subjectValidator.getValidator('ou'),
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                  labelStyle: PivStyle.text(
                                    context,
                                    12,
                                    secondary: true,
                                  ),
                                  labelText: S
                                      .of(context)
                                      .pivOrganizationalUnit,
                                ),
                              ),
                              if (selfSigned)
                                TextFormField(
                                  style: PivStyle.text(context, 12),
                                  controller: subjectValidator.getController(
                                    'validityDays',
                                  ),
                                  validator: subjectValidator.getValidator(
                                    'validityDays',
                                  ),
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 12,
                                    ),
                                    labelStyle: PivStyle.text(
                                      context,
                                      12,
                                      secondary: true,
                                    ),
                                    labelText: S.of(context).pivValidityDays,
                                  ),
                                ),
                            ],
                          ),
                          if (selfSigned)
                            ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              shape: const Border(),
                              title: Text(s.pivCertificateExtensions),
                              children: [
                                PivCertificateExtensions(
                                  showTitle: false,
                                  options: options,
                                  onChanged: updateOptions,
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                Step(
                  title: Text(
                    s.pivReviewChanges,
                    style: PivStyle.text(context, 14, bold: true),
                  ),
                  content: Padding(
                    padding: Spacing.top(10),
                    child: Form(
                      key: pinValidator.formKey,
                      child: Column(
                        children: [
                          summary(),
                          const SizedBox(height: 12),
                          Text(
                            subjectValidator.getController('cn')!.text.trim(),
                            style: PivStyle.text(context, 15, bold: true),
                          ),
                          if (selfSigned)
                            Text(
                              '${s.pivValidityDays} · ${subjectValidator.getController("validityDays")!.text}',
                            ),
                          if (selected() == AlgorithmType.mldsa87)
                            Text(s.pivCertificateExportOnly),
                          const SizedBox(height: 16),
                          if (!needsManagement())
                            _authPinField(pinValidator)
                          else
                            _buildManagementKeyAuthentication(
                              validator: pinValidator,
                              keyField: 'managementKey',
                              usePinOnly: usePinOnly,
                              onChanged: (value) =>
                                  updateOptions(() => usePinOnly = value),
                              requiresPin: true,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _showGenerateKeyDialog(String slotNumber) {
    controller.log.t('Call _PivPageState._showGenerateKeyDialog');
    final algorithms = controller.standaloneAlgorithms(slotNumber);
    AlgorithmType algorithm =
        slotNumber == '9D' && algorithms.contains(AlgorithmType.x25519)
        ? AlgorithmType.x25519
        : algorithms.first;
    PinPolicy pinPolicy = recommendedPivPinPolicy(slotNumber);
    TouchPolicy touchPolicy = TouchPolicy.never;
    bool usePinOnly = controller.pinOnlyMode;
    FormValidator validator = FormValidator();
    validator.addField(
      'pin',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(min: 6, max: 8)],
    );
    validator.addField(
      'managementKey',
      required: !usePinOnly,
      controller: TextEditingController(),
      validators: [
        LengthValidator(exact: 48, required: !usePinOnly),
        HexStringValidator(required: !usePinOnly),
      ],
    );

    final review = controller.reviewSlot(slotNumber);
    var step = 0;
    PivChangeSummary summary() => PivChangeSummary(
      review: review,
      pinPolicy: pinPolicy,
      touchPolicy: controller.supportsTouch ? touchPolicy : null,
      writesKey: true,
      writesCert: false,
      algorithm: algorithm,
    );
    AppDialog.show(
      PivDialog(
        child: StatefulBuilder(
          builder: (context, setDialogState) {
            final s = S.of(context);
            return PivFormSteps(
              title: '$slotNumber · ${_slotTitle(slotNumber)}',
              current: step,
              submit: s.pivGenerate,
              back: () {
                if (step == 0) {
                  Get.back();
                } else {
                  setDialogState(() => step = 0);
                }
              },
              next: () async {
                if (step == 0) {
                  setDialogState(() => step = 1);
                  return;
                }
                if (!validator.validateForm() ||
                    !_validateManagementKeyInput(
                      validator,
                      'managementKey',
                      usePinOnly,
                    )) {
                  return;
                }
                if (!await _confirmChanges(summary())) return;
                await _submitSlot<bool>(
                  review,
                  () => controller.generateKey(
                    slotNumber,
                    algorithm,
                    pinPolicy,
                    touchPolicy,
                    validator.getController('pin')!.text,
                    validator.getController('managementKey')!.text,
                    usePinOnly,
                    review: review,
                  ),
                  s.pivGenerateKeyFailed,
                  success: s.pivKeyGenerated,
                );
              },
              steps: [
                Step(
                  title: Text(s.pivGenerateKey),
                  content: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _slotUsageHint(slotNumber, AlgorithmType.eccp256),
                        style: PivStyle.text(context, 13, secondary: true),
                      ),
                      Spacing.height(16),
                      PivAlgorithmPicker(
                        value: algorithm,
                        algorithms: algorithms,
                        limitHint: _algorithmLimit,
                        onChanged: (a) => setDialogState(() => algorithm = a),
                      ),
                      Spacing.height(18),
                      DropdownButtonFormField(
                        isExpanded: true,
                        initialValue: pinPolicy,
                        items:
                            [PinPolicy.never, PinPolicy.once, PinPolicy.always]
                                .map(
                                  (e) => DropdownMenuItem(
                                    value: e,
                                    child: Text(e.toString()),
                                  ),
                                )
                                .toList(),
                        onChanged: (value) =>
                            setDialogState(() => pinPolicy = value!),
                        decoration: InputDecoration(
                          labelText: S.of(context).pivPinPolicy,
                        ),
                        dropdownColor: Theme.of(context).colorScheme.surface,
                      ),
                      if (controller.supportsTouch) ...[
                        Spacing.height(18),
                        DropdownButtonFormField(
                          isExpanded: true,
                          initialValue: touchPolicy,
                          items:
                              [
                                    TouchPolicy.never,
                                    TouchPolicy.cached,
                                    TouchPolicy.always,
                                  ]
                                  .map(
                                    (e) => DropdownMenuItem(
                                      value: e,
                                      child: Text(e.toString()),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (value) =>
                              setDialogState(() => touchPolicy = value!),
                          decoration: InputDecoration(
                            labelText: S.of(context).pivTouchPolicy,
                          ),
                          dropdownColor: Theme.of(context).colorScheme.surface,
                        ),
                      ],
                    ],
                  ),
                ),
                Step(
                  title: Text(s.pivReviewChanges),
                  content: Form(
                    key: validator.formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        summary(),
                        Spacing.height(18),
                        _buildManagementKeyAuthentication(
                          validator: validator,
                          keyField: 'managementKey',
                          usePinOnly: usePinOnly,
                          onChanged: (value) =>
                              setDialogState(() => usePinOnly = value),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _showCsrResultDialog(String slotNumber, String csr) {
    controller.log.t('Call _PivPageState._showCsrResultDialog');
    AppDialog.show(
      AppDialogSurface(
        child: SizedBox(
          width: AppDialogWidth.large,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppDialogHeader(title: S.current.pivCsrGenerated),
              Padding(
                padding: Spacing.all(24),
                child: SizedBox(
                  height: 260,
                  child: TextFormField(
                    initialValue: csr,
                    readOnly: true,
                    expands: true,
                    minLines: null,
                    maxLines: null,
                    style: Theme.of(context).textTheme.bodyMedium!
                        .copyWith(fontFamily: ConsoleStyle.mono),
                  ),
                ),
              ),
              AppDialogActions(
                children: [
                  AppDialogAction(
                    label: S.of(context).copy,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: csr));
                      Prompts.showPrompt(
                        S.current.pivCsrCopied,
                        PromptType.success,
                      );
                    },
                    secondary: false,
                    destructive: false,
                  ),
                  AppDialogAction(
                    label: S.of(context).save,
                    onPressed: () async {
                      await _savePivFile(
                        name: 'piv-$slotNumber',
                        extension: 'csr',
                        bytes: utf8.encode(csr),
                        mimeType: MimeType.text,
                      );
                    },
                    secondary: false,
                    destructive: false,
                  ),
                  AppDialogAction(
                    label: S.of(context).close,
                    onPressed: () => Get.back(),
                    secondary: true,
                    destructive: false,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCertificateResultDialog(
    String slotNumber,
    Uint8List cert,
    AlgorithmType algorithm,
  ) {
    controller.log.t('Call _PivPageState._showCertificateResultDialog');
    final pem = _certificatePem(cert);
    AppDialog.show(
      AppDialogSurface(
        child: SizedBox(
          width: AppDialogWidth.medium,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppDialogHeader(title: S.current.pivCertificateCreated),
              Padding(
                padding: Spacing.all(24),
                child: Text(
                  algorithm == AlgorithmType.mldsa87
                      ? S.of(context).pivCertificateExportOnly
                      : S.of(context).pivCertificateWritten(slotNumber),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              AppDialogActions(
                children: [
                  AppDialogAction(
                    label: S.of(context).pivCopyPem,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: pem));
                      Prompts.showPrompt(
                        S.current.pivCertificateCopied,
                        PromptType.success,
                      );
                    },
                    secondary: false,
                    destructive: false,
                  ),
                  AppDialogAction(
                    label: S.of(context).pivSavePem,
                    onPressed: () async {
                      await _savePivFile(
                        name: 'piv-$slotNumber',
                        extension: 'pem',
                        bytes: utf8.encode(pem),
                        mimeType: MimeType.text,
                      );
                    },
                    secondary: false,
                    destructive: false,
                  ),
                  AppDialogAction(
                    label: S.of(context).close,
                    onPressed: () => Get.back(),
                    secondary: true,
                    destructive: false,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _downloadAttestation(String slotNumber) async {
    controller.log.t('Call _PivPageState._downloadAttestation');
    AppLoaderOverlay.show();
    try {
      final certificate = await controller.attestKey(slotNumber);
      if (certificate == null || certificate.isEmpty) {
        Prompts.showPrompt(
          S.current.pivAttestationUnavailable,
          PromptType.danger,
        );
        return;
      }
      await _savePivFile(
        name: 'piv-attestation-${slotNumber.toLowerCase()}',
        extension: 'der',
        bytes: certificate,
      );
    } finally {
      AppLoaderOverlay.hide();
    }
  }

  void _showMoveKeyDialog(String sourceSlot) {
    controller.log.t('Call _PivPageState._showMoveKeyDialog');
    final source = int.parse(sourceSlot, radix: 16);
    final candidateSlots = <int>[0x9A, 0x9C, 0x9D, 0x9E, ..._retiredSlots()];
    final targets = candidateSlots
        .where(
          (slot) =>
              slot != source &&
              controller.slots[slot] == null &&
              !controller.hasCertificate(slot),
        )
        .toList(growable: false);
    if (targets.isEmpty) {
      Prompts.showPrompt(
        S.of(context).pivNoEmptyDestinationSlot,
        PromptType.warning,
      );
      return;
    }

    final review = controller.reviewSlot(sourceSlot);
    final destinations = {
      for (final slot in targets)
        slot: controller.reviewSlot(slot.toRadixString(16).toUpperCase()),
    };
    bool usePinOnly = controller.pinOnlyMode;
    var targetSlot = targets.first;
    final validator = FormValidator();
    validator.addField(
      'pin',
      required: usePinOnly,
      controller: TextEditingController(),
      validators: [LengthValidator(min: 6, max: 8, required: usePinOnly)],
    );
    validator.addField(
      'managementKey',
      required: !usePinOnly,
      controller: TextEditingController(),
      validators: [
        LengthValidator(exact: 48, required: !usePinOnly),
        HexStringValidator(required: !usePinOnly),
      ],
    );

    AppDialog.show(
      KeyboardSafeDialog(
        managesOwnScrolling: true,
        child: StatefulBuilder(
          builder: (context, setDialogState) => SizedBox(
            width: AppDialogWidth.medium,
            child: AppDialogColumn(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppDialogHeader(
                  title: S.of(context).pivMoveKeyFrom(sourceSlot),
                ),
                Padding(
                  padding: Spacing.all(24),
                  child: Form(
                    key: validator.formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          S.of(context).pivMoveKeyPrompt,
                          style: Theme.of(context).textTheme.bodySmall!
                              .copyWith(
                                color: Theme.of(context).colorScheme.onSurface
                                    .withAlpha(190),
                              ),
                        ),
                        Spacing.height(16),
                        DropdownButtonFormField<int>(
                          initialValue: targetSlot,
                          isExpanded: true,
                          dropdownColor: Theme.of(context).colorScheme.surface,
                          borderRadius: ConsoleStyle.control,
                          menuMaxHeight: 320,
                          style: PivStyle.monospace(context, 14),
                          icon: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: PivStyle.muted(context),
                          ),
                          decoration: InputDecoration(
                            labelText: S.of(context).pivDestinationSlot,
                            labelStyle: PivStyle.text(
                              context,
                              14,
                              secondary: true,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 14,
                            ),
                          ),
                          items: [
                            for (final slot in targets)
                              DropdownMenuItem(
                                value: slot,
                                child: Text(
                                  slot
                                      .toRadixString(16)
                                      .padLeft(2, '0')
                                      .toUpperCase(),
                                ),
                              ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setDialogState(() => targetSlot = value);
                            }
                          },
                        ),
                        Spacing.height(20),
                        _buildManagementKeyAuthentication(
                          validator: validator,
                          keyField: 'managementKey',
                          usePinOnly: usePinOnly,
                          onChanged: (value) =>
                              setDialogState(() => usePinOnly = value),
                        ),
                      ],
                    ),
                  ),
                ),
                AppDialogActions(
                  children: [
                    AppDialogAction(
                      label: S.of(context).cancel,
                      onPressed: () => Get.back(),
                      secondary: true,
                      destructive: false,
                    ),
                    AppDialogAction(
                      label: S.of(context).pivMoveKey,
                      onPressed: () async {
                        if (!validator.validateForm() ||
                            !_validateManagementKeyInput(
                              validator,
                              'managementKey',
                              usePinOnly,
                            )) {
                          return;
                        }
                        await _submitSlot<bool>(
                          review,
                          () => controller.moveKeyAuthenticated(
                            sourceSlot: sourceSlot,
                            targetSlot: targetSlot
                                .toRadixString(16)
                                .padLeft(2, '0')
                                .toUpperCase(),
                            pin: validator.getController('pin')!.text,
                            managementKey: validator
                                .getController('managementKey')!
                                .text,
                            usePinOnly: usePinOnly,
                            review: review,
                            destination: destinations[targetSlot],
                          ),
                          S.current.pivMoveKeyFailed,
                          success: S.current.pivKeyMoved,
                        );
                      },
                      secondary: false,
                      destructive: false,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDeleteDialog(String slotNumber) {
    controller.log.t('Call _PivPageState._showDeleteDialog');
    final review = controller.reviewSlot(slotNumber);
    bool usePinOnly = controller.pinOnlyMode;
    FormValidator validator = FormValidator();
    validator.addField(
      'pin',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(min: 6, max: 8)],
    );
    validator.addField(
      'managementKey',
      required: !usePinOnly,
      controller: TextEditingController(),
      validators: [
        LengthValidator(exact: 48, required: !usePinOnly),
        HexStringValidator(required: !usePinOnly),
      ],
    );

    AppDialog.show(
      KeyboardSafeDialog(
        managesOwnScrolling: true,
        child: StatefulBuilder(
          builder: (context, setDialogState) => SizedBox(
            width: AppDialogWidth.medium,
            child: AppDialogColumn(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppDialogHeader(
                  title: S.of(context).pivClearSlotTitle(slotNumber),
                ),
                Padding(
                  padding: Spacing.all(24),
                  child: Form(
                    key: validator.formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          [
                            S.of(context).pivClearSlotPrompt,
                            if (review.algorithm != null)
                              review.algorithm!.label,
                            if (review.subject != null) review.subject!,
                          ].join('\n'),
                          style: Theme.of(context).textTheme.bodySmall!
                              .copyWith(
                                color: Theme.of(context).colorScheme.error,
                              ),
                        ),
                        if (review.certificate != null)
                          TextButton.icon(
                            icon: const Icon(Icons.download),
                            label: Text(S.of(context).pivExportCertificate),
                            onPressed: () =>
                                _showExportDialog(review.certificate!),
                          ),
                        Spacing.height(16),
                        _buildManagementKeyAuthentication(
                          validator: validator,
                          keyField: 'managementKey',
                          usePinOnly: usePinOnly,
                          onChanged: (value) =>
                              setDialogState(() => usePinOnly = value),
                        ),
                      ],
                    ),
                  ),
                ),
                AppDialogActions(
                  children: [
                    AppDialogAction(
                      label: S.of(context).cancel,
                      onPressed: () => Get.back(),
                      secondary: true,
                      destructive: false,
                    ),
                    AppDialogAction(
                      label: S.of(context).pivClearSlot,
                      onPressed: () async {
                        if (!validator.validateForm()) return;
                        if (!_validateManagementKeyInput(
                          validator,
                          'managementKey',
                          usePinOnly,
                        )) {
                          return;
                        }
                        await _submitSlot<bool>(
                          review,
                          () => controller.clearSlotAuthenticated(
                            slot: slotNumber,
                            pin: validator.getController('pin')!.text,
                            managementKey: validator
                                .getController('managementKey')!
                                .text,
                            usePinOnly: usePinOnly,
                            review: review,
                          ),
                          S.current.pivClearSlotFailed,
                          success: S.current.pivSlotCleared,
                        );
                      },
                      secondary: false,
                      destructive: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
