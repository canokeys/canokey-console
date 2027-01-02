import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/base_dialog.dart';
import 'package:canokey_console/helper/widgets/form_validator.dart';
import 'package:canokey_console/helper/widgets/spacing.dart';
import 'package:canokey_console/helper/widgets/validators.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class OpenPgpUnblockPinDialog extends BaseDialog {
  final Future<void> Function(String adminPin, String newPin) onSubmitWithAdmin;
  final Future<void> Function(String resetCode, String newPin)
  onSubmitWithResetCode;

  final bool adminAvailable, resetAvailable;
  const OpenPgpUnblockPinDialog({
    this.adminAvailable = true,
    this.resetAvailable = true,
    super.key,
    required this.onSubmitWithAdmin,
    required this.onSubmitWithResetCode,
  });

  static Future<void> show({
    bool adminAvailable = true,
    bool resetAvailable = true,
    required Future<void> Function(String adminPin, String newPin)
    onSubmitWithAdmin,
    required Future<void> Function(String resetCode, String newPin)
    onSubmitWithResetCode,
  }) {
    return AppDialog.show(
      OpenPgpUnblockPinDialog(
        adminAvailable: adminAvailable,
        resetAvailable: resetAvailable,
        onSubmitWithAdmin: onSubmitWithAdmin,
        onSubmitWithResetCode: onSubmitWithResetCode,
      ),
    );
  }

  @override
  bool get managesOwnScrolling => true;

  @override
  State<OpenPgpUnblockPinDialog> createState() =>
      _OpenPgpUnblockPinDialogState();
}

class _OpenPgpUnblockPinDialogState
    extends BaseDialogState<OpenPgpUnblockPinDialog> {
  final FormValidator _validator = FormValidator();
  final RxBool _useAdminPin = true.obs;
  final RxBool _showSecret = false.obs;
  final RxBool _showNewPin = false.obs;

  @override
  void initState() {
    super.initState();
    _useAdminPin.value = widget.adminAvailable;
    _validator.addField(
      'secret',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(min: 8, max: 64)],
    );
    _validator.addField(
      'new',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(min: 6, max: 64)],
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
      title: S.of(context).openpgpUnblockUserPin,
      description: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RadioGroup<bool>(
            groupValue: _useAdminPin.value,
            onChanged: (value) {
              if (value != null && value != _useAdminPin.value) {
                _validator.getController('secret')!.clear();
                _showSecret.value = false;
                _useAdminPin.value = value;
              }
            },
            child: Column(
              children: [
                RadioListTile<bool>(
                  dense: true,
                  value: true,
                  enabled: widget.adminAvailable,
                  title: Text(
                    S.of(context).openpgpUseAdminPin,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                RadioListTile<bool>(
                  dense: true,
                  value: false,
                  enabled: widget.resetAvailable,
                  title: Text(
                    S.of(context).openpgpUseResetCode,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      form: Form(
        key: _validator.formKey,
        child: Column(
          children: [
            _field(
              name: 'secret',
              label: _useAdminPin.value
                  ? S.of(context).openpgpAdminPin
                  : S.of(context).openpgpResetCode,
              showValue: _showSecret,
            ),
            Spacing.height(16),
            _field(
              name: 'new',
              label: S.of(context).newPin,
              showValue: _showNewPin,
            ),
          ],
        ),
      ),
      onSubmit: _submit,
    ),
  );

  Widget _field({
    required String name,
    required String label,
    required RxBool showValue,
  }) {
    return TextFormField(
      autofocus: name == 'secret',
      onTap: SmartCard.eject,
      obscureText: !showValue.value,
      controller: _validator.getController(name),
      validator: _validator.getValidator(name),
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: SecretVisibilityButton(
          visible: showValue.value,
          onPressed: () => showValue.toggle(),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_validator.validateForm()) {
      return;
    }
    final secret = _validator.getController('secret')!.text;
    final newPin = _validator.getController('new')!.text;
    if (_useAdminPin.value) {
      await widget.onSubmitWithAdmin(secret, newPin);
    } else {
      await widget.onSubmitWithResetCode(secret, newPin);
    }
  }
}
