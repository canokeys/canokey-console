import 'package:canokey_console/views/applets/piv/widgets/piv_management_key_authentication.dart';
import 'package:canokey_console/helper/widgets/responsive_grid.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_surface.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_macos_setup_dialog.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_slot_manager.dart';
import 'package:canokey_console/models/piv_self_sign_options.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_certificate_extensions.dart';
import 'package:canokey_console/helper/utils/piv_pin_retries.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:canokey_console/src/rust/api/crypto.dart';
import 'package:canokey_console/src/rust/api/piv_crypto.dart';

import 'package:canokey_console/controller/applets/piv/piv_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/admin_theme.dart';
import 'package:canokey_console/helper/theme/app_theme.dart';
import 'package:canokey_console/helper/utils/app_loader_overlay.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/helper/utils/serial_number.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/utils/ui_mixins.dart';
import 'package:canokey_console/helper/widgets/applet_disabled_screen.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/customized_button.dart';
import 'package:canokey_console/helper/widgets/customized_container.dart';
import 'package:canokey_console/helper/widgets/customized_text.dart';
import 'package:canokey_console/helper/widgets/field_validator.dart';
import 'package:canokey_console/helper/widgets/form_validator.dart';
import 'package:canokey_console/helper/widgets/input_pin_dialog.dart';
import 'package:canokey_console/helper/widgets/keyboard_safe_dialog.dart';
import 'package:canokey_console/helper/widgets/poll_canokey_screen.dart';
import 'package:canokey_console/helper/widgets/responsive.dart';
import 'package:canokey_console/helper/widgets/spacing.dart';
import 'package:canokey_console/helper/widgets/validators.dart';
import 'package:canokey_console/models/piv.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_pin_management_card.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_slot_list_item.dart';
import 'package:canokey_console/views/layout/layout.dart';
import 'package:convert/convert.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:canokey_console/helper/widgets/lucide_icons.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';
import 'package:share_plus/share_plus.dart';

class PivPage extends StatefulWidget {
  const PivPage({super.key});

  @override
  State<PivPage> createState() => _PivPageState();
}

