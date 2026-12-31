import 'package:canokey_console/controller/applets/pass/pass_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/base_dialog.dart';
import 'package:canokey_console/helper/widgets/form_validator.dart';
import 'package:canokey_console/helper/widgets/validators.dart';
import 'package:canokey_console/models/pass.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class SlotConfigDialog extends BaseDialog {
  @override
  double get contentWidth => AppDialogWidth.medium;

  final int index;
  final PassSlot slot;
  final bool hmacSha1Supported;
  final Function(
    int index,
    PassSlotType slotType,
    String password,
    bool withEnter,
  )
  onSetSlot;

  const SlotConfigDialog({
    super.key,
    required this.index,
    required this.slot,
    required this.hmacSha1Supported,
    required this.onSetSlot,
  });

  static Future<void> show({
    required int index,
    required PassSlot slot,
    required bool hmacSha1Supported,
    required Function(
      int index,
      PassSlotType slotType,
      String password,
      bool withEnter,
    )
    onSetSlot,
  }) {
    return AppDialog.show(
      SlotConfigDialog(
        index: index,
        slot: slot,
        hmacSha1Supported: hmacSha1Supported,
        onSetSlot: onSetSlot,
      ),
    );
  }

  @override
  bool get managesOwnScrolling => true;

  @override
  State<SlotConfigDialog> createState() => _SlotConfigDialogState();
}

class _SlotConfigDialogState extends BaseDialogState<SlotConfigDialog> {
  final FormValidator validator = FormValidator();

  final showKey = false.obs;
  late final RxBool showPassword;
  late final RxBool withEnter;
  late final Rx<PassSlotType> slotType;

