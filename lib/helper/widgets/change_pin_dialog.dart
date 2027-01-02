import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/field_validator.dart';
import 'package:canokey_console/helper/widgets/form_validator.dart';
import 'package:canokey_console/helper/widgets/keyboard_safe_dialog.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ChangePinDialog extends StatefulWidget {
  final String title;
  final String oldValueLabel;
  final String newValueLabel;
  final bool confirmNewPin;
  final String prompt;
  final List<FieldValidatorRule> validators;
  final Future<void> Function(String oldValue, String newValue) onSubmit;

  const ChangePinDialog({
    super.key,
    required this.title,
    required this.oldValueLabel,
    required this.newValueLabel,
    this.confirmNewPin = false,
    required this.prompt,
    required this.validators,
    required this.onSubmit,
  });

  static Future<void> show({
    required String title,
    required String oldValueLabel,
    required String newValueLabel,
    bool confirmNewPin = false,
    required String prompt,
    List<FieldValidatorRule> validators = const [],
    required Future<void> Function(String oldValue, String newValue) onSubmit,
  }) {
    return AppDialog.show(
      ChangePinDialog(
        title: title,
        oldValueLabel: oldValueLabel,
        newValueLabel: newValueLabel,
        confirmNewPin: confirmNewPin,
        prompt: prompt,
        validators: validators,
        onSubmit: onSubmit,
      ),
    );
  }

  @override
  State<ChangePinDialog> createState() => _ChangePinDialogState();
}

class _ChangePinDialogState extends State<ChangePinDialog> {
  final _showOldPin = false.obs;
  final _showNewPin = false.obs;
  final _showConfirmation = false.obs;
  final _newPinFocus = FocusNode();
  final _confirmPinFocus = FocusNode();
  final _validator = FormValidator();

  @override
  void initState() {
    super.initState();
    for (final name in ['old', 'new']) {
      _validator.addField(
        name,
        required: true,
        controller: TextEditingController(),
        validators: widget.validators,
      );
    }
  }

  Future<void> _submit() async {
    if (!_validator.validateForm()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    await widget.onSubmit(
      _validator.getController('old')!.text,
      _validator.getController('new')!.text,
    );
  }

  @override
  void dispose() {
    _validator.dispose();
    _newPinFocus.dispose();
    _confirmPinFocus.dispose();
    super.dispose();
  }

  Widget _pinField(
    BuildContext context, {
    required String label,
    required RxBool visible,
    required FormFieldValidator<String>? validator,
    TextEditingController? controller,
    FocusNode? focus,
    FocusNode? next,
    bool autofocus = false,
  }) => Obx(
    () => TextFormField(
      autofocus: autofocus,
      focusNode: focus,
      onTap: SmartCard.eject,
      obscureText: !visible.value,
      autocorrect: false,
      enableSuggestions: false,
      controller: controller,
      validator: validator,
      textInputAction: next == null
          ? TextInputAction.done
          : TextInputAction.next,
      onFieldSubmitted: (_) {
        if (next == null) {
          AppDialogSurface.run(context, _submit);
        } else {
          next.requestFocus();
        }
      },
      decoration: InputDecoration(
        labelText: label,
        errorMaxLines: 3,
        suffixIcon: SecretVisibilityButton(
          visible: visible.value,
          onPressed: () => visible.toggle(),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return KeyboardSafeDialog(
      managesOwnScrolling: true,
      child: SizedBox(
        width: AppDialogWidth.compact,
        child: AppDialogLayout(
          header: AppDialogHeader(title: widget.title),
          body: Padding(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
            child: Form(
              key: _validator.formKey,
              child: Builder(
                builder: (context) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    Text(
                      widget.prompt,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    _pinField(
                      context,
                      label: widget.oldValueLabel,
                      visible: _showOldPin,
                      controller: _validator.getController('old'),
                      validator: _validator.getValidator('old'),
                      autofocus: true,
                      next: _newPinFocus,
                    ),
                    _pinField(
                      context,
                      label: widget.newValueLabel,
                      visible: _showNewPin,
                      controller: _validator.getController('new'),
                      validator: _validator.getValidator('new'),
                      focus: _newPinFocus,
                      next: widget.confirmNewPin ? _confirmPinFocus : null,
                    ),
                    if (widget.confirmNewPin)
                      _pinField(
                        context,
                        label: s.confirmNewPin,
                        visible: _showConfirmation,
                        focus: _confirmPinFocus,
                        validator: (value) =>
                            value == _validator.getController('new')!.text
                            ? null
                            : s.pinConfirmationMismatch,
                      ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            AppDialogAction(
              label: s.cancel,
              onPressed: () => Navigator.pop(context),
              secondary: true,
            ),
            AppDialogAction(label: s.save, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
