import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/base_dialog.dart';
import 'package:canokey_console/helper/widgets/form_validator.dart';
import 'package:canokey_console/helper/widgets/spacing.dart';
import 'package:canokey_console/helper/widgets/validators.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class OpenPgpPinRetriesDialog extends BaseDialog {
  final Future<void> Function(
    String adminPin,
    int userRetries,
    int resetRetries,
    int adminRetries,
  )
  onSubmit;

  const OpenPgpPinRetriesDialog({super.key, required this.onSubmit});

  static Future<void> show({
    required Future<void> Function(
      String adminPin,
      int userRetries,
      int resetRetries,
      int adminRetries,
    )
    onSubmit,
  }) {
    return AppDialog.show(OpenPgpPinRetriesDialog(onSubmit: onSubmit));
  }

  @override
  bool get managesOwnScrolling => true;

  @override
  State<OpenPgpPinRetriesDialog> createState() =>
      _OpenPgpPinRetriesDialogState();
}

class _OpenPgpPinRetriesDialogState
    extends BaseDialogState<OpenPgpPinRetriesDialog> {
  final FormValidator _validator = FormValidator();
  final RxBool _showAdminPin = false.obs;

  @override
  void initState() {
    super.initState();
    _validator.addField(
      'admin',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(min: 8, max: 64)],
    );
    _validator.addField(
      'user',
      required: true,
      controller: TextEditingController(),
      validators: [IntValidator(min: 1, max: 15)],
    );
    _validator.addField(
      'reset',
      required: true,
      controller: TextEditingController(),
      validators: [IntValidator(min: 1, max: 15)],
    );
    _validator.addField(
      'adminRetries',
      required: true,
      controller: TextEditingController(),
      validators: [IntValidator(min: 1, max: 15)],
    );
  }

  @override
  void dispose() {
    _validator.dispose();
    super.dispose();
  }

  @override
  Widget buildDialogContent() => Obx(
    () => buildFormContent(
      title: S.of(context).openpgpSetPinRetriesTitle,
      description: Text(
        S.of(context).openpgpSetPinRetriesPrompt,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
      form: Form(
        key: _validator.formKey,
        child: Column(
          children: [
            _adminPinField(),
            Spacing.height(16),
            _numberField('user', S.of(context).openpgpUserPin),
            Spacing.height(16),
            _numberField('reset', S.of(context).openpgpResetCode),
            Spacing.height(16),
            _numberField('adminRetries', S.of(context).openpgpAdminPin),
          ],
        ),
      ),
      onSubmit: _submit,
      submitLabel: S.of(context).pgpResetLimits,
      destructive: true,
    ),
  );

  Widget _adminPinField() {
    return TextFormField(
      autofocus: true,
      onTap: SmartCard.eject,
      obscureText: !_showAdminPin.value,
      controller: _validator.getController('admin'),
      validator: _validator.getValidator('admin'),
      decoration: InputDecoration(
        labelText: S.of(context).openpgpAdminPin,
        suffixIcon: SecretVisibilityButton(
          visible: _showAdminPin.value,
          onPressed: () => _showAdminPin.toggle(),
        ),
      ),
    );
  }

  Widget _numberField(String name, String label) {
    return TextFormField(
      keyboardType: TextInputType.number,
      controller: _validator.getController(name),
      validator: _validator.getValidator(name),
      decoration: InputDecoration(
        labelText: label,
        helperText: S.of(context).pgpNewLimit,
      ),
    );
  }

  Future<void> _submit() async {
    if (!_validator.validateForm()) {
      return;
    }
    await widget.onSubmit(
      _validator.getController('admin')!.text,
      int.parse(_validator.getController('user')!.text),
      int.parse(_validator.getController('reset')!.text),
      int.parse(_validator.getController('adminRetries')!.text),
    );
  }
}
