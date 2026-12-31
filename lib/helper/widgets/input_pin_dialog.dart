import 'dart:async';

import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/base_dialog.dart';
import 'package:canokey_console/helper/widgets/field_validator.dart';
import 'package:canokey_console/helper/widgets/form_validator.dart';
import 'package:canokey_console/helper/widgets/spacing.dart';
import 'package:flutter/material.dart';

class InputPinDialog extends BaseDialog {
  final String title;
  final String label;
  final String prompt;
  final bool required;
  final bool showSaveOption;
  final bool confirmPin;
  final List<FieldValidatorRule> validators;
  final Future<void> Function(String, bool) onSubmit;
  final Future<void> Function() onCancel;
  final Future<void> Function() onFocus;

  const InputPinDialog({
    super.key,
    required this.title,
    required this.label,
    required this.prompt,
    required this.required,
    required this.showSaveOption,
    this.confirmPin = false,
    required this.validators,
    required this.onSubmit,
    required this.onCancel,
    this.onFocus = SmartCard.eject,
  });

  static void show({
    required String title,
    required String label,
    required String prompt,
    bool required = true,
    bool showSaveOption = false,
    bool confirmPin = false,
    List<FieldValidatorRule> validators = const [],
    Future<void> Function(String, bool) onSubmit = _defaultOnSubmit,
    Future<void> Function() onCancel = _defaultOnCancel,
  }) {
    AppDialog.show(
      InputPinDialog(
        title: title,
        label: label,
        prompt: prompt,
        required: required,
        showSaveOption: showSaveOption,
        confirmPin: confirmPin,
        validators: validators,
        // Flutter invokes UI callbacks in its own zone. Preserve the use-case
        // lease while an authentication prompt is waiting for input.
        onSubmit: Zone.current.bindBinaryCallback(onSubmit),
        onCancel: Zone.current.bindCallback(onCancel),
        onFocus: Zone.current.bindCallback(SmartCard.eject),
      ),
    );
  }

  @override
  bool get managesOwnScrolling => true;

  @override
  State<InputPinDialog> createState() => _InputPinDialogState();

  static Future<void> _defaultOnSubmit(String pin, bool savePin) async {}

  static Future<void> _defaultOnCancel() async {}
}

class _InputPinDialogState extends BaseDialogState<InputPinDialog> {
  final FormValidator _validator = FormValidator();
  bool _showPin = false;
  bool _savePin = false;
  final _confirmPinController = TextEditingController();
  final _confirmPinFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _validator.addField(
      'pin',
      required: widget.required,
      controller: TextEditingController(),
      validators: widget.validators,
    );
  }

  bool _submitting = false;

  Future<void> _onSubmit() async {
    if (_submitting) return;
    if (_validator.validateForm()) {
      setState(() => _submitting = true);
      try {
        FocusManager.instance.primaryFocus?.unfocus();
        await widget.onSubmit(_validator.getController('pin')!.text, _savePin);
      } finally {
        if (mounted) setState(() => _submitting = false);
      }
    }
  }

  @override
  void dispose() {
    _validator.dispose();
    _confirmPinController.dispose();
    _confirmPinFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_submitting,
    onPopInvokedWithResult: (didPop, result) {
      if (didPop && !_submitting) widget.onCancel();
    },
    child: super.build(context),
  );

  @override
  Widget buildDialogContent() {
    return AppDialogColumn(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppDialogHeader(title: widget.title, closeEnabled: !_submitting),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
          child: Text(
            widget.prompt,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
          child: Column(
            children: [
              Form(
                key: _validator.formKey,
                child: Column(
                  children: [
                    Builder(
                      builder: (fieldContext) => TextFormField(
                        enabled: !_submitting,
                        autofocus: true,
                        onTapOutside: (_) =>
                            FocusManager.instance.primaryFocus?.unfocus(),
                        onTap: widget.onFocus,
                        obscureText: !_showPin,
                        controller: _validator.getController('pin'),
                        validator: _validator.getValidator('pin'),
                        textInputAction: widget.confirmPin
                            ? TextInputAction.next
                            : TextInputAction.done,
                        onFieldSubmitted: widget.confirmPin
                            ? (_) => _confirmPinFocus.requestFocus()
                            : (_) =>
                                  AppDialogSurface.run(fieldContext, _onSubmit),
                        decoration: InputDecoration(
                          errorMaxLines: 3,
                          labelText: widget.label,
                          suffixIcon: SecretVisibilityButton(
                            visible: _showPin,
                            onPressed: () =>
                                setState(() => _showPin = !_showPin),
                          ),
                        ),
                      ),
                    ),
                    if (widget.confirmPin) ...[
                      Spacing.height(20),
                      Builder(
                        builder: (fieldContext) => TextFormField(
                          controller: _confirmPinController,
                          focusNode: _confirmPinFocus,
                          enabled: !_submitting,
                          obscureText: !_showPin,
                          onTap: widget.onFocus,
                          onTapOutside: (_) =>
                              FocusManager.instance.primaryFocus?.unfocus(),
                          textInputAction: TextInputAction.done,
                          validator: (value) =>
                              value == _validator.getController('pin')!.text
                              ? null
                              : S.of(context).pinConfirmationMismatch,
                          onFieldSubmitted: (_) =>
                              AppDialogSurface.run(fieldContext, _onSubmit),
                          decoration: InputDecoration(
                            labelText: S.of(context).confirmNewPin,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (widget.showSaveOption)
                AppDialogCheckbox(
                  value: _savePin,
                  onChanged: (value) =>
                      setState(() => _savePin = value ?? false),
                  title: Text(
                    S.of(context).savePinOnDevice,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
            ],
          ),
        ),
        AppDialogActions(
          children: [
            AppDialogAction(
              label: S.of(context).cancel,
              onPressed: _submitting ? null : () => Navigator.pop(context),
              secondary: true,
              destructive: false,
            ),
            AppDialogAction(
              label: S.of(context).confirm,
              onPressed: _submitting ? null : _onSubmit,
              secondary: false,
              destructive: false,
            ),
          ],
        ),
      ],
    );
  }
}
