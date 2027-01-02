import 'dart:convert';
import 'dart:typed_data';

import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/form_validator.dart';
import 'package:canokey_console/helper/widgets/keyboard_safe_dialog.dart';
import 'package:canokey_console/helper/widgets/spacing.dart';
import 'package:canokey_console/helper/widgets/validators.dart';
import 'package:canokey_console/models/piv_signing_result.dart';
import 'package:convert/convert.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'piv_surface.dart';

class PivSigningDialog extends StatefulWidget {
  const PivSigningDialog.message({super.key, required this.sign})
    : saveFile = null;
  const PivSigningDialog.file({
    super.key,
    required this.sign,
    required Future<bool> Function(String, Uint8List) this.saveFile,
  });

  final Future<PivSigningResult?> Function(String pin, Uint8List data) sign;
  final Future<bool> Function(String name, Uint8List signature)? saveFile;

  @override
  State<PivSigningDialog> createState() => _PivSigningDialogState();
}

class _PivSigningDialogState extends State<PivSigningDialog> {
  final _validator = FormValidator();
  String? _pinError;
  String? _signature;
  ({String name, Uint8List bytes})? _file;
  bool get _fileMode => widget.saveFile != null;

  @override
  void initState() {
    super.initState();
    _validator.addField(
      'pin',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(min: 6, max: 8)],
    );
    if (!_fileMode) {
      _validator.addField(
        'message',
        required: true,
        controller: TextEditingController(text: 'hello canokey'),
      );
    }
  }

  @override
  void dispose() {
    _validator.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    try {
      final file = (await FilePicker.pickFiles()).firstOrNull;
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (mounted) setState(() => _file = (name: file.name, bytes: bytes));
    } catch (_) {
      if (!mounted) return;
      setState(() => _file = null);
      Prompts.showPrompt(S.of(context).pivFileReadFailed, PromptType.danger);
    }
  }

  Future<void> _submit() async {
    if (!_validator.validateForm()) return;
    final file = _file;
    if (_fileMode && file == null) {
      Prompts.showPrompt(S.of(context).pivSelectFileFirst, PromptType.danger);
      return;
    }
    if (_signature != null) setState(() => _signature = null);
    final result = await widget.sign(
      _validator.getController('pin')!.text,
      file?.bytes ?? utf8.encode(_validator.getController('message')!.text),
    );
    if (!mounted) return;
    final s = S.of(context);
    switch (result) {
      case PivSigned(:final signature):
        if (file == null) {
          setState(() => _signature = hex.encode(signature));
        } else {
          final name = file.name.isEmpty ? 'signature' : file.name;
          final saved = await widget.saveFile!(name, signature);
          if (saved && mounted) Navigator.pop(context);
        }
      case null:
        return;
      case PivPinRejected(:final remaining, :final blocked):
        setState(
          () => _pinError = switch (remaining) {
            0 => '${s.pinRetries(0)}\n${s.pivSignPinBlocked}',
            final int n => s.pinRetries(n),
            null => blocked ? s.pivSignPinBlocked : s.pinIncorrect,
          },
        );
      case PivSigningStatus(:final word):
        final status = word.toRadixString(16).padLeft(4, '0').toUpperCase();
        Prompts.showPrompt(s.pivSignStatus(status), PromptType.danger);
      case PivSigningError failure:
        final reason = switch (failure) {
          PivSigningError.readFailed => s.readerFailed,
          PivSigningError.unsupported => s.pivSignUnsupported,
          PivSigningError.noPublicKey => s.pivNoPublicKeyAvailable,
          PivSigningError.pinFormat => s.pivSignPinFormat,
          PivSigningError.pinVerification => s.pinVerificationFailed,
          PivSigningError.noKey => s.pivSignNoKey,
          PivSigningError.authorization => s.pivSignAuthorization,
          PivSigningError.conditions => s.pivSignConditions,
          PivSigningError.invalidInput => s.pivSignInvalidInput,
          PivSigningError.invalidResponse => s.pivSignInvalidResponse,
          PivSigningError.connection => s.interrupted,
          PivSigningError.unknown =>
            _fileMode ? s.pivFileSigningFailed : s.pivMessageSigningFailed,
        };
        if (failure == PivSigningError.pinFormat) {
          setState(() => _pinError = reason);
        } else {
          Prompts.showPrompt(reason, PromptType.danger);
        }
    }
  }

  Widget _signatureResult(String value) {
    final s = S.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Spacing.height(8),
        Row(
          children: [
            Expanded(
              child: Text(
                s.pivSignatureHex,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            IconButton(
              tooltip: s.copy,
              icon: const Icon(LucideIcons.copy, size: 18),
              onPressed: () => Prompts.copyText(value),
            ),
          ],
        ),
        Container(
          constraints: const BoxConstraints(maxHeight: 144),
          padding: Spacing.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainer,
            borderRadius: ConsoleStyle.control,
          ),
          child: SingleChildScrollView(
            primary: false,
            child: SelectableText(
              value,
              style: PivStyle.monospace(context, 14),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    return KeyboardSafeDialog(
      managesOwnScrolling: true,
      useCompositedKeyboardMotion: !_fileMode,
      child: SizedBox(
        width: AppDialogWidth.medium,
        child: AppDialogLayout(
          header: AppDialogHeader(
            title: _fileMode ? s.pivSignFile : s.pivSignMessage,
          ),
          body: Padding(
            padding: Spacing.all(24),
            child: Form(
              key: _validator.formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_fileMode) ...[
                    Text(s.pivSignFilePrompt, style: theme.textTheme.bodySmall),
                    Spacing.height(16),
                  ],
                  TextFormField(
                    autofocus: _fileMode,
                    onTap: SmartCard.eject,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    controller: _validator.getController('pin'),
                    validator: _validator.getValidator('pin'),
                    forceErrorText: _pinError,
                    onChanged: (_) {
                      if (_pinError != null) setState(() => _pinError = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'PIN',
                      errorMaxLines: 5,
                    ),
                  ),
                  Spacing.height(16),
                  if (_fileMode)
                    Row(
                      spacing: 12,
                      children: [
                        Expanded(
                          child: Text(
                            _file?.name ?? s.pivNoFileSelected,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                        Builder(
                          builder: (context) => FilledButton(
                            onPressed: () =>
                                AppDialogSurface.run(context, _pickFile),
                            child: Text(s.select),
                          ),
                        ),
                      ],
                    )
                  else ...[
                    TextFormField(
                      controller: _validator.getController('message'),
                      validator: _validator.getValidator('message'),
                      onChanged: (_) {
                        if (_signature != null) {
                          setState(() => _signature = null);
                        }
                      },
                      maxLines: 3,
                      decoration: InputDecoration(labelText: s.pivMessage),
                    ),
                    if (_signature case final value?) _signatureResult(value),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            AppDialogAction(
              label: s.cancel,
              onPressed: () => Navigator.pop(context),
              secondary: true,
            ),
            AppDialogAction(label: s.pivSign, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
