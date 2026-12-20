import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/theme/admin_theme.dart';
import 'package:canokey_console/helper/utils/ui_mixins.dart';
import 'package:canokey_console/helper/widgets/base_dialog.dart';
import 'package:canokey_console/helper/widgets/customized_text.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class AppletSwitchesDialog extends BaseDialog {
  @override
  double get contentWidth => AppDialogWidth.medium;
  final CanoKey canokey;
  final Future<void> Function(Map<Func, bool> values) onConfirm;

  const AppletSwitchesDialog({
    super.key,
    required this.canokey,
    required this.onConfirm,
  });

  static Future<void> show({
    required CanoKey canokey,
    required Future<void> Function(Map<Func, bool> values) onConfirm,
  }) {
    return AppDialog.show(
      AppletSwitchesDialog(canokey: canokey, onConfirm: onConfirm),
    );
  }

  @override
  bool get managesOwnScrolling => true;

  @override
  State<AppletSwitchesDialog> createState() => _AppletSwitchesDialogState();
}

class _AppletSwitchesDialogState extends BaseDialogState<AppletSwitchesDialog>
    with UIMixin {
  late final Map<Func, bool> _initialValues;
  late final Map<Func, RxBool> _values;

  @override
  void initState() {
    super.initState();
    final supported = widget.canokey.getFunctionSet();
    _initialValues = {
      Func.passSwitch: widget.canokey.passEnabled,
      Func.webAuthnSwitch: widget.canokey.webAuthnEnabled,
      Func.ndefEnabled: widget.canokey.ndefEnabled,
      Func.pivCcIdSwitch: widget.canokey.pivCcIdEnabled,
      Func.pivNfcSwitch: widget.canokey.pivNfcEnabled,
      Func.openPgpCcIdSwitch: widget.canokey.openPgpCcIdEnabled,
      Func.openPgpNfcSwitch: widget.canokey.openPgpNfcEnabled,
    }..removeWhere((func, _) => !supported.contains(func));
    _values = {
      for (final entry in _initialValues.entries) entry.key: entry.value.obs,
    };
  }

  @override
  Widget buildDialogContent() {
    return Obx(
      () => AppDialogColumn(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppDialogHeader(
            title: S.of(context).settingsAppletSwitches,
            icon: Icons.settings_outlined,
            description: S.of(context).settingsAppletSwitchesDescription,
          ),
          Divider(height: 0, thickness: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _row('Pass', switches: {Func.passSwitch: S.of(context).enable}),
                _row(
                  'WebAuthn',
                  switches: {Func.webAuthnSwitch: S.of(context).enable},
                ),
                _row(
                  'NFC Tag',
                  switches: {Func.ndefEnabled: S.of(context).enable},
                ),
                _row(
                  'PIV',
                  switches: {
                    Func.pivCcIdSwitch: 'USB',
                    Func.pivNfcSwitch: 'NFC',
                  },
                ),
                _row(
                  'OpenPGP',
                  switches: {
                    Func.openPgpCcIdSwitch: 'USB',
                    Func.openPgpNfcSwitch: 'NFC',
                  },
                ),
              ],
            ),
          ),
          if (errorMessage.value.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: CustomizedText.bodyMedium(
                errorMessage.value,
                color: errorLevel.value == 'E'
                    ? ContentThemeColor.danger.color
                    : ContentThemeColor.warning.color,
              ),
            ),
          Divider(height: 0, thickness: 1),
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
                onPressed: _submit,
                secondary: false,
                destructive: false,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(String title, {required Map<Func, String> switches}) {
    final availableSwitches = switches.entries
        .where((entry) => _values.containsKey(entry.key))
        .toList(growable: false);

    if (availableSwitches.isEmpty) return const SizedBox.shrink();
    final icon = switch (title) {
      'Pass' => Icons.keyboard_outlined,
      'WebAuthn' => Icons.key_outlined,
      'NFC Tag' => Icons.nfc,
      'PIV' => Icons.credit_card,
      _ => Icons.lock_outline,
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(
              context,
            ).colorScheme.outlineVariant.withValues(alpha: .5),
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final label = Row(
            children: [
              Icon(icon, size: 24),
              const SizedBox(width: 16),
              Expanded(child: CustomizedText.bodyMedium(title)),
            ],
          );
          final controls = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final entry in availableSwitches)
                _switchControl(entry.key, entry.value),
            ],
          );
          if (constraints.maxWidth < 330 ||
              MediaQuery.textScalerOf(context).scale(14) > 20) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [label, const SizedBox(height: 8), controls],
            );
          }
          return Row(
            children: [
              Expanded(child: label),
              Expanded(child: controls),
            ],
          );
        },
      ),
    );
  }

  Widget _switchControl(Func func, String label) {
    // LayoutBuilder runs after the outer Obx has finished tracking reads.
    // Observe each value here so checkbox changes rebuild their own control.
    return Obx(
      () => AppDialogCheckbox(
        value: _values[func]!.value,
        onChanged: (value) => _values[func]!.value = value ?? false,
        title: CustomizedText.bodySmall(label),
      ),
    );
  }

  Future<void> _submit() async {
    final changed = <Func, bool>{};
    for (final entry in _values.entries) {
      if (_initialValues[entry.key] != entry.value.value) {
        changed[entry.key] = entry.value.value;
      }
    }
    await widget.onConfirm(changed);
  }
}
