import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/base_dialog.dart';
import 'package:canokey_console/helper/widgets/form_validator.dart';
import 'package:canokey_console/helper/widgets/spacing.dart';
import 'package:canokey_console/helper/widgets/validators.dart';
import 'package:canokey_console/models/webauthn.dart';
import 'package:flutter/material.dart';

class Sm2ConfigDialog extends BaseDialog {
  final WebAuthnSm2Config config;
  final bool canChangeEnabled;
  final Function(bool enabled, int curveId, int algoId) onConfirm;

  const Sm2ConfigDialog({
    super.key,
    required this.config,
    required this.canChangeEnabled,
    required this.onConfirm,
  });

  static Future<void> show({
    required WebAuthnSm2Config config,
    required bool canChangeEnabled,
    required Function(bool enabled, int curveId, int algoId) onConfirm,
  }) {
    return AppDialog.show(
      Sm2ConfigDialog(
        config: config,
        canChangeEnabled: canChangeEnabled,
        onConfirm: onConfirm,
      ),
    );
  }

  @override
  bool get managesOwnScrolling => true;

  @override
  State<Sm2ConfigDialog> createState() => _Sm2ConfigDialogState();
}

class _Sm2ConfigDialogState extends BaseDialogState<Sm2ConfigDialog> {
  final FormValidator validator = FormValidator();

  late bool enabled;

  @override
  void initState() {
    super.initState();
    enabled = !widget.canChangeEnabled || widget.config.enabled;
    validator.addField(
      'curveId',
      required: true,
      controller: TextEditingController(),
      validators: [
        Sm2IdentifierValidator(curve: true, legacy: widget.canChangeEnabled),
      ],
    );
    validator.addField(
      'algoId',
      required: true,
      controller: TextEditingController(),
      validators: [
        Sm2IdentifierValidator(
          curve: false,
          legacy: widget.canChangeEnabled,
          firmware40: widget.config.firmware40,
        ),
      ],
    );
    validator.getController('curveId')!.text = widget.config.curveId.toString();
    validator.getController('algoId')!.text = widget.config.algoId.toString();
  }

  Future<void> _onSubmit() async {
    if (validator.formKey.currentState!.validate()) {
      await widget.onConfirm(
        enabled,
        int.parse(validator.getController('curveId')!.text),
        int.parse(validator.getController('algoId')!.text),
      );
    }
  }

  @override
  Widget buildDialogContent() {
    return AppDialogColumn(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppDialogHeader(title: S.of(context).settingsWebAuthnSm2Support),
        Padding(
          padding: Spacing.all(24),
          child: Form(
            key: validator.formKey,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.attentionSoft,
                    borderRadius: ConsoleStyle.control,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 22,
                        color: Theme.of(context).colorScheme.attention,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          S.of(context).sm2ConfigWarning,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                Spacing.height(16),
                if (widget.canChangeEnabled) ...[
                  AppDialogCheckbox(
                    value: enabled,
                    onChanged: (value) =>
                        setState(() => enabled = value ?? false),
                    title: Text(
                      S.of(context).enabled,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  Spacing.height(16),
                ],
                TextFormField(
                  autofocus: true,
                  onTap: SmartCard.eject,
                  controller: validator.getController('curveId'),
                  validator: validator.getValidator('curveId'),
                  decoration: InputDecoration(
                    labelText: S.of(context).sm2CurveId,
                  ),
                ),
                Spacing.height(16),
                TextFormField(
                  onTap: SmartCard.eject,
                  controller: validator.getController('algoId'),
                  validator: validator.getValidator('algoId'),
                  decoration: InputDecoration(
                    labelText: S.of(context).sm2AlgorithmId,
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
              onPressed: () => Navigator.pop(context),
              secondary: true,
              destructive: false,
            ),
            AppDialogAction(
              label: S.of(context).save,
              onPressed: _onSubmit,
              secondary: false,
              destructive: false,
            ),
          ],
        ),
      ],
    );
  }
}

class Sm2IdentifierValidator extends IntValidator {
  final bool curve;
  final bool legacy;
  final bool firmware40;

  Sm2IdentifierValidator({
    required this.curve,
    required this.legacy,
    this.firmware40 = false,
  }) : super(min: -2147483648, max: 2147483647);

  @override
  String? validate(String? value, bool required, Map<String, dynamic> data) {
    final error = super.validate(value, required, data);
    if (error != null || legacy) return error;
    final id = int.parse(value!);
    final valid = curve
        ? WebAuthnSm2Config.isValidCurveId(id)
        : WebAuthnSm2Config.isValidAlgorithmId(id, firmware40: firmware40);
    return valid ? null : S.current.sm2ReservedId;
  }
}