class _PivPageState extends State<PivPage>
    with SingleTickerProviderStateMixin, UIMixin {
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
        Prompts.showPrompt(l10n.fileSaveFailed, ContentThemeColor.danger);
        return false;
      }
      Prompts.showPrompt(l10n.fileSaved, ContentThemeColor.success);
      return true;
    } catch (e) {
      Prompts.showPrompt(
        l10n.fileSaveFailedWithError(e),
        ContentThemeColor.danger,
      );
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
    if (algorithm == AlgorithmType.x25519) {
      return '$base ${S.of(context).pivX25519CertificateDisabled}';
    }
    if (algorithm.isMlKem) {
      return '$base ${S.of(context).pivPostQuantumCertificateGenerationDisabled}';
    }
    if (algorithm == AlgorithmType.ed25519 || algorithm == AlgorithmType.sm2) {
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

  Future<bool> _confirmOverwriteKey({
    required String slotNumber,
    required String action,
  }) async {
    final slot = controller.slots[int.parse(slotNumber, radix: 16)];
    // An empty slot in an old snapshot is not evidence that the card is empty.
    // Keep cached data visible, but require consent before replacing unknown state.
    if (slot == null &&
        controller.supportsMetadata &&
        controller.polled &&
        !controller.dataRefreshFailed) {
      return true;
    }

    final c = Completer<bool>();
    AppDialog.show(
      AppDialogSurface(
        child: SizedBox(
          width: AppDialogWidth.compact,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppDialogHeader(
                title: S.of(context).pivOverwriteKey,
                onClose: () {
                  if (!c.isCompleted) c.complete(false);
                  Get.back();
                },
              ),
              Divider(height: 0, thickness: 1),
              Padding(
                padding: Spacing.all(24),
                child: CustomizedText.bodyMedium(
                  S.of(context).pivOverwriteKeyPrompt(action, slotNumber),
                  color: contentTheme.danger,
                ),
              ),
              Divider(height: 0, thickness: 1),
              AppDialogActions(
                children: [
                  AppDialogAction(
                    label: S.of(context).cancel,
                    onPressed: () {
                      if (!c.isCompleted) c.complete(false);
                      Get.back();
                    },
                    secondary: true,
                    destructive: false,
                  ),
                  AppDialogAction(
                    label: S.of(context).pivOverwrite,
                    onPressed: () {
                      if (!c.isCompleted) c.complete(true);
                      Get.back();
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
    ).whenComplete(() {
      if (!c.isCompleted) c.complete(false);
    });
    return c.future;
  }

  @override
  Widget build(BuildContext context) {
    final mobile = ScreenMedia.getTypeFromWidth(
      MediaQuery.sizeOf(context).width,
    ).isMobile;
    return Theme(
      data: Theme.of(context).copyWith(
        scaffoldBackgroundColor: PivStyle.dark(context)
            ? const Color(0xff172129)
            : const Color(0xfff4f8fa),
      ),
      child: Layout(
        title: S.of(context).pivPageTitle,
        desktopTitle: Text(
          S.of(context).pivPageTitle,
          style: PivStyle.text(context, 15, bold: true),
        ),
        onRefresh: controller.refreshData,
        topActions: GetBuilder<PivController>(
          builder: (_) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (controller.hasLoadedData &&
                  controller.canConfigureAlgorithmIds)
                IconButton(
                  tooltip: S.of(context).pivAlgorithmIds,
                  onPressed: _showAlgorithmExtensionConfigDialog,
                  color: topBarTheme.onBackground,
                  icon: Icon(LucideIcons.settings),
                ),
              if (isWeb() || isIOSApp() || controller.dataRefreshFailed)
                IconButton(
                  tooltip: S.of(context).refresh,
                  onPressed: controller.refreshData,
                  color: topBarTheme.onBackground,
                  icon: Icon(LucideIcons.refreshCw),
                ),
            ],
          ),
        ),
        child: GetBuilder(
          init: controller,
          builder: (_) {
            if (controller.disabledMessage != null) {
              return AppletDisabledScreen(message: controller.disabledMessage!);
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
                          child: Text(
                            S.of(context).pivContinueManagementKeyChange,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }
            if (!controller.hasLoadedData) {
              return const PollCanoKeyScreen();
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (controller.dataRefreshFailed)
                  Padding(
                    padding: Spacing.all(16),
                    child: Text(S.of(context).pivDataRefreshIncomplete),
                  ),
                Padding(
                  padding: Spacing.x(flexSpacing),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      if (!mobile) ...[
                        Row(
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: PivStyle.primary.withValues(alpha: .14),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Icon(
                                Icons.verified_user_outlined,
                                size: 36,
                                color: PivStyle.primary,
                              ),
                            ),
                            const SizedBox(width: 22),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CustomizedText.headlineMedium(
                                    S.of(context).pivPageTitle,
                                    fontWeight: 700,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurface,
                                  ),
                                  const SizedBox(height: 6),
                                  CustomizedText.bodyMedium(
                                    S.of(context).pivPageDescription,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 26),
                      ],
                      PivSlotManager(
                        credentialSettings: PivPinManagementCard(
                          supportsTouch: controller.supportsTouch,
                          pinInfo: controller.pinInfo,
                          pinRetriesRemaining: controller.pinRetriesRemaining,
                          pukInfo: controller.pukInfo,
                          managementKeyAlgorithm:
                              controller.managementKeyAlgorithm,
                          managementKeyTouchPolicy:
                              controller.managementKeyTouchPolicy,
                          pinOnlyMode: controller.pinOnlyMode,
                          supportsPinOnlyMode: controller.supportsPinOnlyMode,
                          supportsPinRetryConfig:
                              controller.supportsPinRetryConfig,
                          canUnblockPin: controller.pinRetriesRemaining == 0,
                          flexSpacing: flexSpacing,
                          contentTheme: contentTheme,
                          credentialRetryValue: _credentialRetryValue,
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
                          onUnblockPin: () => _showChangePinDialog(
                            title: S.of(context).pivUnblockPin,
                            oldValueLabel: S.of(context).pivOldPUK,
                            newValueLabel: S.of(context).newPin,
                            prompt: S.of(context).pivUnblockPinPrompt,
                            validators: [LengthValidator(min: 6, max: 8)],
                            handler: controller.unblockPin,
                          ),
                          onChangeManagementKey: _showChangeManagementKeyDialog,
                          onSetPinRetries: _showSetPinRetriesDialog,
                          onTogglePinOnlyMode: controller.pinOnlyMode
                              ? _showDisablePinOnlyDialog
                              : _showEnablePinOnlyDialog,
                        ),
                        slots: controller.slots,
                        certificateAlgorithms: controller.certificates.map(
                          (slot, cert) =>
                              MapEntry(slot, _certificateKeySummary(cert)),
                        ),
                        keyMetadataSupported: controller.supportsMetadata,
                        retiredSlots: _retiredSlots(),
                        hasCertificate: controller.hasCertificate,
                        onOpenSlot: _showSlotDetailDialog,
                        onImportSlot: _showImportDialog,
                        onGenerateSlot: (slot) =>
                            _showGenerateDialog(slot, selfSigned: true),
                        onExportSlot: _exportSlotCertificate,
                        onSetupMac: () => showDialog<void>(
                          context: context,
                          barrierDismissible: false,
                          builder: (_) =>
                              PivMacOsSetupDialog(controller: controller),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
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
              Divider(height: 0, thickness: 1),
              Padding(
                padding: Spacing.all(24),
                child: Form(
                  key: validator.formKey,
                  child: Column(
                    children: [
                      CustomizedText.bodyMedium(prompt),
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
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.all(
                                Radius.circular(4),
                              ),
                              borderSide: BorderSide(
                                width: 1,
                                strokeAlign: 0,
                                color: AppTheme.theme.colorScheme.onSurface
                                    .withAlpha(80),
                              ),
                            ),
                            floatingLabelBehavior: FloatingLabelBehavior.auto,
                            suffixIcon: IconButton(
                              onPressed: () =>
                                  showOldPin.value = !showOldPin.value,
                              icon: Icon(
                                showOldPin.value
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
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
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.all(
                                Radius.circular(4),
                              ),
                              borderSide: BorderSide(
                                width: 1,
                                strokeAlign: 0,
                                color: AppTheme.theme.colorScheme.onSurface
                                    .withAlpha(80),
                              ),
                            ),
                            floatingLabelBehavior: FloatingLabelBehavior.auto,
                            suffixIcon: IconButton(
                              onPressed: () =>
                                  showNewPin.value = !showNewPin.value,
                              icon: Icon(
                                showNewPin.value
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Divider(height: 0, thickness: 1),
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

  String _credentialRetryValue(SlotInfo? info) {
    if (info == null) {
      return S.of(context).pivRetriesUnknown;
    }
    return S.of(context).pivRetries(info.remainingCount, info.retriesCount);
  }

  Widget _buildManagementKeyField(
    FormValidator validator,
    String field, {
    bool enabled = true,
    String? label,
  }) {
    return Row(
      children: [
        Expanded(
          child: TextFormField(
            onTap: SmartCard.eject,
            enabled: enabled,
            controller: validator.getController(field),
            validator: validator.getValidator(field),
            decoration: InputDecoration(
              labelText: label ?? S.of(context).pivManagementKey,
              border: outlineInputBorder,
            ),
          ),
        ),
        Spacing.width(8),
        CustomizedButton(
          onPressed: enabled
              ? () {
                  validator.getController(field)!.text =
                      '010203040506070801020304050607080102030405060708';
                }
              : null,
          elevation: 0,
          backgroundColor: ContentThemeColor.primary.color,
          minSize: WidgetStatePropertyAll(Size(104, 48)),
          child: CustomizedText.labelMedium(
            S.of(context).pivUseDefaultManagementKey,
            color: ContentThemeColor.primary.onColor,
          ),
        ),
      ],
    );
  }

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
        ContentThemeColor.danger,
      );
      return false;
    }
    return true;
  }

  Widget _buildManagementKeyAuthentication({
    required FormValidator validator,
    required String keyField,
    required bool usePinOnly,
    required ValueChanged<bool> onChanged,
    bool requiresPin = false,
    String? keyLabel,
  }) {
    Widget pinField() => TextFormField(
      key: const ValueKey('management-auth-pin'),
      onTap: SmartCard.eject,
      obscureText: true,
      controller: validator.getController('pin'),
      validator: validator.getValidator('pin'),
      decoration: InputDecoration(labelText: 'PIN', border: outlineInputBorder),
    );
    return PivManagementKeyAuthentication(
      pinProtected: controller.pinOnlyMode,
      usePinOnly: usePinOnly,
      onChanged: onChanged,
      pinField: pinField(),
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

    void addIdField(String name, int value) {
      validator.addField(
        name,
        required: true,
        controller: TextEditingController(text: value.toString()),
        validators: [IntValidator(min: 0, max: 255)],
      );
    }

    addIdField('ed25519', config.ed25519);
    addIdField('rsa3072', config.rsa3072);
    addIdField('rsa4096', config.rsa4096);
    addIdField('x25519', config.x25519);
    addIdField('secp256k1', config.secp256k1);
    addIdField('secp521r1', config.secp521r1);
    addIdField('sm2', config.sm2);
    addIdField('mldsa65', config.mldsa65);
    addIdField('mlkem768', config.mlkem768);
    if (config.mldsa44 case final id?) addIdField('mldsa44', id);
    if (config.mlkem512 case final id?) addIdField('mlkem512', id);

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
                Divider(height: 0, thickness: 1),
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
                              _buildAlgorithmIdField(
                                validator,
                                'ed25519',
                                'ED25519',
                              ),
                              _buildAlgorithmIdField(
                                validator,
                                'rsa3072',
                                'RSA3072',
                              ),
                              _buildAlgorithmIdField(
                                validator,
                                'rsa4096',
                                'RSA4096',
                              ),
                              _buildAlgorithmIdField(
                                validator,
                                'x25519',
                                'X25519',
                              ),
                              _buildAlgorithmIdField(
                                validator,
                                'secp256k1',
                                'SECP256K1',
                              ),
                              _buildAlgorithmIdField(
                                validator,
                                'secp521r1',
                                'SECP521R1',
                              ),
                              _buildAlgorithmIdField(validator, 'sm2', 'SM2'),
                              _buildAlgorithmIdField(
                                validator,
                                'mldsa65',
                                'ML-DSA-65',
                              ),
                              _buildAlgorithmIdField(
                                validator,
                                'mlkem768',
                                'ML-KEM-768',
                              ),
                              if (config.mldsa44 != null)
                                _buildAlgorithmIdField(
                                  validator,
                                  'mldsa44',
                                  AlgorithmType.mldsa44.label,
                                ),
                              if (config.mlkem512 != null)
                                _buildAlgorithmIdField(
                                  validator,
                                  'mlkem512',
                                  AlgorithmType.mlkem512.label,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Divider(height: 0, thickness: 1),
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
                        if (!validator.validateForm()) return;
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
                        final newConfig = PivAlgorithmExtensionConfig(
                          enabled: enabled,
                          additionalIds: config.additionalIds,
                          ed25519: idValue('ed25519'),
                          rsa3072: idValue('rsa3072'),
                          rsa4096: idValue('rsa4096'),
                          x25519: idValue('x25519'),
                          secp256k1: idValue('secp256k1'),
                          secp521r1: idValue('secp521r1'),
                          sm2: idValue('sm2'),
                          mldsa65: idValue('mldsa65'),
                          mlkem768: idValue('mlkem768'),
                          mldsa44: config.mldsa44 == null
                              ? null
                              : idValue('mldsa44'),
                          mlkem512: config.mlkem512 == null
                              ? null
                              : idValue('mlkem512'),
                        );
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
                                ContentThemeColor.danger,
                              );
                              return;
                            }
                            await controller.refreshAfterMutation();
                            Prompts.showPrompt(
                              successMessage,
                              ContentThemeColor.success,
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
        decoration: InputDecoration(
          labelText: label,
          border: outlineInputBorder,
        ),
      ),
    );
  }

  Widget _buildAlgorithmIdWarning() {
    final warningColor = contentTheme.warning;
    return Container(
      width: double.infinity,
      padding: Spacing.all(12),
      decoration: BoxDecoration(
        color: warningColor.withValues(alpha: 0.14),
        border: Border.all(color: warningColor.withValues(alpha: 0.75)),
        borderRadius: BorderRadius.circular(6),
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
                CustomizedText.bodyMedium(
                  S.of(context).pivModifyWithCaution,
                  fontWeight: 700,
                  color: warningColor,
                ),
                Spacing.height(4),
                CustomizedText.bodySmall(
                  S.of(context).pivAlgorithmIdsWarning,
                  color: contentTheme.onBackground,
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
                Divider(height: 0, thickness: 1),
                Padding(
                  padding: Spacing.all(24),
                  child: Form(
                    key: validator.formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CustomizedText.bodySmall(
                          S.of(context).pivSetPinPukRetriesPrompt,
                          color: contentTheme.danger,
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
                                  border: outlineInputBorder,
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
                                  border: outlineInputBorder,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Divider(height: 0, thickness: 1),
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
                                ContentThemeColor.danger,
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
                                  ? ContentThemeColor.warning
                                  : ContentThemeColor.success,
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
              Divider(height: 0, thickness: 1),
              Padding(
                padding: Spacing.all(24),
                child: Form(
                  key: validator.formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CustomizedText.bodySmall(
                        S.of(context).pivEnablePinProtectedManagementKeyPrompt,
                      ),
                      Spacing.height(12),
                      CustomizedText.bodySmall(
                        S.of(context).pivPrintedDataWarning,
                        color: contentTheme.danger,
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
              Divider(height: 0, thickness: 1),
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
                              ContentThemeColor.danger,
                            );
                            return;
                          }
                          await controller.refreshAfterMutation();
                          Prompts.showPrompt(
                            S.current.pivEnablePinProtectedManagementKeySuccess,
                            ContentThemeColor.success,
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
                Divider(height: 0, thickness: 1),
                Padding(
                  padding: Spacing.all(24),
                  child: Form(
                    key: validator.formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CustomizedText.bodySmall(
                          S
                              .of(context)
                              .pivDisablePinProtectedManagementKeyPrompt,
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
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                onTap: SmartCard.eject,
                                controller: validator.getController(
                                  'newManagementKey',
                                ),
                                validator: validator.getValidator(
                                  'newManagementKey',
                                ),
                                decoration: InputDecoration(
                                  labelText: S.of(context).pivNewManagementKey,
                                  border: outlineInputBorder,
                                ),
                              ),
                            ),
                            Spacing.width(8),
                            CustomizedButton(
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
                              elevation: 0,
                              backgroundColor: ContentThemeColor.primary.color,
                              minSize: WidgetStatePropertyAll(Size(92, 48)),
                              child: CustomizedText.labelMedium(
                                S.of(context).pivRandomManagementKey,
                                color: ContentThemeColor.primary.onColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Divider(height: 0, thickness: 1),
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
                                ContentThemeColor.danger,
                              );
                              return;
                            }
                            await controller.refreshAfterMutation();
                            Prompts.showPrompt(
                              S
                                  .current
                                  .pivDisablePinProtectedManagementKeySuccess,
                              ContentThemeColor.success,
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
                Divider(height: 0, thickness: 1),
                Padding(
                  padding: Spacing.all(24),
                  child: Form(
                    key: validator.formKey,
                    child: Column(
                      children: [
                        CustomizedText.bodyMedium(
                          S.of(context).pivChangeManagementKeyPrompt,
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
                          TextFormField(
                            controller: validator.getController('old'),
                            readOnly: true,
                            decoration: InputDecoration(
                              labelText: S.of(context).pivOldManagementKey,
                              border: outlineInputBorder,
                            ),
                          ),
                        if (controller.pendingManagementKeyRequiresPin)
                          TextFormField(
                            controller: validator.getController('pin'),
                            validator: validator.getValidator('pin'),
                            obscureText: true,
                            decoration: InputDecoration(
                              labelText: 'PIN',
                              border: outlineInputBorder,
                            ),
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
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                onTap: SmartCard.eject,
                                readOnly:
                                    controller.hasPendingManagementKeyChange,
                                controller: validator.getController('new'),
                                validator: validator.getValidator('new'),
                                decoration: InputDecoration(
                                  labelText: S.of(context).pivNewManagementKey,
                                  border: outlineInputBorder,
                                ),
                              ),
                            ),
                            Spacing.width(8),
                            CustomizedButton(
                              onPressed:
                                  controller.hasPendingManagementKeyChange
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
                              elevation: 0,
                              backgroundColor: ContentThemeColor.primary.color,
                              minSize: WidgetStatePropertyAll(Size(92, 48)),
                              child: CustomizedText.labelMedium(
                                S.of(context).pivRandomManagementKey,
                                color: ContentThemeColor.primary.onColor,
                              ),
                            ),
                          ],
                        ),
                        if (!controller.hasPendingManagementKeyChange &&
                            controller.supportsManagementKeyTouchPolicy) ...[
                          Spacing.height(16),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: CustomizedText.bodySmall(
                              S.of(context).pivTouchPolicy,
                              fontWeight: 600,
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
                Divider(height: 0, thickness: 1),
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
                              ContentThemeColor.danger,
                            );
                            return;
                          }
                          Navigator.pop(Get.context!);
                          Prompts.showPrompt(
                            S.of(Get.context!).successfullyChanged,
                            ContentThemeColor.success,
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
        Prompts.showPrompt(S.current.operationFailed, ContentThemeColor.danger);
      }
      return false;
    }
  }

  Widget _slotActionGroups(
    List<(String, String, List<Widget>)> groups,
  ) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = ((constraints.maxWidth + 10) / 220).floor().clamp(
        1,
        groups.length,
      );
      final width = (constraints.maxWidth - 10 * (columns - 1)) / columns;
      final textWidth = (width - 28 - 35).clamp(1.0, double.infinity);
      double measure(String text, TextStyle style) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: textWidth);
        final height = painter.height;
        painter.dispose();
        return height;
      }

      final headerHeight = groups
          .map(
            (group) =>
                measure(group.$1, PivStyle.text(context, 14, bold: true)) +
                5 +
                measure(group.$2, PivStyle.text(context, 11, secondary: true)),
          )
          .reduce(max)
          .ceilToDouble();
      return ResponsiveGrid(
        maxColumns: 4,
        minWidth: 210,
        children: [
          for (final group in groups)
            _slotActionSection(group.$1, group.$3, headerHeight: headerHeight),
        ],
      );
    },
  );

  Widget _slotActionSection(
    String title,
    List<Widget> actions, {
    required double headerHeight,
  }) {
    final s = S.of(context);
    final danger = title == s.pivDangerZone;
    final dangerColor = PivStyle.dark(context)
        ? Theme.of(context).colorScheme.error
        : const Color(0xffe73550);
    final (icon, description) = title == s.pivProvisioning
        ? (Icons.description_outlined, s.pivProvisioningDescription)
        : title == s.pivExport
        ? (Icons.file_upload_outlined, s.pivExportDescription)
        : danger
        ? (Icons.delete_outline, s.pivDangerDescription)
        : (Icons.key_outlined, s.pivKeyOperationsDescription);
    return PivSurface(
      danger: danger,
      tinted: !danger,
      padding: const EdgeInsets.all(14),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight:
              headerHeight + 18 + 2 * PivStyle.buttonHeight(context) + 10,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: headerHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    icon,
                    size: 23,
                    color: danger ? dangerColor : PivStyle.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: PivStyle.text(
                            context,
                            14,
                            bold: true,
                          ).copyWith(color: danger ? dangerColor : null),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          description,
                          style: PivStyle.text(context, 11, secondary: true),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            ResponsiveGrid(
              minWidth: 85,
              maxColumns: danger ? 1 : 2,
              children: actions,
            ),
          ],
        ),
      ),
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
    SlotInfo? _,
  ) async {
    controller.log.t('Call _PivPageState._showSlotDetailDialog');
    final slotId = int.parse(slotNumber, radix: 16);
    if (!await _loadSlotDetails(slotId) || !mounted) return;
    final slot = controller.slots[slotId];
    final certBytes = controller.certificateBytes[slotId];
    final certificate = controller.certificates[slotId];
    final isX25519Slot = slot?.algorithm == AlgorithmType.x25519;
    final isMlDsaSlot = slot?.algorithm.isMlDsa ?? false;
    final isMlKemSlot = slot?.algorithm.isMlKem ?? false;
    final canGenerateX25519Key =
        controller.supportsAlgorithm(AlgorithmType.x25519) &&
        slotNumber == '9D' &&
        (slot == null || isX25519Slot);
    final canGenerateStandaloneKey =
        controller.supportsAlgorithm(AlgorithmType.mlkem768) ||
        controller.supportsAlgorithm(AlgorithmType.mlkem512) ||
        controller.supportsAlgorithm(AlgorithmType.mldsa44) ||
        canGenerateX25519Key;
    final hasKnownAlgorithm = slot?.algorithm != AlgorithmType.unknown;
    final canGenerateCsr =
        hasKnownAlgorithm && !isX25519Slot && !isMlDsaSlot && !isMlKemSlot;
    final canSelfSign = hasKnownAlgorithm && !isX25519Slot && !isMlKemSlot;
    final provisioningActions = <Widget>[
      if (canGenerateCsr)
        _slotActionButton(
          text: S.of(context).pivGenerateCsr,
          onPressed: () {
            Navigator.pop(Get.context!);
            _showGenerateDialog(slotNumber, selfSigned: false);
          },
        ),
      if (canSelfSign)
        _slotActionButton(
          text: S.of(context).pivSelfSign,
          onPressed: () {
            Navigator.pop(Get.context!);
            _showGenerateDialog(slotNumber, selfSigned: true);
          },
        ),
      if (canGenerateStandaloneKey)
        _slotActionButton(
          text: S.of(context).pivGenerateKey,
          onPressed: () {
            Navigator.pop(Get.context!);
            _showGenerateKeyDialog(slotNumber);
          },
        ),
      _slotActionButton(
        text: S.of(context).pivImport,
        onPressed: () {
          Navigator.pop(Get.context!);
          _showImportDialog(slotNumber);
        },
      ),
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
          isMlKemSlot &&
          controller.supportsAlgorithm(slot.algorithm))
        _slotActionButton(
          text: S.of(context).pivDecapsulateFile,
          onPressed: () {
            Navigator.pop(Get.context!);
            _decapsulateFile(slotNumber, slot.algorithm);
          },
        ),
      if (slot != null &&
          hasKnownAlgorithm &&
          slot.algorithm != AlgorithmType.x25519 &&
          !isMlKemSlot) ...[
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
        if (!isMlDsaSlot)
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
    final s = S.of(context);
    final scroll = ScrollController();
    await AppDialog.show(
      PivDialog(
        child: SizedBox(
          width: 1040,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * .90,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 16, 18),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: PivStyle.dark(context)
                              ? const Color(0xff19483e)
                              : const Color(0xffd7faf0),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Text(
                          slotNumber,
                          style: PivStyle.text(context, 24, bold: true),
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 18,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  Localizations.localeOf(
                                            context,
                                          ).languageCode ==
                                          'en'
                                      ? title
                                      : '${pivSlotDisplayName(title)}（${pivSlotEnglishName(slotNumber)}）',
                                  style: PivStyle.text(context, 21, bold: true),
                                ),
                                PivStatus(
                                  slot != null || certBytes != null
                                      ? s.pivStatusConfigured
                                      : (controller.supportsMetadata
                                            ? s.pivStatusEmpty
                                            : s.pivStatusUnknown),
                                  active: slot != null || certBytes != null,
                                ),
                              ],
                            ),
                            if (slot != null) ...[
                              const SizedBox(height: 7),
                              Text(
                                _slotUsageHint(slotNumber, slot.algorithm),
                                style: PivStyle.text(
                                  context,
                                  12,
                                  secondary: true,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: s.close,
                        onPressed: () => Navigator.pop(Get.context!),
                        icon: Icon(
                          Icons.close,
                          size: 20,
                          color: PivStyle.ink(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: Scrollbar(
                    controller: scroll,
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      controller: scroll,
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (slot != null) ...[
                            PivSlotPolicies(
                              supportsTouch: controller.supportsTouch,
                              slot: slot,
                              hasCertificate: certBytes != null,
                            ),
                            const SizedBox(height: 16),
                          ],
                          PivSurface(
                            padding: EdgeInsets.zero,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: PivSectionHeader(
                                    icon: Icons.description_outlined,
                                    title: s.pivCertificateInfo,
                                    description:
                                        s.pivCertificateInfoDescription,
                                    trailing: certBytes == null
                                        ? null
                                        : PivButton(
                                            label: s.pivViewCertificate,
                                            icon: Icons.description_outlined,
                                            compact: true,
                                            onPressed: () =>
                                                _showCertificatePemDialog(
                                                  certBytes,
                                                ),
                                          ),
                                  ),
                                ),
                                Divider(
                                  height: 1,
                                  color: PivStyle.border(context),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    18,
                                    8,
                                    18,
                                    14,
                                  ),
                                  child:
                                      certificate == null || certBytes == null
                                      ? Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                          ),
                                          child: Text(
                                            certBytes == null
                                                ? s.pivNoCertificate
                                                : s.pivCertificatePresent,
                                            style: PivStyle.text(
                                              context,
                                              13,
                                              secondary: true,
                                            ),
                                          ),
                                        )
                                      : ResponsiveGrid(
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
                                                  _certificateKeySummary(
                                                    certificate,
                                                  ),
                                                ),
                                                _certificateDetail(
                                                  s.pivSignatureAlgorithm,
                                                  certificate
                                                      .signatureAlgorithmName,
                                                ),
                                                _certificateDetail(
                                                  s.pivSha256Fingerprint,
                                                  _sha256Fingerprint(certBytes),
                                                ),
                                                _certificateDetail(
                                                  s.pivCertificateSize,
                                                  _formatBytes(
                                                    certBytes.length,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          PivSurface(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                PivSectionHeader(
                                  icon: Icons.settings_outlined,
                                  title: s.actions,
                                  description: s.pivActionsDescription,
                                ),
                                const SizedBox(height: 14),
                                _slotActionGroups([
                                  (
                                    s.pivProvisioning,
                                    s.pivProvisioningDescription,
                                    provisioningActions,
                                  ),
                                  if (exportActions.isNotEmpty)
                                    (
                                      s.pivExport,
                                      s.pivExportDescription,
                                      exportActions,
                                    ),
                                  if (diagnosticActions.isNotEmpty)
                                    (
                                      s.pivDiagnostics,
                                      s.pivKeyOperationsDescription,
                                      diagnosticActions,
                                    ),
                                  if (dangerActions.isNotEmpty)
                                    (
                                      s.pivDangerZone,
                                      s.pivDangerDescription,
                                      dangerActions,
                                    ),
                                ]),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 16),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: PivButton(
                      label: s.close,
                      onPressed: () => Navigator.pop(Get.context!),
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
                        label: MaterialLocalizations.of(
                          context,
                        ).copyButtonLabel,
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
              Divider(height: 0, thickness: 1),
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
        ContentThemeColor.danger,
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
              Divider(height: 0, thickness: 1),
              Padding(
                padding: Spacing.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomizedText.bodySmall(
                      S.of(context).pivAlgorithmValue(algorithm),
                    ),
                    Spacing.height(16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CustomizedButton.rounded(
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
                          elevation: 0,
                          padding: Spacing.xy(20, 16),
                          backgroundColor: contentTheme.primary,
                          child: CustomizedText.labelMedium(
                            'DER',
                            color: contentTheme.onPrimary,
                          ),
                        ),
                        Spacing.width(12),
                        CustomizedButton.rounded(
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
                          elevation: 0,
                          padding: Spacing.xy(20, 16),
                          backgroundColor: contentTheme.primary,
                          child: CustomizedText.labelMedium(
                            'PEM',
                            color: contentTheme.onPrimary,
                          ),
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
            Divider(height: 0, thickness: 1),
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
                      decoration: InputDecoration(
                        labelText: 'PIN',
                        border: outlineInputBorder,
                      ),
                    ),
                    Spacing.height(16),
                    TextFormField(
                      controller: validator.getController('message'),
                      validator: validator.getValidator('message'),
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: S.of(context).pivMessage,
                        border: outlineInputBorder,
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
                                  child: CustomizedText.bodyMedium(
                                    S.of(context).pivSignatureHex,
                                    fontWeight: 600,
                                  ),
                                ),
                                Spacing.height(8),
                                Container(
                                  width: double.infinity,
                                  constraints: BoxConstraints(maxHeight: 120),
                                  padding: Spacing.all(12),
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: contentTheme.cardBorder,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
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
            Divider(height: 0, thickness: 1),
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
                          ContentThemeColor.danger,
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

  Future<void> _decapsulateFile(
    String slotNumber,
    AlgorithmType algorithm,
  ) async {
    final files = await FilePicker.pickFiles();
    final file = files.firstOrNull;
    if (file == null || !mounted) return;
    final ciphertext = await file.xFile.readAsBytes();
    if (!mounted) return;
    final s = S.of(context);
    final length = algorithm.ciphertextLength!;
    if (ciphertext.length != length) {
      Prompts.showPrompt(
        s.pivInvalidCiphertextLength(length),
        ContentThemeColor.danger,
      );
      return;
    }
    final navigator = Navigator.of(context);
    InputPinDialog.show(
      title: s.pivDecapsulateFile,
      label: 'PIN',
      prompt: s.pivOperationRequiresPin,
      validators: [LengthValidator(min: 6, max: 8)],
      onSubmit: (pin, _) async {
        final secret = await controller.decapsulate(
          slotNumber,
          pin,
          ciphertext,
          algorithm,
        );
        if (secret == null) {
          Prompts.showPrompt(s.operationFailed, ContentThemeColor.danger);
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
                Divider(height: 0, thickness: 1),
                Padding(
                  padding: Spacing.all(24),
                  child: Form(
                    key: validator.formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CustomizedText.bodySmall(
                          S.of(context).pivSignFilePrompt,
                        ),
                        Spacing.height(16),
                        TextFormField(
                          autofocus: true,
                          onTap: SmartCard.eject,
                          obscureText: true,
                          controller: validator.getController('pin'),
                          validator: validator.getValidator('pin'),
                          decoration: InputDecoration(
                            labelText: 'PIN',
                            border: outlineInputBorder,
                          ),
                        ),
                        Spacing.height(16),
                        Row(
                          children: [
                            Expanded(
                              child: CustomizedText.bodyMedium(
                                selectedFileName.value.isEmpty
                                    ? S.of(context).pivNoFileSelected
                                    : selectedFileName.value,
                              ),
                            ),
                            Spacing.width(12),
                            CustomizedButton.rounded(
                              onPressed: () async {
                                final result = await FilePicker.pickFiles();
                                final file = result.firstOrNull;
                                if (file == null) return;
                                selectedFileName.value = file.name;
                                selectedBytes = await file.xFile.readAsBytes();
                              },
                              elevation: 0,
                              backgroundColor: contentTheme.primary,
                              child: CustomizedText.labelMedium(
                                S.of(context).select,
                                color: contentTheme.onPrimary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Divider(height: 0, thickness: 1),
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
                            ContentThemeColor.danger,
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
                              ContentThemeColor.danger,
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
                Divider(height: 0, thickness: 1),
                Padding(
                  padding: Spacing.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CustomizedText.bodySmall(
                        S.of(context).pivVerifyFileSignaturePrompt,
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
                        CustomizedText.bodyMedium(
                          verifyResult.value,
                          color:
                              verifyResult.value ==
                                  S.current.pivSignatureVerified
                              ? contentTheme.success
                              : contentTheme.danger,
                        ),
                      ],
                    ],
                  ),
                ),
                Divider(height: 0, thickness: 1),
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
                            ContentThemeColor.danger,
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
              CustomizedText.bodySmall(label, fontWeight: 600),
              Spacing.height(4),
              CustomizedText.bodyMedium(
                value.isEmpty ? S.of(context).pivNotSelected : value,
              ),
            ],
          ),
        ),
        Spacing.width(12),
        CustomizedButton.rounded(
          onPressed: onPick,
          elevation: 0,
          backgroundColor: contentTheme.primary,
          child: CustomizedText.labelMedium(
            S.of(context).select,
            color: contentTheme.onPrimary,
          ),
        ),
      ],
    );
  }

  void _showImportDialog(String slotNumber) {
    controller.log.t('Call _PivPageState._showImportDialog');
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
        Prompts.showPrompt(importErrors.first, ContentThemeColor.danger);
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

      if (slotNumber != '9D' && algorithm == AlgorithmType.x25519) {
        importErrors.add(S.of(context).pivX25519OnlyIn9D);
      }
      if (certBytes != null &&
          hasKey.value &&
          !certificateMatchesSelectedKey()) {
        importErrors.add(S.of(context).pivCertificateDoesNotMatchPrivateKey);
      }
      if (certBytes != null && algorithm == AlgorithmType.x25519) {
        importErrors.add(S.of(context).pivX25519CannotUseCertificate);
      }

      if (hasKey.value && _slotHasKey(slotNumber)) {
        importWarnings.add(S.of(context).pivImportWillReplacePrivateKey);
      }
      if (certBytes != null && _slotHasCertificate(slotNumber)) {
        importWarnings.add(S.of(context).pivImportWillReplaceCertificate);
      }
      if (certBytes != null && !hasKey.value && _slotHasKey(slotNumber)) {
        importWarnings.add(S.of(context).pivCertificateOnlyKeepsPrivateKey);
      }
      if (certBytes == null &&
          hasKey.value &&
          _slotHasCertificate(slotNumber)) {
        importWarnings.add(S.of(context).pivKeyOnlyKeepsCertificate);
      }
    }

    Future<void> nextStep() async {
      if (step.value == 0) {
        if (!authValidator.validateForm()) return;
        if (!_validateManagementKeyInput(
          authValidator,
          'managementKey',
          usePinOnly,
        )) {
          return;
        }
        setState(() => step.value++);
        return;
      }
      if (step.value == 1) {
        if (!hasCert.value && !hasKey.value) {
          Prompts.showPrompt(
            S.of(context).pivSelectCertificateOrKeyFirst,
            ContentThemeColor.danger,
          );
          return;
        }
        if (!validateSelectedImport()) {
          return;
        }
        setState(() => step.value++);
        return;
      }
      if (step.value == 2) {
        setState(() => step.value++);
        return;
      }

      if (!validateSelectedImport()) {
        return;
      }

      if (hasKey.value &&
          !await _confirmOverwriteKey(
            slotNumber: slotNumber,
            action: S.of(context).pivImportingPrivateKey,
          )) {
        return;
      }

      AppLoaderOverlay.show();
      final seed = pqSeed;
      final seedCopy = seed == null
          ? null
          : (seed.$1, Uint8List.fromList(seed.$2));
      try {
        await SmartCard.processSequence(() async {
          final importSuccess = await controller.importAuthenticated(
            slot: slotNumber,
            pin: authValidator.getController('pin')!.text,
            managementKey: authValidator.getController('managementKey')!.text,
            usePinOnly: usePinOnly,
            privateKey: privateKey,
            pqSeed: seedCopy,
            cert: certBytes,
            pinPolicy: pinPolicy,
            touchPolicy: touchPolicy,
          );
          if (!importSuccess) {
            Prompts.showPrompt(
              S.current.pivImportFailed,
              ContentThemeColor.danger,
            );
            return;
          }

          await controller.refreshAfterMutation();
          Prompts.showPrompt(
            S.current.pivImportSucceeded,
            ContentThemeColor.success,
          );
          Navigator.pop(Get.context!);
        });
      } finally {
        seedCopy?.$2.fillRange(0, seedCopy.$2.length, 0);
        AppLoaderOverlay.hide();
      }
    }

    void prevStep() {
      if (step.value == 0) {
        Get.back();
      } else if (step.value > 0) {
        setState(() => step.value--);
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
          () => SizedBox(
            width: AppDialogWidth.medium,
            child: Stepper(
              currentStep: step.value,
              onStepContinue: nextStep,
              onStepCancel: prevStep,
              controlsBuilder: (BuildContext context, ControlsDetails details) {
                return Row(
                  children: <Widget>[
                    CustomizedButton.rounded(
                      onPressed: () => AppDialogSurface.run(context, nextStep),
                      elevation: 0,
                      backgroundColor: ContentThemeColor.primary.color,
                      child: CustomizedText.labelMedium(
                        step.value == 3
                            ? S.of(context).pivImport
                            : S.of(context).next,
                        color: ContentThemeColor.primary.onColor,
                      ),
                    ),
                    Spacing.width(12),
                    CustomizedButton.rounded(
                      onPressed: details.onStepCancel,
                      elevation: 0,
                      backgroundColor: ContentThemeColor.secondary.color,
                      child: CustomizedText.labelMedium(
                        step.value == 0
                            ? S.of(context).cancel
                            : S.of(context).back,
                        color: ContentThemeColor.secondary.onColor,
                      ),
                    ),
                  ],
                );
              },
              steps: [
                Step(
                  title: Text(S.of(context).pivVerifyPinAndManagementKey),
                  content: StatefulBuilder(
                    builder: (context, setDialogState) => Form(
                      key: authValidator.formKey,
                      child: Column(
                        children: [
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
                    child: CustomizedContainer.bordered(
                      child: Center(
                        heightFactor: 1.2,
                        child: Padding(
                          padding: Spacing.all(8),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Icon(LucideIcons.uploadCloud, size: 24),
                              CustomizedContainer(
                                width: 340,
                                alignment: Alignment.center,
                                paddingAll: 0,
                                child: CustomizedText.titleMedium(
                                  S.of(context).pivSelectFilePrompt,
                                  fontWeight: 600,
                                  muted: true,
                                  fontSize: 18,
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              if (selected.value &&
                                  !hasCert.value &&
                                  !hasKey.value)
                                CustomizedContainer(
                                  alignment: Alignment.center,
                                  child: CustomizedText.titleMedium(
                                    parseMessage.value.isEmpty
                                        ? S.of(context).pivSelectFileHint
                                        : parseMessage.value,
                                    muted: true,
                                    fontWeight: 500,
                                    fontSize: 12,
                                    textAlign: TextAlign.center,
                                    color: contentTheme.danger,
                                  ),
                                ),
                              if (importErrors.isNotEmpty) ...[
                                Spacing.height(8),
                                for (final message in importErrors)
                                  CustomizedText.bodySmall(
                                    message,
                                    color: contentTheme.danger,
                                    textAlign: TextAlign.center,
                                  ),
                              ],
                              if (importErrors.isEmpty &&
                                  importWarnings.isNotEmpty) ...[
                                Spacing.height(8),
                                for (final message in importWarnings)
                                  CustomizedText.bodySmall(
                                    message,
                                    color: contentTheme.warning,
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
                                    child: Text(
                                      S.of(context).pivSelectSeedFile,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Step(
                  title: Text(
                    controller.supportsTouch
                        ? S.of(context).pivPinAndTouchPolicy
                        : S.of(context).pivPinPolicy,
                  ),
                  content: Column(
                    children: [
                      CustomizedText.bodySmall(
                        _slotUsageHint(
                          slotNumber,
                          selectedAlgorithm() ?? AlgorithmType.eccp256,
                        ),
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
                        dropdownColor: contentTheme.background,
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
                          dropdownColor: contentTheme.background,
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
                      CustomizedText.bodyMedium(
                        '${S.of(context).pivPrivateKey}: ${hasKey.value ? keySummary() : S.of(context).pivEmpty}',
                      ),
                      Spacing.height(8),
                      if (cert != null)
                        CustomizedText.bodyMedium(
                          '${S.of(context).pivCertificate}: ${cert!.subject != "" ? cert!.subject : S.of(context).pivEmpty}',
                        ),
                      if (cert != null) ...[
                        Spacing.height(8),
                        CustomizedText.bodyMedium(
                          '${S.of(context).pivCertificateKey}: ${_certificateKeySummary(cert!)}',
                        ),
                      ],
                      if (certBytes != null && hasKey.value) ...[
                        Spacing.height(8),
                        CustomizedText.bodyMedium(
                          certificateMatchesSelectedKey()
                              ? S.of(context).pivCertificateMatchesPrivateKey
                              : S.of(context).pivCertificateMismatchPrivateKey,
                          color: certificateMatchesSelectedKey()
                              ? contentTheme.success
                              : contentTheme.danger,
                        ),
                      ],
                      if (importWarnings.isNotEmpty) ...[
                        Spacing.height(12),
                        for (final message in importWarnings) ...[
                          CustomizedText.bodySmall(
                            message,
                            color: contentTheme.warning,
                          ),
                          Spacing.height(4),
                        ],
                      ],
                      Spacing.height(8),
                      CustomizedText.bodyMedium(
                        '${S.of(context).pivPinPolicy}: $pinPolicy',
                      ),
                      if (controller.supportsTouch) ...[
                        Spacing.height(8),
                        CustomizedText.bodyMedium(
                          '${S.of(context).pivTouchPolicy}: $touchPolicy',
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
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
    );

    Future<void> nextStep() async {
      if (step == 0) {
        if (!pinValidator.validateForm()) {
          return;
        }
        updateOptions(() => step++);
        return;
      }
      if (step == 1) {
        updateOptions(() => step++);
        return;
      }
      if (!subjectValidator.validateForm()) return;
      if (!_validateManagementKeyInput(
        pinValidator,
        'managementKey',
        usePinOnly,
      )) {
        return;
      }
      if (!await _confirmOverwriteKey(
        slotNumber: slotNumber,
        action: selfSigned
            ? S.of(context).pivCreatingSelfSignedCertificate
            : S.of(context).pivGeneratingCsr,
      )) {
        return;
      }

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

      AppLoaderOverlay.show();
      try {
        await SmartCard.processSequence(() async {
          if (selfSigned) {
            final validityDays =
                int.tryParse(
                  subjectValidator.getController('validityDays')!.text.trim(),
                ) ??
                365;
            final cert = await controller.generateSelfSignedCertificate(
              slotNumber,
              options.algorithm,
              options.pinPolicy,
              options.touchPolicy,
              pinValidator.getController('pin')!.text,
              pinValidator.getController('managementKey')!.text,
              subject,
              sans,
              validityDays,
              usePinOnly,
              keyUsage: options.keyUsage,
              keyUsageCritical: options.keyUsageCritical,
              extendedKeyUsage: options.extendedKeyUsage.toList(),
              includeBasicConstraints: options.includeBasicConstraints,
            );
            if (cert == null) {
              Prompts.showPrompt(
                S.current.pivCreateCertificateFailed,
                ContentThemeColor.danger,
              );
              return;
            }
            await controller.refreshAfterMutation();
            Navigator.pop(Get.context!);
            _showCertificateResultDialog(slotNumber, cert);
          } else {
            final csr = await controller.generateCsr(
              slotNumber,
              options.algorithm,
              options.pinPolicy,
              options.touchPolicy,
              pinValidator.getController('pin')!.text,
              pinValidator.getController('managementKey')!.text,
              subject,
              sans,
              usePinOnly,
            );
            if (csr == null) {
              Prompts.showPrompt(
                S.current.pivGenerateCsrFailed,
                ContentThemeColor.danger,
              );
              return;
            }

            await controller.refreshAfterMutation();
            Prompts.showPrompt(
              S.current.pivCsrGenerated,
              ContentThemeColor.success,
            );
            Navigator.pop(Get.context!);
            _showCsrResultDialog(slotNumber, csr);
          }
        });
      } finally {
        AppLoaderOverlay.hide();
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
            return SizedBox(
              width: 720,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            selfSigned
                                ? S.of(context).pivSelfSignCertificate
                                : S.of(context).pivGenerateCsr,
                            style: PivStyle.text(context, 16, bold: true),
                          ),
                        ),
                        IconButton(
                          tooltip: S.of(context).close,
                          onPressed: () => Get.back(),
                          icon: Icon(
                            Icons.close,
                            size: 19,
                            color: PivStyle.muted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 0, thickness: 1),
                  Flexible(
                    child: Stepper(
                      currentStep: step,
                      margin: const EdgeInsets.symmetric(horizontal: 20),
                      connectorThickness: 1,
                      onStepContinue: nextStep,
                      onStepCancel: prevStep,
                      stepIconBuilder: (stepIndex, stepState) {
                        final active = stepIndex == step;
                        return Container(
                          width: 32,
                          height: 32,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: active
                                ? ContentThemeColor.primary.color
                                : AppTheme.theme.colorScheme.onSurface
                                      .withAlpha(96),
                            shape: BoxShape.circle,
                          ),
                          child: CustomizedText.labelMedium(
                            '${stepIndex + 1}',
                            color: active
                                ? ContentThemeColor.primary.onColor
                                : AppTheme.theme.colorScheme.surface,
                            fontWeight: 600,
                          ),
                        );
                      },
                      controlsBuilder: (_, _) => const SizedBox.shrink(),
                      steps: [
                        Step(
                          isActive: step == 0,
                          state: step == 0
                              ? StepState.editing
                              : StepState.indexed,
                          title: Text(
                            S.of(context).pivVerifyPinAndManagementKey,
                            style: PivStyle.text(context, 14, bold: true),
                          ),
                          content: Padding(
                            padding: Spacing.top(10),
                            child: Form(
                              key: pinValidator.formKey,
                              child: Column(
                                children: [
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
                        Step(
                          isActive: step == 1,
                          state: step == 1
                              ? StepState.editing
                              : StepState.indexed,
                          title: Text(
                            S.of(context).pivKeyOptions,
                            style: PivStyle.text(context, 14, bold: true),
                          ),
                          content: Padding(
                            padding: Spacing.top(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CustomizedText.bodySmall(
                                  selfSigned
                                      ? S
                                            .of(context)
                                            .pivSelfSignedCertificateWarning
                                      : S.of(context).pivCsrGenerationPrompt,
                                  color: contentTheme.onBackground.withAlpha(
                                    180,
                                  ),
                                ),
                                Spacing.height(12),
                                DropdownButtonFormField(
                                  isExpanded: true,
                                  key: ValueKey(options.algorithm),
                                  initialValue: options.algorithm,
                                  items:
                                      [
                                            AlgorithmType.eccp256,
                                            AlgorithmType.eccp384,
                                            AlgorithmType.eccp521,
                                            AlgorithmType.secp256k1,
                                            AlgorithmType.sm2,
                                            AlgorithmType.ed25519,
                                            if (selfSigned) ...[
                                              AlgorithmType.mldsa65,
                                              AlgorithmType.mldsa44,
                                            ],
                                            AlgorithmType.rsa2048,
                                            AlgorithmType.rsa3072,
                                            AlgorithmType.rsa4096,
                                          ]
                                          .where(controller.supportsAlgorithm)
                                          .map(
                                            (e) => DropdownMenuItem(
                                              value: e,
                                              child: Text(e.label),
                                            ),
                                          )
                                          .toList(),
                                  onChanged: (value) => updateOptions(
                                    () => options.algorithm = value!,
                                  ),
                                  decoration: InputDecoration(
                                    labelText: S.of(context).pivAlgorithm,
                                  ),
                                  dropdownColor: contentTheme.background,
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
                                              child: Text(
                                                e.toString(),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          )
                                          .toList(),
                                  onChanged: (value) => updateOptions(
                                    () => options.pinPolicy = value!,
                                  ),
                                  decoration: InputDecoration(
                                    labelText: S.of(context).pivPinPolicy,
                                  ),
                                  dropdownColor: contentTheme.background,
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
                                                child: Text(
                                                  e.toString(),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            )
                                            .toList(),
                                    onChanged: (value) => updateOptions(
                                      () => options.touchPolicy = value!,
                                    ),
                                    decoration: InputDecoration(
                                      labelText: S.of(context).pivTouchPolicy,
                                    ),
                                    dropdownColor: contentTheme.background,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        Step(
                          isActive: step == 2,
                          state: step == 2
                              ? StepState.editing
                              : StepState.indexed,
                          title: Text(
                            selfSigned
                                ? S
                                      .of(context)
                                      .pivCertificateSubjectAndExtensions
                                : S.of(context).pivCsrSubject,
                            style: PivStyle.text(context, 14, bold: true)
                                .copyWith(
                                  color: step == 2 ? PivStyle.primary : null,
                                ),
                          ),
                          content: Padding(
                            padding: Spacing.top(10),
                            child: Form(
                              key: subjectValidator.formKey,
                              child: Column(
                                children: [
                                  if (selfSigned) ...[
                                    StatefulBuilder(
                                      builder: (context, setExtensionsState) =>
                                          PivCertificateExtensions(
                                            options: options,
                                            onChanged: setExtensionsState,
                                          ),
                                    ),
                                    const SizedBox(height: 16),
                                  ],
                                  PivSectionHeader(
                                    icon: Icons.person_outline,
                                    title: S
                                        .of(context)
                                        .pivCertificateSubjectStep,
                                    description: S
                                        .of(context)
                                        .pivSubjectDescription,
                                  ),
                                  const SizedBox(height: 16),
                                  ResponsiveGrid(
                                    minWidth: 240,
                                    maxColumns: 2,
                                    children: [
                                      TextFormField(
                                        style: PivStyle.text(context, 12),
                                        controller: subjectValidator
                                            .getController('cn'),
                                        validator: subjectValidator
                                            .getValidator('cn'),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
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
                                              .pivCommonName,
                                          border: outlineInputBorder,
                                        ),
                                      ),
                                      TextFormField(
                                        style: PivStyle.text(context, 12),
                                        controller: subjectValidator
                                            .getController('c'),
                                        validator: subjectValidator
                                            .getValidator('c'),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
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
                                              .pivCountryCode,
                                          border: outlineInputBorder,
                                        ),
                                      ),
                                      TextFormField(
                                        style: PivStyle.text(context, 12),
                                        controller: subjectValidator
                                            .getController('o'),
                                        validator: subjectValidator
                                            .getValidator('o'),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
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
                                              .pivOrganization,
                                          border: outlineInputBorder,
                                        ),
                                      ),
                                      TextFormField(
                                        style: PivStyle.text(context, 12),
                                        controller: subjectValidator
                                            .getController('sans'),
                                        validator: subjectValidator
                                            .getValidator('sans'),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 12,
                                                vertical: 12,
                                              ),
                                          labelStyle: PivStyle.text(
                                            context,
                                            12,
                                            secondary: true,
                                          ),
                                          labelText: S.of(context).pivDnsSans,
                                          border: outlineInputBorder,
                                        ),
                                      ),
                                      TextFormField(
                                        style: PivStyle.text(context, 12),
                                        controller: subjectValidator
                                            .getController('ou'),
                                        validator: subjectValidator
                                            .getValidator('ou'),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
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
                                          border: outlineInputBorder,
                                        ),
                                      ),
                                      if (selfSigned)
                                        TextFormField(
                                          style: PivStyle.text(context, 12),
                                          controller: subjectValidator
                                              .getController('validityDays'),
                                          validator: subjectValidator
                                              .getValidator('validityDays'),
                                          keyboardType: TextInputType.number,
                                          decoration: InputDecoration(
                                            isDense: true,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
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
                                                .pivValidityDays,
                                            border: outlineInputBorder,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 20),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          PivButton(
                            onPressed: () => Get.back(),
                            label: S.of(context).cancel,
                          ),
                          if (step > 0)
                            PivButton(
                              onPressed: prevStep,
                              label: S.of(context).back,
                            ),
                          PivButton(
                            onPressed: nextStep,
                            primary: true,
                            label: step == 2
                                ? (selfSigned
                                      ? S.of(context).pivCreateCertificate
                                      : S.of(context).pivGenerateCsr)
                                : S.of(context).next,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _showGenerateKeyDialog(String slotNumber) {
    controller.log.t('Call _PivPageState._showGenerateKeyDialog');
    final algorithms = <AlgorithmType>[
      if (slotNumber == '9D') AlgorithmType.x25519,
      AlgorithmType.mlkem768,
      AlgorithmType.mlkem512,
      AlgorithmType.mldsa44,
    ].where(controller.supportsAlgorithm).toList();
    AlgorithmType algorithm = algorithms.first;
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
                AppDialogHeader(title: S.of(context).pivGenerateKey),
                Divider(height: 0, thickness: 1),
                Padding(
                  padding: Spacing.all(24),
                  child: Form(
                    key: validator.formKey,
                    child: Column(
                      children: [
                        _buildManagementKeyAuthentication(
                          validator: validator,
                          keyField: 'managementKey',
                          usePinOnly: usePinOnly,
                          onChanged: (value) =>
                              setDialogState(() => usePinOnly = value),
                        ),
                        Spacing.height(18),
                        DropdownButtonFormField(
                          initialValue: algorithm,
                          items: algorithms
                              .map(
                                (value) => DropdownMenuItem(
                                  value: value,
                                  child: Text(value.label),
                                ),
                              )
                              .toList(),
                          onChanged: (value) =>
                              setDialogState(() => algorithm = value!),
                          decoration: InputDecoration(
                            labelText: S.of(context).pivAlgorithm,
                          ),
                          dropdownColor: contentTheme.background,
                        ),
                        Spacing.height(18),
                        DropdownButtonFormField(
                          initialValue: pinPolicy,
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
                              setDialogState(() => pinPolicy = value!),
                          decoration: InputDecoration(
                            labelText: S.of(context).pivPinPolicy,
                          ),
                          dropdownColor: contentTheme.background,
                        ),
                        if (controller.supportsTouch) ...[
                          Spacing.height(18),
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
                                setDialogState(() => touchPolicy = value!),
                            decoration: InputDecoration(
                              labelText: S.of(context).pivTouchPolicy,
                            ),
                            dropdownColor: contentTheme.background,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Divider(height: 0, thickness: 1),
                AppDialogActions(
                  children: [
                    AppDialogAction(
                      label: S.of(context).cancel,
                      onPressed: () => Get.back(),
                      secondary: true,
                      destructive: false,
                    ),
                    AppDialogAction(
                      label: S.of(context).pivGenerate,
                      onPressed: () async {
                        if (!validator.validateForm()) return;
                        if (!_validateManagementKeyInput(
                          validator,
                          'managementKey',
                          usePinOnly,
                        )) {
                          return;
                        }
                        if (!await _confirmOverwriteKey(
                          slotNumber: slotNumber,
                          action: S
                              .of(context)
                              .pivGeneratingKey(algorithm.label),
                        )) {
                          return;
                        }
                        AppLoaderOverlay.show();
                        try {
                          await SmartCard.processSequence(() async {
                            final ok = await controller.generateKey(
                              slotNumber,
                              algorithm,
                              pinPolicy,
                              touchPolicy,
                              validator.getController('pin')!.text,
                              validator.getController('managementKey')!.text,
                              usePinOnly,
                            );
                            if (!ok) {
                              Prompts.showPrompt(
                                S.current.pivGenerateKeyFailed,
                                ContentThemeColor.danger,
                              );
                              return;
                            }
                            await controller.refreshAfterMutation();
                            Prompts.showPrompt(
                              S.current.pivKeyGenerated,
                              ContentThemeColor.success,
                            );
                            Navigator.pop(Get.context!);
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
              Divider(height: 0, thickness: 1),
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
                    style: TextStyle(fontFamily: 'monospace', fontSize: 12),
                    decoration: InputDecoration(border: outlineInputBorder),
                  ),
                ),
              ),
              Divider(height: 0, thickness: 1),
              AppDialogActions(
                children: [
                  AppDialogAction(
                    label: S.of(context).copy,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: csr));
                      Prompts.showPrompt(
                        S.current.pivCsrCopied,
                        ContentThemeColor.success,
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

  void _showCertificateResultDialog(String slotNumber, Uint8List cert) {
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
              Divider(height: 0, thickness: 1),
              Padding(
                padding: Spacing.all(24),
                child: CustomizedText.bodyMedium(
                  S.of(context).pivCertificateWritten(slotNumber),
                ),
              ),
              Divider(height: 0, thickness: 1),
              AppDialogActions(
                children: [
                  AppDialogAction(
                    label: S.of(context).pivCopyPem,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: pem));
                      Prompts.showPrompt(
                        S.current.pivCertificateCopied,
                        ContentThemeColor.success,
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
          ContentThemeColor.danger,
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
        .where((slot) => slot != source && controller.slots[slot] == null)
        .toList(growable: false);
    if (targets.isEmpty) {
      Prompts.showPrompt(
        S.of(context).pivNoEmptyDestinationSlot,
        ContentThemeColor.warning,
      );
      return;
    }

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
                Divider(height: 0, thickness: 1),
                Padding(
                  padding: Spacing.all(24),
                  child: Form(
                    key: validator.formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CustomizedText.bodySmall(
                          S.of(context).pivMoveKeyPrompt,
                          color: contentTheme.onBackground.withAlpha(190),
                        ),
                        Spacing.height(16),
                        DropdownButtonFormField<int>(
                          initialValue: targetSlot,
                          isExpanded: true,
                          dropdownColor: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(8),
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
                            border: outlineInputBorder,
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
                Divider(height: 0, thickness: 1),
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
                        AppLoaderOverlay.show();
                        try {
                          await SmartCard.processSequence(() async {
                            final ok = await controller.moveKeyAuthenticated(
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
                            );
                            if (!ok) {
                              Prompts.showPrompt(
                                S.current.pivMoveKeyFailed,
                                ContentThemeColor.danger,
                              );
                              return;
                            }
                            await controller.refreshAfterMutation();
                            Get.back();
                            Prompts.showPrompt(
                              S.current.pivKeyMoved,
                              ContentThemeColor.success,
                            );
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

  void _showDeleteDialog(String slotNumber) {
    controller.log.t('Call _PivPageState._showDeleteDialog');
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
                Divider(height: 0, thickness: 1),
                Padding(
                  padding: Spacing.all(24),
                  child: Form(
                    key: validator.formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CustomizedText.bodySmall(
                          S.of(context).pivClearSlotPrompt,
                          color: contentTheme.danger,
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
                Divider(height: 0, thickness: 1),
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
                        AppLoaderOverlay.show();
                        try {
                          await SmartCard.processSequence(() async {
                            final ok = await controller.clearSlotAuthenticated(
                              slot: slotNumber,
                              pin: validator.getController('pin')!.text,
                              managementKey: validator
                                  .getController('managementKey')!
                                  .text,
                              usePinOnly: usePinOnly,
                            );
                            if (!ok) {
                              Prompts.showPrompt(
                                S.current.pivClearSlotFailed,
                                ContentThemeColor.danger,
                              );
                              return;
                            }
                            await controller.refreshAfterMutation();
                            Get.back();
                            Prompts.showPrompt(
                              S.current.pivSlotCleared,
                              ContentThemeColor.success,
                            );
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
}