  @override
  void initState() {
    super.initState();
    showPassword = false.obs;
    withEnter = widget.slot.withEnter.obs;
    slotType = Rx<PassSlotType>(widget.slot.type);
    validator.addField(
      'password',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(min: 1, max: 32)],
    );
    validator.addField(
      'hmacKey',
      required: true,
      controller: TextEditingController(),
      validators: [LengthValidator(exact: 40), HexStringValidator()],
    );
  }

  Future<void> _onSubmit() async {
    if (slotType.value == PassSlotType.static && !validator.validateForm()) {
      return;
    }
    if (slotType.value == PassSlotType.hmacSha1) {
      final hmacKey = validator.getController('hmacKey')!.text.trim();
      if (!RegExp(r'^[0-9a-fA-F]{40}$').hasMatch(hmacKey)) {
        validator.formKey.currentState?.validate();
        return;
      }
      await widget.onSetSlot(
        widget.index,
        slotType.value,
        hmacKey.toLowerCase(),
        false,
      );
      return;
    }
    await widget.onSetSlot(
      widget.index,
      slotType.value,
      validator.getController('password')!.text,
      withEnter.value,
    );
  }

  String _slotTypeName(PassSlotType type) {
    switch (type) {
      case PassSlotType.none:
        return S.of(context).passSlotOff;
      case PassSlotType.oath:
        return S.of(context).passSlotHotp;
      case PassSlotType.static:
        return S.of(context).passSlotStatic;
      case PassSlotType.hmacSha1:
        return S.of(context).passSlotHmacSha1;
      case PassSlotType.unknown:
        return S.of(context).passSlotUnknown;
    }
  }

  @override
  void dispose() {
    validator.getController('password')?.dispose();
    validator.getController('hmacKey')?.dispose();
    super.dispose();
  }

  Color get _accent => Theme.of(context).colorScheme.primary;

  Widget _buildRadioOption(PassSlotType type) => RadioListTile<PassSlotType>(
    value: type,
    activeColor: _accent,

    title: Text(
      _slotTypeName(type),
      style: Theme.of(context).textTheme.bodyLarge,
    ),
  );

  @override
  Widget buildDialogContent() {
    final s = S.of(context);
    final gesture = widget.index == PassController.short
        ? s.passSlotShort
        : s.passSlotLong;
    final occupied = widget.slot.type != PassSlotType.none;
    final original = [
      _slotTypeName(widget.slot.type),
      if (widget.slot.type == PassSlotType.oath && widget.slot.name.isNotEmpty)
        widget.slot.name,
      if (widget.slot.withEnter) s.passSlotWithEnter,
    ].join(' · ');
    final colors = Theme.of(context).colorScheme;

    return Material(
      color: colors.surface,
      child: Obx(
        () => AppDialogColumn(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppDialogHeader(title: s.slotTitle(gesture)),

            Padding(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: validator.formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      occupied
                          ? '${s.slotWarning(original)}\n${s.passSlotConfigPrompt}'
                          : s.passSlotConfigPrompt,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final options = RadioGroup<PassSlotType>(
                          groupValue: slotType.value,
                          onChanged: (value) {
                            if (value != null) slotType.value = value;
                          },
                          child: Column(
                            children: [
                              _buildRadioOption(PassSlotType.none),
                              _buildRadioOption(PassSlotType.static),
                              if (widget.hmacSha1Supported)
                                _buildRadioOption(PassSlotType.hmacSha1),
                            ],
                          ),
                        );
                        final label = Text(
                          S.of(context).oathType,
                          style: Theme.of(context).textTheme.bodyLarge!
                              .copyWith(color: colors.onSurface),
                        );
                        if (constraints.maxWidth < 330 ||
                            MediaQuery.textScalerOf(context).scale(14) > 20) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              label,
                              const SizedBox(height: 8),
                              options,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 90,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: label,
                              ),
                            ),
                            Expanded(child: options),
                          ],
                        );
                      },
                    ),
                    if (slotType.value == PassSlotType.static) ...[
                      const SizedBox(height: 18),
                      TextFormField(
                        onTap: SmartCard.eject,
                        obscureText: !showPassword.value,
                        controller: validator.getController('password'),
                        validator: validator.getValidator('password'),
                        decoration: InputDecoration(
                          labelText: S.of(context).passSlotStatic,
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                          suffixIcon: SecretVisibilityButton(
                            visible: showPassword.value,
                            onPressed: () => showPassword.toggle(),
                          ),
                        ),
                      ),
                    ],
                    if (slotType.value == PassSlotType.hmacSha1) ...[
                      const SizedBox(height: 18),
                      TextFormField(
                        onTap: SmartCard.eject,
                        obscureText: !showKey.value,
                        autocorrect: false,
                        enableSuggestions: false,
                        controller: validator.getController('hmacKey'),
                        validator: validator.getValidator('hmacKey'),
                        decoration: InputDecoration(
                          labelText: s.passSlotHmacSha1,
                          helperText: s.hmacKeyHint,
                          helperMaxLines: 3,
                          suffixIcon: SecretVisibilityButton(
                            visible: showKey.value,
                            onPressed: () => showKey.toggle(),
                          ),
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                        ),
                      ),
                    ],
                    if (slotType.value != PassSlotType.none &&
                        slotType.value != PassSlotType.hmacSha1) ...[
                      const SizedBox(height: 12),
                      AppDialogCheckbox(
                        value: withEnter.value,
                        onChanged: (value) {
                          if (value != null) withEnter.value = value;
                        },
                        title: Text(
                          S.of(context).passSlotWithEnter,
                          style: Theme.of(context).textTheme.bodyMedium!
                              .copyWith(color: colors.onSurface),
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
                  label: S.of(context).cancel,
                  secondary: true,
                  onPressed: () => Navigator.pop(context),
                ),
                AppDialogAction(
                  label: !occupied
                      ? s.save
                      : slotType.value == PassSlotType.none
                      ? s.slotDisable(gesture)
                      : s.slotReplace(gesture),
                  destructive: occupied,
                  onPressed:
                      slotType.value == PassSlotType.oath ||
                          slotType.value == PassSlotType.unknown
                      ? null
                      : _onSubmit,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
